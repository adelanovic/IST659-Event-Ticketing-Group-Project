"""Database connection and the tables the website uses.

The database itself is built by the team's UP/DOWN script
(sql/event_tickets_up_down.sql). These definitions mirror that script so the
website can query it. On SQL Server the website never creates or changes tables;
it only checks that the script has been run. For the automated tests (SQLite) it
creates the same tables in a throwaway database.
"""

import re
import time

from sqlalchemy import (Boolean, CheckConstraint, Column, Date, DateTime, ForeignKey, Index,
                        Integer, MetaData, Numeric, String, Table, Time, Unicode,
                        UniqueConstraint, create_engine, inspect, text)
from sqlalchemy.engine import make_url
from sqlalchemy.exc import OperationalError

import config

engine = create_engine(config.DATABASE_URL, pool_pre_ping=True)
metadata = MetaData()

accounts = Table(
    "accounts", metadata,
    Column("account_id", Integer, primary_key=True, autoincrement=True),
    Column("email", String(254), nullable=False, unique=True),       # stored lowercase
    Column("password_hash", String(255), nullable=False),            # Argon2id hash, never the password
    Column("account_type", String(20), nullable=False),
    Column("is_active", Boolean, nullable=False, default=True),
    Column("created_at", DateTime, nullable=False),
    Column("updated_at", DateTime),
    Column("last_login_at", DateTime),
    CheckConstraint("account_type IN ('customer', 'venue', 'admin')", name="ck_accounts_account_type"),
)

# A customer's profile shares its key with accounts (one-to-one).
customers = Table(
    "customers", metadata,
    Column("account_id", Integer, ForeignKey("accounts.account_id"), primary_key=True,
           autoincrement=False),
    Column("first_name", Unicode(50), nullable=False),
    Column("last_name", Unicode(50), nullable=False),
    Column("phone", String(20)),
    Column("street", Unicode(100)),
    Column("city", Unicode(60)),
    Column("state", String(2)),
    Column("postal_code", String(10)),
    Column("date_of_birth", Date),
)

venues = Table(
    "venues", metadata,
    Column("venue_id", Integer, primary_key=True, autoincrement=True),
    Column("account_id", Integer, ForeignKey("accounts.account_id")),   # venue manager; NULL = unclaimed
    Column("name", Unicode(200), nullable=False),
    Column("street", Unicode(200)),
    Column("city", Unicode(100)),
    Column("state", String(10)),
    Column("postal_code", String(12)),
    Column("country_code", String(2)),
    Column("timezone", String(40)),
    Column("capacity", Integer),
    Column("is_active", Boolean, nullable=False, default=True),
)
Index("u_venues_account_id", venues.c.account_id, unique=True,
      mssql_where=venues.c.account_id.isnot(None), sqlite_where=venues.c.account_id.isnot(None))

genres = Table(
    "genres", metadata,
    Column("genre_id", Integer, primary_key=True, autoincrement=True),
    Column("name", Unicode(50), nullable=False, unique=True),
)

artists = Table(
    "artists", metadata,
    Column("artist_id", Integer, primary_key=True, autoincrement=True),
    Column("genre_id", Integer, ForeignKey("genres.genre_id")),
    Column("name", Unicode(100), nullable=False),
)

events = Table(
    "events", metadata,
    Column("event_id", Integer, primary_key=True, autoincrement=True),
    Column("venue_id", Integer, ForeignKey("venues.venue_id"), nullable=False),
    Column("name", Unicode(200), nullable=False),
    Column("event_date", Date, nullable=False),
    Column("event_time", Time),
    Column("status", String(20), nullable=False, default="onsale"),
)

event_artists = Table(
    "event_artists", metadata,
    Column("event_id", Integer, ForeignKey("events.event_id"), primary_key=True),
    Column("artist_id", Integer, ForeignKey("artists.artist_id"), primary_key=True),
    Column("billing_order", Integer, nullable=False),
)

price_tiers = Table(
    "price_tiers", metadata,
    Column("price_tier_id", Integer, primary_key=True, autoincrement=True),
    Column("event_id", Integer, ForeignKey("events.event_id"), nullable=False),
    Column("tier_name", Unicode(50), nullable=False),
    Column("price", Numeric(10, 2), nullable=False),
    Column("quantity_total", Integer, nullable=False),
    UniqueConstraint("event_id", "tier_name", name="u_price_tiers_event_id_tier_name"),
)

# customer_id is the customer's account_id.
orders = Table(
    "orders", metadata,
    Column("order_id", Integer, primary_key=True, autoincrement=True),
    Column("customer_id", Integer, ForeignKey("customers.account_id"), nullable=False),
    Column("order_date", DateTime, nullable=False),
)

order_items = Table(
    "order_items", metadata,
    Column("order_id", Integer, ForeignKey("orders.order_id"), primary_key=True),
    Column("price_tier_id", Integer, ForeignKey("price_tiers.price_tier_id"), primary_key=True),
    Column("quantity", Integer, nullable=False),
    Column("price_paid", Numeric(10, 2), nullable=False),     # per ticket, at the time of sale
)

REQUIRED_TABLES = [t.name for t in metadata.sorted_tables]


def _wait_for_server(url, wait_seconds):
    """Wait until SQL Server accepts logins (it can take a moment after Docker starts)."""
    master = create_engine(url.set(database="master"))
    deadline = time.monotonic() + wait_seconds
    try:
        while True:
            try:
                with master.connect() as conn:
                    return conn.execute(text("SELECT DB_ID(:name)"), {"name": url.database}).scalar()
            except OperationalError as exc:
                if time.monotonic() > deadline:
                    raise SystemExit(f"Can't reach SQL Server at {url.host}:{url.port}: {exc.orig}")
                print(f"Waiting for SQL Server at {url.host}:{url.port}...")
                time.sleep(3)
    finally:
        master.dispose()


def init_db(wait_seconds=60):
    """SQL Server: check the UP/DOWN script has built the database. SQLite (tests): create it."""
    url = make_url(config.DATABASE_URL)
    if url.get_backend_name() != "mssql":
        metadata.create_all(engine)
        return
    if not url.database or not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", url.database):
        raise SystemExit(f"DB_NAME must be letters, digits and underscores, got {url.database!r}")
    if _wait_for_server(url, wait_seconds) is None:
        raise SystemExit(f"Database {url.database} doesn't exist. Run sql/event_tickets_up_down.sql first.")
    with engine.connect() as conn:
        missing = sorted(set(REQUIRED_TABLES) - set(inspect(conn).get_table_names()))
    if missing:
        raise SystemExit(f"Database {url.database} is missing tables {missing}. "
                         "Run sql/event_tickets_up_down.sql first.")
