<#
.SYNOPSIS
  构建网站，只把「新增 / 修改」的文件上传到服务器 /srv/classmate-site，
  并删除服务器上已经不存在（本地已删除）的文件。

.用法
  .\deploy.ps1                # 构建 + 增量上传（日常用这个）
  .\deploy.ps1 -DryRun        # 只预览将要上传/删除哪些文件，不联网
  .\deploy.ps1 -Full          # 强制全量上传（服务器文件错乱时用）
  .\deploy.ps1 -SkipBuild     # 跳过构建，直接对比现有 dist 上传

.原理
  每次上传后，脚本把 dist 里每个文件的 SHA256 记到 .deploy\deploy-manifest.json。
  下次运行：重新构建 → 重新算一遍哈希 → 和清单对比：
    新增/哈希不同 → 上传
    清单里有、dist 里没有 → 在服务器上删除
  然后打包成 tar 用 scp 上传，服务器端解包；删除清单也随包传过去执行。
  所有文件路径都写进 UTF-8 + LF 换行的清单文件，避免中文/空格文件名出问题。

.依赖
  - npm（构建）
  - Git for Windows 自带的 sftp / ssh / ssh-add（自动在常见路径查找）
  - 私钥 %USERPROFILE%\.ssh\classmate_site_ed25519
#>

param(
  [string]$Server    = 'site-dev@85.189.55.91',
  [string]$Port      = '22',
  [string]$RemoteDir = '/srv/classmate-site',
  [string]$Key       = "$env:USERPROFILE\.ssh\classmate_site_ed25519",
  [switch]$DryRun,
  [switch]$Full,
  [switch]$SkipBuild,
  [switch]$Help
)

$ProjectRoot = $PSScriptRoot
Set-Location $ProjectRoot

if ($Help) {
  Get-Help $MyInvocation.MyCommand.Path -Full
  exit 0
}

function Find-Tool([string[]]$names) {
  $dirs = @('D:\Git\usr\bin', 'C:\Program Files\Git\usr\bin', "$env:LOCALAPPDATA\Programs\Git\usr\bin")
  foreach ($n in $names) {
    $cmd = Get-Command $n -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($d in $dirs) {
      $p = Join-Path $d ($n + '.exe')
      if (Test-Path -LiteralPath $p) { return $p }
    }
  }
  throw ("找不到工具：{0}。请安装 Git for Windows（自带 OpenSSH）。" -f ($names -join ' / '))
}

$ssh    = Find-Tool @('ssh')
$scp    = Find-Tool @('scp')
$tar    = Find-Tool @('tar')
$sshAdd = Find-Tool @('ssh-add')

function Format-Size([double]$bytes) {
  if ($bytes -ge 1MB) { return ('{0:N1} MB' -f ($bytes / 1MB)) }
  if ($bytes -ge 1KB) { return ('{0:N0} KB' -f ($bytes / 1KB)) }
  return ($bytes.ToString() + ' B')
}

# MSYS 系工具更喜欢正斜杠的 Windows 路径
$KeyForSsh = $Key.Replace('\', '/')
$batchPath = (Join-Path $ProjectRoot '.deploy\sftp-batch.txt').Replace('\', '/')

if (-not (Test-Path -LiteralPath $Key)) {
  throw "找不到 SSH 私钥：$Key  （请先按说明文档保存私钥）"
}

# ---------- 1. 构建 ----------
if (-not $SkipBuild) {
  Write-Host '==> 构建网站 (npm run build)...' -ForegroundColor Cyan
  npm run build
  if ($LASTEXITCODE -ne 0) { throw '构建失败，已中止' }
} else {
  Write-Host '==> 跳过构建，直接使用现有 dist' -ForegroundColor Cyan
}

$distRoot = Join-Path $ProjectRoot 'dist'
if (-not (Test-Path -LiteralPath $distRoot)) { throw 'dist 目录不存在，请先构建' }

# ---------- 2. 计算 dist 里每个文件的哈希 ----------
Write-Host '==> 扫描 dist 并计算哈希...' -ForegroundColor Cyan
$current = @{}
Get-ChildItem -LiteralPath $distRoot -Recurse -File | ForEach-Object {
  $rel = $_.FullName.Substring($distRoot.Length + 1).Replace('\', '/')
  $current[$rel] = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
}

# ---------- 3. 和上次上传清单对比 ----------
$manifestPath = Join-Path $ProjectRoot '.deploy\deploy-manifest.json'
$manifest = @{}
if (-not $Full -and (Test-Path -LiteralPath $manifestPath)) {
  $obj = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
  foreach ($p in $obj.PSObject.Properties) { $manifest[$p.Name] = [string]$p.Value }
}

$toUpload = @()
foreach ($k in $current.Keys) {
  if ($Full) { $toUpload += $k; continue }
  if (-not $manifest.ContainsKey($k) -or $manifest[$k] -ne $current[$k]) { $toUpload += $k }
}
$toDelete = @()
if (-not $Full) {
  $toDelete = @($manifest.Keys | Where-Object { -not $current.ContainsKey($_) })
}
$toUpload = @($toUpload | Sort-Object)
$toDelete = @($toDelete | Sort-Object)

$uploadBytes = 0
foreach ($rel in $toUpload) {
  $uploadBytes += (Get-Item -LiteralPath (Join-Path $distRoot ($rel -replace '/', '\'))).Length
}

# ---------- 4. 预览 ----------
Write-Host ''
Write-Host ('待上传：{0} 个文件（{1}）' -f $toUpload.Count, (Format-Size $uploadBytes)) -ForegroundColor Green
if ($toUpload.Count -gt 0) {
  $toUpload | Select-Object -First 15 | ForEach-Object { Write-Host ('  + ' + $_) }
  if ($toUpload.Count -gt 15) { Write-Host ('  ... 还有 ' + ($toUpload.Count - 15) + ' 个') }
}
Write-Host ('待删除：{0} 个文件' -f $toDelete.Count) -ForegroundColor Yellow
if ($toDelete.Count -gt 0) {
  $toDelete | Select-Object -First 10 | ForEach-Object { Write-Host ('  - ' + $_) }
}
Write-Host ''

if ($DryRun) {
  Write-Host '（-DryRun 预览模式，未做任何上传）' -ForegroundColor Magenta
  exit 0
}
if ($toUpload.Count -eq 0 -and $toDelete.Count -eq 0) {
  Write-Host '没有变化，无需上传。' -ForegroundColor Green
  exit 0
}

# ---------- 5. 尽量用 ssh-agent 缓存口令 ----------
& $sshAdd -l 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Host '==> 把密钥加入 ssh-agent（请输入密钥口令一次）...' -ForegroundColor Cyan
  & $sshAdd $KeyForSsh
  if ($LASTEXITCODE -ne 0) {
    Write-Host '    ssh-agent 不可用，稍后 ssh/scp 会直接询问口令。' -ForegroundColor Yellow
  }
}

# ---------- 6. 打包待上传文件（路径放进 UTF-8 清单文件，避免中文/空格出问题） ----------
$listPath = (Join-Path $ProjectRoot '.deploy\deploy-files.txt')
$tarPath  = (Join-Path $ProjectRoot '.deploy\deploy.tmp.tar')
$delPath  = (Join-Path $ProjectRoot '.deploy\deploy-del.sh')

[IO.Directory]::CreateDirectory((Split-Path $listPath)) | Out-Null
# 注意：必须用 LF 换行。CRLF 会让 Linux 上的 sh/tar 把 \r 当成文件名的一部分。
[IO.File]::WriteAllText($listPath, ($toUpload -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))

Remove-Item -LiteralPath $tarPath -Force -ErrorAction SilentlyContinue
& $tar -cf $tarPath -C dist -T $listPath
if ($LASTEXITCODE -ne 0) { throw '打包待上传文件失败' }

$tarBytes = (Get-Item -LiteralPath $tarPath).Length

# 待删除的文件写成一段远程 shell 脚本，随包一起传过去执行（同样用 LF 换行）
$delLines = @()
foreach ($rel in $toDelete) { $delLines += ("rm -f -- '" + $RemoteDir + '/' + $rel + "'") }
[IO.File]::WriteAllText($delPath, ($delLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))

# ---------- 7. 上传并应用 ----------
$commonOpts = @('-o', 'StrictHostKeyChecking=accept-new', '-o', 'HostKeyAlgorithms=ssh-ed25519', '-P', $Port, '-i', $KeyForSsh)

Write-Host ('==> 上传压缩包（{0}）...' -f (Format-Size $tarBytes)) -ForegroundColor Cyan
& $scp @commonOpts $tarPath ($Server + ':/tmp/deploy-site.tar')
if ($LASTEXITCODE -ne 0) { throw '上传压缩包失败' }

if ($toDelete.Count -gt 0) {
  & $scp @commonOpts $delPath ($Server + ':/tmp/deploy-site-del.sh')
  if ($LASTEXITCODE -ne 0) { throw '上传删除清单失败' }
}

Write-Host '==> 在服务器上解包并应用删除...' -ForegroundColor Cyan
$remoteCmd = 'tar -xf /tmp/deploy-site.tar -C ' + $RemoteDir + '; rm -f /tmp/deploy-site.tar; if [ -f /tmp/deploy-site-del.sh ]; then sh /tmp/deploy-site-del.sh; rm -f /tmp/deploy-site-del.sh; fi; echo DEPLOY-DONE'
& $ssh @commonOpts $Server $remoteCmd
if ($LASTEXITCODE -ne 0) { throw '服务器上执行解包/删除失败' }

Remove-Item -LiteralPath $tarPath, $listPath, $delPath -Force -ErrorAction SilentlyContinue

# ---------- 8. 更新清单 ----------
$current | ConvertTo-Json | Set-Content -LiteralPath $manifestPath -Encoding UTF8

Write-Host ''
Write-Host ('完成：上传 {0} 个文件（{1}），删除 {2} 个文件。' -f $toUpload.Count, (Format-Size $uploadBytes), $toDelete.Count) -ForegroundColor Green
Write-Host ('清单已更新：{0}' -f $manifestPath)
