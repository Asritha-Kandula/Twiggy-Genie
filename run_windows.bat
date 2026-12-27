@echo off
setlocal
cd /d "%~dp0"
echo.
echo  ======================================
echo       TWIGGY GENIE - ROUND 2
echo  ======================================
echo.
where py >nul 2>nul
if errorlevel 1 (
  echo Python launcher was not found. Install Python 3.11 or 3.12 from python.org and tick "Add Python to PATH".
  pause
  exit /b 1
)
if not exist ".venv\Scripts\python.exe" (
  echo Creating virtual environment...
  py -3.12 -m venv .venv
  if errorlevel 1 py -3.11 -m venv .venv
  if errorlevel 1 (
    echo Could not create virtual environment. Please install Python 3.11 or 3.12.
    pause
    exit /b 1
  )
)
echo Installing / checking project dependencies...
.venv\Scripts\python.exe -m pip install --upgrade pip
.venv\Scripts\python.exe -m pip install -r requirements.txt
if errorlevel 1 (
  echo Dependency installation failed. Check your internet connection and Python version.
  pause
  exit /b 1
)
if not exist ".env" copy .env.example .env >nul
echo.
echo Open http://127.0.0.1:8000 in your browser.
echo API docs: http://127.0.0.1:8000/docs
echo MCP endpoint: http://127.0.0.1:8000/mcp
echo Press CTRL+C in this window to stop the app.
echo.
.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
pause
