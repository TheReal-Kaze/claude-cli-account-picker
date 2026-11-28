@echo off
rem Claude account picker for cmd.exe. With this folder ahead of claude.exe in PATH, typing
rem `claude` in Command Prompt runs this file. It hands over to the PowerShell picker, which
rem shows the menu and then starts the real claude.exe.
setlocal
if defined CLAUDE_CONFIG_DIR goto direct
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\claude-cmd.ps1" %*
exit /b %ERRORLEVEL%
:direct
for /f "delims=" %%I in ('where claude.exe 2^>nul') do (
  "%%I" %*
  goto done
)
echo claude.exe was not found in PATH 1>&2
exit /b 1
:done
exit /b %ERRORLEVEL%
