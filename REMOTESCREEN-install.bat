@echo off
setlocal
cd /d "%~dp0"
echo ==============================================================
echo  REMOTESCREEN 0.1.0 - install as a MockbaMod add-on
echo  Adds ONE folder: AddOns\REMOTESCREEN  and ONE file: AddOns\run_remotescreen.sh
echo  on the Force's Mockba SD card. The Force's own system is not touched.
echo ==============================================================
:askip
set FIP=
set /p FIP=Force IP address: 
if "%FIP%"=="" goto askip
:askpw
set RSPW=
set /p RSPW=Choose the Remote Screen password (letters and numbers only): 
if "%RSPW%"=="" goto askpw
set KEY=
if exist "%USERPROFILE%\.ssh\lcronx_force" set KEY=-i "%USERPROFILE%\.ssh\lcronx_force"
echo.
echo Packing...
tar -cf REMOTESCREEN-addon.tar REMOTESCREEN
if errorlevel 1 ( echo Could not pack the files. & pause & exit /b 1 )
echo Copying to the Force (about 130 MB, about a minute)...
ssh %KEY% -o StrictHostKeyChecking=accept-new root@%FIP% "mm=$(cat /dev/shm/.mmPath) && cd $mm/AddOns && tar xf - && printf '%%s\n' '%RSPW%' > REMOTESCREEN/password.txt && sh REMOTESCREEN/manage.sh ENABLE && sleep 2 && tail -n 5 /tmp/remotescreen.log && (kill -0 $(cat /tmp/remotescreen.pid) 2>/dev/null && echo REMOTESCREEN is WAITING for a viewer on port 7447 || echo REMOTESCREEN is NOT running - run REMOTESCREEN-log.bat)" < REMOTESCREEN-addon.tar
del REMOTESCREEN-addon.tar 2>nul
echo.
echo Now open Akai's MPC Remote Screen Viewer on the PC, type the Force IP and your password.
pause
