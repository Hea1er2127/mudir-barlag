@echo off
rem Starts the Mudir barlag exam server. Keep this window open during exams.
cd /d "%~dp0"
if exist bin\mudir_barlag_server.exe (
  bin\mudir_barlag_server.exe --port 8080 --data exams.db --web web
) else (
  dart run bin/mudir_barlag_server.dart --port 8080 --data exams.db --web web
)
pause
