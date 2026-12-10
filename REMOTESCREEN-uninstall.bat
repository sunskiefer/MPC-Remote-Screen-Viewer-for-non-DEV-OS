@echo off
setlocal
:askip
set FIP=
set /p FIP=Force IP address: 
if "%FIP%"=="" goto askip
set KEY=
if exist "%USERPROFILE%\.ssh\lcronx_force" set KEY=-i "%USERPROFILE%\.ssh\lcronx_force"
ssh %KEY% -o StrictHostKeyChecking=accept-new root@%FIP% "mm=$(cat /dev/shm/.mmPath) && sh $mm/AddOns/REMOTESCREEN/manage.sh UNINSTALL"
pause
