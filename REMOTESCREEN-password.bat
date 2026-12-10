@echo off
setlocal
:askip
set FIP=
set /p FIP=Force IP address: 
if "%FIP%"=="" goto askip
:askpw
set RSPW=
set /p RSPW=New Remote Screen password (letters and numbers only): 
if "%RSPW%"=="" goto askpw
set KEY=
if exist "%USERPROFILE%\.ssh\lcronx_force" set KEY=-i "%USERPROFILE%\.ssh\lcronx_force"
ssh %KEY% -o StrictHostKeyChecking=accept-new root@%FIP% "mm=$(cat /dev/shm/.mmPath) && printf '%%s\n' '%RSPW%' > $mm/AddOns/REMOTESCREEN/password.txt && echo password changed - used from the next connection"
pause
