@echo off
setlocal
cd /d "%~dp0"
title Neural Gig - one-time setup
echo.
echo  ==========================================================
echo   Neural Gig - one-time setup
echo   1. builds the FreelanceDB database in SQL Server Express
echo   2. writes the .env settings file
echo   3. installs the API server
echo  ==========================================================
echo.

where node >nul 2>nul
if errorlevel 1 (
  echo  [X] Node.js is not installed. Install version 20 or later from https://nodejs.org
  echo      then run setup.bat again.
  pause & exit /b 1
)
where sqlcmd >nul 2>nul
if errorlevel 1 (
  echo  [X] sqlcmd was not found.
  echo      Easiest fix: open database\FreelanceDB_Full.sql in SSMS and press F5,
  echo      then run setup.bat again and type N when it asks to build the database.
  echo      Or install sqlcmd: winget install sqlcmd
  set "SKIPDB=1"
)

set "DBUSER=sa"
set /p "DBUSER=SQL Server login (press Enter for sa): "
set "DBPASS="
set /p "DBPASS=Password for %DBUSER%: "
if "%DBPASS%"=="" ( echo  [X] A password is needed. & pause & exit /b 1 )

if defined SKIPDB goto writeenv
echo.
echo  WARNING: this DELETES any existing FreelanceDB database (for example the old
echo  NexusAI version) and builds the corrected one with fresh sample data.
set "GO=Y"
set /p "GO=Build the database now? (Y/N, Enter = Y): "
if /i not "%GO%"=="Y" goto writeenv

echo.
echo  Building FreelanceDB ...
set "DBHOST=localhost,1433"
set "DBINST="
sqlcmd -S "%DBHOST%" -U "%DBUSER%" -P "%DBPASS%" -C -I -b -i "database\FreelanceDB_Full.sql" -o setup_sql.log
if errorlevel 1 (
  echo  Port 1433 did not work, trying localhost\SQLEXPRESS ...
  set "DBHOST=localhost\SQLEXPRESS"
  set "DBINST=SQLEXPRESS"
  sqlcmd -S "localhost\SQLEXPRESS" -U "%DBUSER%" -P "%DBPASS%" -C -I -b -i "database\FreelanceDB_Full.sql" -o setup_sql.log
  if errorlevel 1 (
    echo.
    echo  [X] The database script failed. The last lines of setup_sql.log:
    powershell -NoProfile -Command "Get-Content setup_sql.log -Tail 15"
    echo.
    echo  Check the password, and that SQL Server and Windows Authentication mode is on.
    pause & exit /b 1
  )
)
echo  [OK] FreelanceDB built (17 tables, 367 sample rows). Log: setup_sql.log

:writeenv
echo.
echo  Writing .env ...
(
  echo PORT=3000
  echo DB_SERVER=localhost
  if defined DBINST (echo DB_PORT=) else (echo DB_PORT=1433)
  echo DB_INSTANCE=%DBINST%
  echo DB_NAME=FreelanceDB
  echo DB_USER=%DBUSER%
  echo DB_PASSWORD=%DBPASS%
  echo DB_ENCRYPT=false
  echo SESSION_SECRET=ng-%RANDOM%%RANDOM%-%RANDOM%%RANDOM%-%RANDOM%%RANDOM%-%RANDOM%
  echo GOOGLE_CLIENT_ID=
  echo ALLOW_DEMO_GOOGLE=true
  echo ALLOWED_ORIGIN=*
) > .env
echo  [OK] .env written

echo.
echo  Installing the API server (npm install) ...
call npm install --no-audit --no-fund
if errorlevel 1 ( echo  [X] npm install failed. & pause & exit /b 1 )

echo.
echo  ==========================================================
echo   Setup finished. Double-click start.bat to run the server.
echo  ==========================================================
pause
