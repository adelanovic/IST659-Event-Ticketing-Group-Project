@echo off
rem Stop the website. The event_tickets database is kept; to reset it, re-run
rem sql\concert_tickets_up_down.sql.
cd /d "%~dp0"
docker compose down || exit /b 1
echo Site stopped.
