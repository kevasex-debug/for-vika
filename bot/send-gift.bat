@echo off
chcp 65001 >nul
title Send gift via Telegram bot
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0send-gift.ps1"
echo.
pause
