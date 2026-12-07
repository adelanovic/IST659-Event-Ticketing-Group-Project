@echo off
rem Start the website in Docker. Before the first start: start learn-databases,
rem run sql\copy_csvs_to_sqlserver.bat, then run sql\concert_tickets_up_down.sql.
cd /d "%~dp0"
docker compose up -d --build || exit /b 1
echo.
echo Starting... (about 10 seconds)
echo   Site:     http://127.0.0.1:5000
echo   Venue:    demo.venue@example.com / DemoVenue2026!
echo   Customer: demo.customer@example.com / DemoCustomer2026!
echo   Logs:     docker compose logs -f web
