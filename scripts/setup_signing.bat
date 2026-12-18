@echo off
setlocal
cd /d "%~dp0.."
echo == Install Python deps ==
python -m pip install -r Store\requirements.txt
if errorlevel 1 goto fail
echo.
echo == Check GitHub CLI ==
gh auth status
if errorlevel 1 (
  echo Please run: gh auth login
  goto fail
)
echo.
echo == Interactive setup ==
python Store\setup.py
if errorlevel 1 goto fail
echo.
echo == Setup finished ==
goto end
:fail
echo SETUP FAILED
exit /b 1
:end
endlocal
