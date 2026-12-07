@echo off
rem Copy the five CSVs into the SQL Server container so the UP/DOWN script can
rem BULK INSERT them. Converts them to UTF-16 on the way so accented names load
rem correctly; your CSV files are not changed.
rem
rem   copy_csvs_to_sqlserver.bat                    uses the CSV_DIR set below
rem   copy_csvs_to_sqlserver.bat C:\path\to\csvs    uses that folder instead
setlocal

rem ---- Settings you can change -------------------------------------------------
rem Folder with genres.csv, venues.csv, artists.csv, events.csv, event_artists.csv.
rem Default: the data\csv folder next to this script's sql folder.
set "CSV_DIR=%~dp0..\data\csv"
rem SQL Server container name (check with: docker ps)
set CONTAINER=learn-databases-mssql-1
rem ------------------------------------------------------------------------------

if not "%~1"=="" set "CSV_DIR=%~1"
set TARGET=/var/opt/mssql/import
set "STAGE=%TEMP%\concert_tickets_import"

for %%f in (genres venues artists events event_artists) do (
    if not exist "%CSV_DIR%\%%f.csv" (
        echo Can't find %%f.csv in "%CSV_DIR%".
        echo Change CSV_DIR at the top of this file, or run: %~nx0 C:\path\to\csv\folder
        exit /b 1
    )
)

docker exec -u root %CONTAINER% mkdir -p %TARGET% || (
    echo Could not reach %CONTAINER%. Start learn-databases first: docker-compose up -d
    exit /b 1
)
if not exist "%STAGE%" mkdir "%STAGE%"
for %%f in (genres venues artists events event_artists) do (
    powershell -NoProfile -Command "$t = [IO.File]::ReadAllText('%CSV_DIR%\%%f.csv', [Text.Encoding]::UTF8); [IO.File]::WriteAllText('%STAGE%\%%f.csv', $t, [Text.Encoding]::Unicode)" || exit /b 1
    docker cp "%STAGE%\%%f.csv" %CONTAINER%:%TARGET%/%%f.csv || exit /b 1
)
rem Let the SQL Server process (user mssql) read the files.
docker exec -u root %CONTAINER% chmod -R a+rX %TARGET%
rmdir /s /q "%STAGE%"
echo Copied 5 CSV files from "%CSV_DIR%" to %CONTAINER%:%TARGET%
echo Now run sql\concert_tickets_up_down.sql in Azure Data Studio.
