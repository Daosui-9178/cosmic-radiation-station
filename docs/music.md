# 音乐播放器使用说明

播放器悬浮在左下角导航栏上方，与导航栏同色。曲目由 `public/music/playlist.json` 维护。

## 添加音乐（3 步）

1. 把音频文件放进 `public/music/`，例如：

   ```
   public/music/my-song.mp3
   ```

2. 封面图可选，建议正方形，放进 `public/music/covers/`，例如：

   ```
   public/music/covers/my-song.jpg
   ```

3. 编辑 `public/music/playlist.json`：

   ```json
   {
     "tracks": [
       {
         "title": "歌名",
         "artist": "歌手（可省略）",
         "src": "/music/my-song.mp3",
         "cover": "/music/covers/my-song.jpg"
       }
     ]
   }
   ```

   - `src` 必须填，以 `/music/` 开头
   - `cover` 可省略，省略时使用默认封面 `/music/default-cover.svg`
   - 多首歌就在 `tracks` 数组里继续加

## 改完怎么生效

- 本地：刷新页面即可（playlist.json 和音频文件都在 `public/` 下，不需要重新构建）
- 上线：`git add . && git commit && git push`，等 Vercel 自动部署

## 支持的格式

浏览器能直接播放的格式都可以：mp3、ogg、m4a、wav 等。
建议用 **mp3**（兼容性最好），单曲控制在 10MB 以内体验更佳。

## 自动提取封面

如果音频文件自带专辑封面（ID3 标签里的 APIC 帧），可以运行：

```bash
python docs/tools/extract-covers.py
```

脚本会扫描 `public/music/*.mp3`，把封面提取到 `public/music/covers/<同名>.jpg`（最长边 640px、JPEG 压缩），
已存在同名封面时自动跳过（加 `--force` 可覆盖）。

提取完在 `playlist.json` 里给对应曲目加上：

```json
"cover": "/music/covers/xxx.jpg"
```

