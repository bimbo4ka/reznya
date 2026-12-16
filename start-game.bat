@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
pushd "%~dp0" || exit /b 1
set "CLI="
set "GAME="
set "LOG=.godot\game-import.log"
if not exist "project.godot" goto missing
if not exist ".godot\" mkdir ".godot"
if not exist ".godot\" goto failed

rem Prefer the explicitly selected editor. Never fall back to a different major/minor.
if defined GODOT_EXE (
    call :probe "%GODOT_EXE:"=%"
    if not defined GAME goto missing
    goto found
)
call :search "%CD%"
call :search "%CD%\godot"
for %%G in (godot.exe godot4.exe godot4.7.exe godot4.8.exe) do if not defined GAME if not "%%~$PATH:G"=="" call :probe "%%~$PATH:G"
call :search "%~d0\Downloads"
call :search "%USERPROFILE%\Downloads"
call :search "%ProgramFiles%\Godot"
for /R "%USERPROFILE%\Downloads" %%G in (Godot_v4.*-stable_win64.exe) do if not defined GAME call :probe "%%~fG"
if not defined GAME goto missing

:found
echo Godot    "%GAME%"
echo [1/2] Импорт ресурсов...
"%CLI%" --headless --path . --import --log-file "%LOG%" >nul
if errorlevel 1 goto failed
if not exist "%LOG%" goto failed
findstr /B /C:"SCRIPT ERROR:" /C:"ERROR:" "%LOG%" >nul
if not errorlevel 1 goto failed
if /I "%~1"=="--import-only" goto success
if /I "%~1"=="--check" goto check
echo [2/2] Запуск Velvet Crown...
set "LOG=.godot\game-play.log"
rem FINDSTR returns 1 on a clean log. START can preserve that exit code.
ver >nul
start "" "%GAME%" --path "%CD%" --log-file "%LOG%"
if errorlevel 1 goto failed
goto success

:check
echo [2/2] Проверка запуска и ресурсов...
set "LOG=.godot\game-start.log"
"%CLI%" --headless --path . --log-file "%LOG%" --quit
if errorlevel 1 goto failed
findstr /B /C:"SCRIPT ERROR:" /C:"ERROR:" "%LOG%" >nul
if not errorlevel 1 goto failed
set "LOG=.godot\game-resources.log"
"%CLI%" --headless --path . --log-file "%LOG%" --script tests/resources.gd
if errorlevel 1 goto failed
findstr /B /C:"PASS " "%LOG%" >nul || goto failed
findstr /B /C:"SCRIPT ERROR:" /C:"ERROR:" "%LOG%" >nul
if not errorlevel 1 goto failed
echo Проверка пройдена.

:success
popd
exit /b 0

:search
if defined GAME exit /b 0
if not exist "%~1\" exit /b 0
for %%G in ("%~1\godot.exe" "%~1\godot4.exe" "%~1\Godot_v4.*-stable_win64.exe") do call :probe "%%~fG"
for /D %%D in ("%~1\Godot_v4.*-stable_win64*") do for %%G in ("%%~fD\Godot_v4.*-stable_win64.exe") do call :probe "%%~fG"
exit /b 0

:probe
if defined GAME exit /b 0
if not exist "%~1" exit /b 0
if exist "%~1\" exit /b 0
set "CLI=%~f1"
if exist "%~dpn1_console.exe" set "CLI=%~dpn1_console.exe"
"%CLI%" --version >".godot\editor-version.txt" 2>&1
if errorlevel 1 exit /b 0
findstr /B /L /C:"4.7." /C:"4.8." ".godot\editor-version.txt" >nul || exit /b 0
set "GAME=%~f1"
if exist "%CLI:_console.exe=.exe%" set "GAME=%CLI:_console.exe=.exe%"
exit /b 0

:missing
echo Не найден редактор Godot 4.7 или 4.8 для Windows.
echo Поместите редактор рядом с этим файлом или укажите полный путь в GODOT_EXE.
if exist "build\PinkStep-Noir.exe" (
    echo Версию со встречей в клубе можно запустить через build\PinkStep-Noir.exe.
) else if exist "build\PinkStep.exe" (
    echo Без редактора можно играть через build\PinkStep.exe.
)
goto error

:failed
echo Не удалось выполнить команду Godot. Подробности в "%CD%\%LOG%".
:error
if "%~1"=="" pause
popd
exit /b 1
