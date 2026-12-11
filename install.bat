@echo off
ECHO Installing project dependencies for Windows...

ECHO Ensuring pip is up-to-date...
python -m pip install --upgrade pip

ECHO Installing all required packages...
python -m pip install -r requirements.txt

ECHO Installation complete.
pause