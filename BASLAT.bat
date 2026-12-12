@echo off
title PUBG Mobile ^& TikTok LIVE Studio - 115+ FPS Yayin Kilidi
cd /d "%~dp0"
rem Betik kendini yonetici olarak yeniden baslatir (UAC onayi ister)
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PUBG-TikTok-Studio.ps1"
