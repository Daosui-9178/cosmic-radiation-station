# 用 GitHub 仓库存评论（Waline）

> **状态：已再次移除（2026-12-11）**
> 前端组件与依赖已删除，恢复步骤见本文清单与附录 A/B。
> 服务端仓库（`Daosui-9178/site-comments`）与数据仓库（`blog-comments`）保留着，
> 之后想再启用时，只需把 Vercel 项目重新连到 site-comments 仓库并重启本文流程。

## 重新接入清单（4 步）

1. 安装依赖：`npm install @waline/client`
2. 新建 `src/components/Comments.astro`，内容见文末 **附录 A**
3. 在 `src/pages/articles/[slug].astro` 里加 `import Comments from '../../components/Comments.astro';`，并在 `</article>` 后渲染 `<Comments />`
4. 在 `src/styles/global.css` 末尾补上 **附录 B** 的样式

然后按下面的步骤部署服务端、拿到地址，填进组件的 `WALINE_SERVER`。

---

> 思路：Waline 服务端部署在 Vercel（免费），评论数据以文件形式提交到你指定的 GitHub 仓库。
> 不需要注册任何数据库服务。

---

## 一、建一个专门存评论的仓库

1. GitHub → **New repository**
2. 名字随意，建议 `blog-comments`
3. 可见性：**Private（私有）** 更稳，评论不会公开在仓库里
4. 勾选 **Add a README file**（空仓库也能用，但有 README 更直观）
5. 创建

完成后记下仓库全名，格式是 `用户名/仓库名`，例如 `daosui/blog-comments`。

---

## 二、生成访问令牌（Personal Access Token）

1. GitHub 右上角头像 → **Settings**
2. 左侧最下方 → **Developer settings**
3. **Personal access tokens → Fine-grained tokens** → **Generate new token**
4. 填写：
   - **Token name**：`waline-comments`
   - **Expiration**：1 年（到期后要重新生成并更新 Vercel 变量）
   - **Repository access**：选 **Only select repositories** → 勾选刚才的 `blog-comments`
   - **Permissions → Repository permissions → Contents**：设为 **Read and write**
     （这是唯一需要的权限，其他保持 No access）
5. 点 **Generate token**，把 `github_pat_...` 开头的字符串**立刻复制保存**
   （页面关掉后就再也看不到了）

---

## 三、把 Waline 服务端部署到 Vercel

1. 打开官方一键部署链接（用 GitHub 登录 Vercel）：

   ```
   https://vercel.com/new/clone?repository-url=https%3A%2F%2Fgithub.com%2Fwalinejs%2Fwaline%2Ftree%2Fmain%2Fexample
   ```

2. 点 **Deploy**，等它部署完，会得到一个地址，例如
   `https://waline-abc123.vercel.app`

---

## 四、配置环境变量

进入这个 Vercel 项目 → **Settings → Environment Variables**，逐个添加：

| 变量名 | 值 | 说明 |
|---|---|---|
| `GITHUB_TOKEN` | `github_pat_...` | 第二步生成的令牌 |
| `GITHUB_REPO` | `daosui/blog-comments` | 你的仓库全名 |
| `GITHUB_PATH` | `data` | 可选，评论文件存放的目录 |
| `JWT_TOKEN` | 随便一串长随机字符（建议 ≥32 位） | **必填**。注册 / 登录时用它签发令牌，不填会报 500 |
| `SITE_NAME` | `岩户稻岁的未来电波基地` | 可选，通知邮件里显示的名字 |
| `SITE_URL` | 你的网站地址 | 可选，站点上线后再填 |

**关键一步**：加完后去 **Deployments → 最新一次右侧「⋯」→ Redeploy**，
环境变量只有在重新部署后才生效。

---

## 五、注册管理员

1. 打开你的 Waline 地址（`https://waline-xxx.vercel.app`），能看到 Waline 的欢迎页就说明服务正常
2. 访问 `https://waline-xxx.vercel.app/ui/register`
3. **注册的第一个账号就是管理员**，以后在 `/ui` 里管理评论

---

## 六、把地址填进项目

打开 [`src/components/Comments.astro`](../src/components/Comments.astro)，填上服务地址：

```ts
const WALINE_SERVER = 'https://waline-xxx.vercel.app';
```

保存后：

```bash
npm run dev
```

打开任意一篇文章（如 `/articles/design-notes/`），页面底部就会出现评论区。
提交一条测试评论后，去 GitHub 仓库看，应该能看到 `data/` 目录下新增了评论文件。

---

## 常见问题

| 现象 | 原因 | 解决 |
|---|---|---|
| 注册 / 登录报 `500: The first argument must be of type string or an instance of Buffer...` | `JWT_TOKEN` 或 `GITHUB_TOKEN` 环境变量没生效 | 在 Vercel 添加/检查这两个变量后 **Redeploy**（只在 Settings 里保存不生效） |
| 评论区一直转圈 / 控制台报 500 | 服务端环境变量没生效 | 回 Vercel 确认变量名拼写，然后 **Redeploy** |
| 报 401 Bad credentials | 令牌错或已过期 | 重新生成令牌，更新 `GITHUB_TOKEN` |
| 报 404 | 仓库名写错，或令牌没勾选该仓库 | 检查 `GITHUB_REPO` 格式 `用户名/仓库名`；确认令牌的 Repository access 包含它 |
| 提交评论后仓库没变化 | 令牌权限不足 | Contents 权限必须是 **Read and write** |
| 后台登录不了 | 没注册管理员 | 先访问 `/ui/register` 注册第一个账号 |

---

## 安全提醒

- `GITHUB_TOKEN` 只存在 Vercel 环境变量里，**不要写进任何会公开的代码**
- 令牌权限只给 `Contents: Read and write`，只对 `blog-comments` 这一个仓库生效
- 设置 **Expiration**，到期前记得更新（或设日历提醒）
- 博客上线后可在 Waline 后台设置里开启「评论审核」和 `SECURE_DOMAINS` 防滥用

---

## 附录 A：`src/components/Comments.astro`

```astro
---
// Waline 评论组件（只用于「文章」栏目）
import '@waline/client/style';

// 部署好 Waline 后，把服务地址填到这里（以 https:// 开头，结尾不要加 /）
// 例如：const WALINE_SERVER = 'https://my-waline.vercel.app';
const WALINE_SERVER = '';
const isDev = import.meta.env.DEV;
---

{
  WALINE_SERVER ? (
    <section class="comments">
      <h2>评论</h2>
      <div id="waline" data-server-url={WALINE_SERVER} />
      <script>
        const el = document.getElementById('waline');

        if (el) {
          import('@waline/client').then(({ init }) => {
            init({
              el,
              serverURL: el.dataset.serverUrl || '',
              lang: 'zh-CN',
            });
          });
        }
      </script>
    </section>
  ) : (
    isDev && (
      <p class="comments-hint">
        评论区尚未启用：先部署 Waline 服务，再把地址填入
        <code>src/components/Comments.astro</code> 的 WALINE_SERVER。
      </p>
    )
  )
}
```

## 附录 B：评论区样式（追加到 `global.css` 末尾）

```css
/* ============================================
   文章页评论区（Waline）
   ============================================ */
.comments {
  margin-top: 3rem;
  padding-top: 1.5rem;
  border-top: 1px solid var(--border);
}

.comments h2 {
  margin: 0 0 1rem;
  font-size: 1.1rem;
}

.comments-hint {
  margin-top: 2rem;
  color: var(--muted);
  font-size: 0.85rem;
}
```
