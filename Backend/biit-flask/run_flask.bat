@echo off
REM ---------- Change directory to your project ----------
cd /d C:\Users\Hp\Desktop\biit-flask

REM ---------- Activate virtual environment ----------
call venv\Scripts\activate.bat

REM ---------- Run Flask app ----------
python app.py

REM ---------- Keep the window open ----------
pause
