@echo off
setlocal
:askip
set FIP=
set /p FIP=Force IP address: 
if "%FIP%"=="" goto askip
set KEY=
if exist "%USERPROFILE%\.ssh\lcronx_force" set KEY=-i "%USERPROFILE%\.ssh\lcronx_force"
ssh %KEY% -o StrictHostKeyChecking=accept-new root@%FIP% "tail -n 60 /tmp/remotescreen.log"
pause
