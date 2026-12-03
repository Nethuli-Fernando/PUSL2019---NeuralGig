@echo off
cd /d "%~dp0"
title Neural Gig - start
rem Your ngrok address (the same one that is in the website's js/config.js)
set "NGROK_URL=bulldog-player-granny.ngrok-free.dev"

if not exist node_modules ( echo Run setup.bat first. & pause & exit /b 1 )

echo Starting the Neural Gig API server on port 3000 ...
start "Neural Gig API (keep open)" cmd /k npm start
timeout /t 3 /nobreak >nul

where ngrok >nul 2>nul
if errorlevel 1 (
  echo.
  echo ngrok was not found. Start it yourself in another terminal:
  echo     ngrok http --url=%NGROK_URL% 3000
) else (
  echo Starting ngrok at https://%NGROK_URL% ...
  start "ngrok (keep open)" cmd /k ngrok http --url=%NGROK_URL% 3000
)

timeout /t 3 /nobreak >nul
start "" "http://localhost:3000/api/health"
echo.
echo Two windows are now open: the API server and ngrok. Keep both open while you
echo use or present the website. The browser tab should show  "ok":true
echo.
pause
