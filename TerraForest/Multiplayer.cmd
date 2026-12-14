@rem SPDX-License-Identifier: 0BSD
@echo off
python -B "%~dp0tools\play_pushed.py"
if errorlevel 1 pause
