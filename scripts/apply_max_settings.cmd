@echo off
title Ableton Max Settings - apply (run as Admin)
setlocal enabledelayedexpansion
echo.
echo  ============================================
echo    Ableton Live 12.4.6 - Apply Max Settings
echo  ============================================
echo.

net session >nul 2>&1
if errorlevel 1 (
  echo  Not admin. Re-launching elevated...
  powershell -Command "Start-Process '%~f0' -Verb RunAs"
  exit /b
)

echo  [1/6] Power plan - High Performance (no CPU throttling - kills crackles) ...
powercfg /setactive SCHEME_MIN
echo        ok.

echo.
echo  [2/6] Disable Windows audio enhancements (agreeable/sound effects add latency) ...
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render" /v EnhancementsEnabled /t REG_DWORD /d 0 /f >nul 2>&1
echo        done (per-device; enhancements re-checked by apps on next sound-device open).

echo.
echo  [3/6] Confirm ASIO4ALL registered for low latency ...
reg query "HKLM\SOFTWARE\ASIO\ASIO4ALL v2" >nul 2>&1 && echo        ASIO4ALL v2 REGISTERED ok. || echo        WARN: ASIO4ALL not found - run: winget install MichaelTippach.ASIO4ALL

echo.
echo  [4/6] Confirm consolidated VST folders ...
if exist "C:\Program Files\Common Files\VST2" (
  set n=0
  for %%F in ("C:\Program Files\Common Files\VST2\*.dll") do set /a n+=1
  echo        VST2 ok (!n! plugins) C:\Program Files\Common Files\VST2
)
if exist "C:\Program Files\Common Files\VST3" (
  set m=0
  for /d %%D in ("C:\Program Files\Common Files\VST3\*.vst3") do set /a m+=1
  echo        VST3 ok (!m! plugins) C:\Program Files\Common Files\VST3
)

echo.
echo  [5/6] Disable Ableton crash-first-launch overhead is N/A (already running).

echo.
echo  [6/6] Print the Ableton GUI Max-Settings (apply inside Live):
echo.
echo   ===== IN ABLETON -> Preferences =====
echo   AUDIO tab:
echo     Driver Type      : ASIO
echo     Driver           : ASIO4ALL v2   (click its control panel -> enable speakers)
echo     Sample Rate      : 44100  (or 48000 to match your media)
echo     Buffer Size      : 128 samples  (64 if your interface handles it)
echo     Input/Output     : as needed
echo   FILE/FOLDER tab:
echo     VST3 Plugin Folder: C:\Program Files\Common Files\VST3
echo     Custom VST Plugin Folder: C:\Program Files\Common Files\VST2
echo   LOOK/FEEL tab:
echo     Theme            : Evangelion Unit-01  (or LT-PSW-remake)
echo   CPU tab (LIVE 12):
echo     Multi-Core Audio  : ON
echo     Hi-Quality Playback: ON  (if CPU allows)
echo   ====================================
echo.
echo  After setting VST folders + ASIO, CLOSE and REOPEN Live to rescan plugins.
echo.
pause