@echo off
rem The 7 Wonders server (ON7b). Double-click to start it; close this window
rem to stop it. Every game in progress is kept on disk and picked up again
rem the next time the server starts, so closing it loses nothing.
rem
rem Friends reach it through playit.gg, whose program must be running too
rem (docs/18-hosting-guide.md).

title 7 Wonders server
"D:\Godot\Godot Engine\Godot_v4.7.2-stable_win64_console.exe" --headless --path "%~dp0..\7-wonders" -- --server
echo.
echo The server has stopped. Press any key to close this window.
pause >nul
