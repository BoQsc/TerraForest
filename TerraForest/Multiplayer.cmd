@rem SPDX-License-Identifier: 0BSD
@echo off
if /i "%~1"=="--check" goto check
python -B "%~dp0tools\play_pushed.py"
if not errorlevel 1 exit /b 0
pause
exit /b 1

:check
python -B "%~dp0tools\play_pushed.py" --check
exit /b %errorlevel%
