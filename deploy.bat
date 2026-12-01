@echo off
rem 双击或命令行运行：自动构建并增量上传网站到服务器
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0deploy.ps1" %*
