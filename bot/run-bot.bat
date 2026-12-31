@echo off
chcp 65001 >nul
title Telegram gift bot (running)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-bot.ps1"
echo.
pause
