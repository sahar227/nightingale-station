@echo off
rem Serves the browser version on this PC only and opens it. Close this window to stop.
cd /d "%~dp0"
if not exist "build\web\index.html" (echo The browser version has not been built yet. See README.md. & pause & exit /b 1)
"tools\.venv\Scripts\python.exe" "tools\web\serve.py" --open
pause
