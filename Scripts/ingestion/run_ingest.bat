@echo off
cd /d "D:\itk\Onlab\logs"

"D:\itk\Onlab\logs\.venv\Scripts\python.exe" "D:\itk\Onlab\logs\scripts\ingest_raw.py" > "D:\itk\Onlab\logs\ingest_debug.log" 2>&1

exit /b %ERRORLEVEL%