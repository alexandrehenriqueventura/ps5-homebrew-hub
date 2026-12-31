@echo off
title PS5 Homebrew Hub - Servidor Local
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0ps5-hub-server.ps1"
if errorlevel 1 pause
