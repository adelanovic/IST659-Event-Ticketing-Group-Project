# Concert Tickets website

Registration and login for two kinds of accounts:

- **Customers** (`/register`): a row in `accounts` plus a row in `customers`.
- **Venues** (`/register/venue`): a row in `accounts`, linked from `venues.account_id`.
  A venue either claims one of the Ticketmaster venues (search by name or city;
  each venue can be claimed once) or adds a new venue. Its page lists its events.

Data lives in the `event_tickets` database on SQL Server, which the team's
UP/DOWN script (`sql/concert_tickets_up_down.sql`) builds and loads. The website
never creates or changes tables; on start it only checks the script has been run.
Passwords are stored only as Argon2id hashes.

## Run it in Docker (recommended)

Needs Docker Desktop, installed and running. Step-by-step instructions with
troubleshooting are in the [project README](../README.md#quick-start-run-the-website).

1. Start SQL Server, from the course's
   [`learn-databases`](https://github.com/mafudge/learn-databases) project (keep the
   folder named `learn-databases`; the website joins its Docker network,
   `learn-databases_learndb_net`):

   ```powershell
   cd <path to>\learn-databases
   docker-compose up -d
   ```

2. Build the database, from the project folder: run `.\sql\copy_csvs_to_sqlserver.bat`,
   then run `sql\concert_tickets_up_down.sql` in Azure Data Studio.

3. Start the site, from this `website` folder:

   ```powershell
   copy .env.example .env      # first time only; set DB_PASSWORD to learn-databases' MSSQL_SA_PASSWORD
   .\up.bat                    # start the site
   .\down.bat                  # stop the site (the database is kept)
   ```

Open http://127.0.0.1:5000. On start the container waits up to 60 seconds for
SQL Server, checks that `event_tickets` and its tables exist, adds two demo
logins if they're missing, then starts gunicorn. The first start takes 1 to 2
minutes while the image builds.

| Login | Password | What it is |
|---|---|---|
| `demo.venue@example.com` | `DemoVenue2026!` | Venue account managing Smalls Jazz Club |
| `demo.customer@example.com` | `DemoCustomer2026!` | Customer account |

| Task | Command |
|---|---|
| Rebuild after code changes (keeps data) | `.\up.bat` |
| See logs | `docker compose logs -f web` |
| Stop the site | `.\down.bat` |
| Reset the data | `.\down.bat`, re-run the UP/DOWN script, then `.\up.bat` |

If the logs say *"Database event_tickets doesn't exist"* or *"is missing tables"*,
run the UP/DOWN script (step 2) and start the site again.

## Run it without Docker

Needs Python 3.12 or newer. Double-click `run.bat`, or run `.\run.bat` in this folder. It creates `.venv` on
first use and starts the site at http://127.0.0.1:5000, connecting to the same
SQL Server through `localhost:1433`. Stop the Docker container first, since both
use port 5000.

Running `python app.py` with your normal Python fails because Flask is only
installed in `.venv`.

## Seeing the data

- `.venv\Scripts\python show_accounts.py` lists every account and what it's linked to.
- In Azure Data Studio: database `event_tickets`, tables `dbo.accounts`,
  `dbo.customers`, `dbo.venues`, `dbo.events` and the rest.

## Tests

```powershell
.venv\Scripts\python -m pip install -r requirements-dev.txt   # first time only
.venv\Scripts\python -m pytest
```

The tests build the same tables in a temporary SQLite database with a few sample
venues and events, so they don't need SQL Server and never change your data. They
cover customer and venue registration, login, page access by account type, CSRF
protection, venue claiming, event listing, search and the customer pages.

## Settings (`.env`)

| Setting | Meaning |
|---|---|
| `SECRET_KEY` | Signs login cookies. Leave blank to have one generated. |
| `DB_HOST`, `DB_PORT` | `localhost` / `1433` for `run.bat`. Docker overrides `DB_HOST` to `mssql`. |
| `DB_USER`, `DB_PASSWORD` | SQL Server login (the learn-databases `sa` account by default) |
| `DB_NAME` | `event_tickets`, the database the UP/DOWN script builds |
| `SITE_NAME` | Name shown in the header |

## Files

| File | What it does |
|---|---|
| `app.py` | Pages: home, show search (`/events`), show, artist and venue pages, customer and venue registration, log in/out, customer account, venue owner page and event listing |
| `db.py` | Database connection and table definitions matching the UP/DOWN script; checks the script has been run |
| `prestart.py` | Runs when the container starts: waits for SQL Server, checks the database, adds the demo logins |
| `config.py` | Reads settings from `.env` |
| `templates/`, `static/` | HTML and CSS |
| `Dockerfile`, `docker-compose.yml` | Container image and how it joins the SQL Server network |
| `up.bat`, `down.bat` | Start and stop the site |
| `show_accounts.py` | Prints every account |
| `tests/` | Automated tests (`pytest`) |
| `requirements.txt`, `requirements-dev.txt` | Exact package versions for the site, plus pytest for the tests |

## Security choices

- Passwords are hashed with Argon2id (`argon2-cffi`), never stored or logged in plain text.
- Login gives the same error for a wrong email or a wrong password, and takes the same time either way.
- Forms carry a CSRF token; the session cookie is HttpOnly and SameSite=Lax.
- Emails are stored lowercase and must be unique.
- The container runs as a non-root user.

For a class project this connects as `sa`. A real deployment would use a
dedicated SQL login with rights only on `event_tickets`, HTTPS, and login rate limiting.

## References

Anthropic. (2026). *Claude Code* (Claude Opus 5.5, model `claude-opus-5-5`) [AI coding assistant]. https://claude.com/claude-code

### How AI was used

This website was generated with Claude Code, an AI coding assistant, working from
the team's prompts and design decisions, in November and December 2026. The team
directed the work, reviewed and tested the results, and is responsible for the
final submission.

Generated with AI assistance:

- All website code: `app.py`, `db.py`, `config.py`, `prestart.py`, `show_accounts.py`
- The page templates (`templates/`) and visual design (`static/style.css`)
- The Docker setup (`Dockerfile`, `docker-compose.yml`, `up.bat`, `down.bat`, `run.bat`)
- The automated tests (`tests/`)

Per the project charter, the team writes the conceptual and logical data models
and the project's SQL file; this website is the AI-assisted frontend.
