@echo off
rem Runs jahiz-editor.ps1. If it is not next to this file (only the .bat was downloaded, or it was
rem opened from inside a zip), it is downloaded from the latest release and checked first.
setlocal
rem Started from a PowerShell 7 terminal, Windows PowerShell would inherit the wrong module folders
set "PSModulePath="
set "NAME=jahiz-editor.ps1"
set "PS1=%~dp0%NAME%"
if exist "%PS1%" goto run
echo %NAME% is not next to this file. Downloading it from the latest Jahiz release...
set "DIR=%TEMP%\jahiz-bat\jahiz-editor"
set "PS1=%DIR%\%NAME%"
if not exist "%DIR%" mkdir "%DIR%"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference = 'Stop'; try { [Net.ServicePointManager]::SecurityProtocol = 'Tls12'; $u = 'https://github.com/Eslam-Nazer/jahiz/releases/latest/download/'; $w = New-Object Net.WebClient; $w.DownloadFile($u + $env:NAME, $env:PS1); $sums = $w.DownloadString($u + 'SHA256SUMS.txt'); $line = (Get-FileHash -LiteralPath $env:PS1 -Algorithm SHA256).Hash + '  ' + $env:NAME; if ($sums -notmatch [regex]::Escape($line)) { throw 'the checksum does not match' } } catch { Remove-Item -LiteralPath $env:PS1 -Force -ErrorAction SilentlyContinue; Write-Host ('Download failed: ' + $_.Exception.Message) -ForegroundColor Red; exit 1 }"
if errorlevel 1 (
  echo Check your internet connection, or put %NAME% in the same folder as this file.
  pause
  exit /b 1
)
:run
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
set "CODE=%ERRORLEVEL%"
pause
exit /b %CODE%
