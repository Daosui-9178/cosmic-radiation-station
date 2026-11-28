---
title: npm 装依赖报 EPERM 的排查过程
description: 一次 Windows 上 npm 缓存被占用的踩坑记录
date: 2026-11-24
tags: [踩坑, npm]
---

## 现象

运行 `npm install` 时直接中断，终端里只剩一行提示：

```
npm error code EPERM
npm error syscall open
npm error path C:\Users\...\AppData\Local\npm-cache\_cacache\tmp\...
```

## 排查顺序

1. **先看完整日志**：npm 会把详细过程写到 `npm-cache\_logs\` 下的 `.log` 文件，里面的 `syscall` 和 `path` 最能说明问题
2. **清缓存**：`npm cache clean --force`
3. **关掉杀毒软件的实时防护**：有些安全软件会锁住正在写入的临时文件
4. **换个目录重试**：排除当前目录权限问题

## 结论

问题出在缓存目录里的临时文件被占用，导致 npm 无法写入。清掉缓存后就恢复了。

## 经验总结

- 遇到 `EPERM`、`EBUSY` 这类错误，先怀疑「文件被别的程序占着」
- 报错信息别只看最后一行，往上翻通常能找到真正的原因
- 始终装最新 LTS 版 Node.js，能少踩很多工具链的坑

> 排查问题最有用的工具，其实是「把错误信息读完」。
