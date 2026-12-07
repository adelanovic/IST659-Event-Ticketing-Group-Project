"""Runs once when the website container starts, before the web server.

1. Waits for SQL Server and checks that sql/concert_tickets_up_down.sql has built
   the database (the website never creates tables itself).
2. If DEMO_ACCOUNTS=1, adds two demo logins, like any visitor signing up would.
   Each is skipped if it already exists.

    .venv/Scripts/python prestart.py
"""

import os
from datetime import datetime

from argon2 import PasswordHasher
from sqlalchemy import case, func, insert, select, update

from db import accounts, customers, engine, events, init_db, venues

DEMO_VENUE = {"email": "demo.venue@example.com", "password": "DemoVenue2026!",
              "venue_name": "Smalls Jazz Club"}
DEMO_CUSTOMER = {"email": "demo.customer@example.com", "password": "DemoCustomer2026!",
                 "first_name": "Demo", "last_name": "Customer"}


def _new_account(conn, email, password, account_type):
    return conn.execute(insert(accounts).values(
        email=email, password_hash=PasswordHasher().hash(password), account_type=account_type,
        created_at=datetime.now(), is_active=True)).inserted_primary_key[0]


def create_demo_accounts(conn):
    """A demo venue (Smalls Jazz Club, else the busiest unclaimed venue) and a demo customer."""
    existing = set(conn.execute(select(accounts.c.email)).scalars())

    if DEMO_VENUE["email"] not in existing:
        n_events = (select(events.c.venue_id, func.count().label("n"))
                    .group_by(events.c.venue_id).subquery())
        venue = conn.execute(
            select(venues.c.venue_id, venues.c.name)
            .outerjoin(n_events, n_events.c.venue_id == venues.c.venue_id)
            .where(venues.c.account_id.is_(None))
            .order_by(case((venues.c.name == DEMO_VENUE["venue_name"], 0), else_=1),
                      func.coalesce(n_events.c.n, 0).desc(), venues.c.venue_id)).first()
        if venue:
            account_id = _new_account(conn, DEMO_VENUE["email"], DEMO_VENUE["password"], "venue")
            conn.execute(update(venues).where(venues.c.venue_id == venue.venue_id)
                         .values(account_id=account_id))
            print(f"Demo venue login: {DEMO_VENUE['email']} / {DEMO_VENUE['password']} ({venue.name})")

    if DEMO_CUSTOMER["email"] not in existing:
        account_id = _new_account(conn, DEMO_CUSTOMER["email"], DEMO_CUSTOMER["password"], "customer")
        conn.execute(insert(customers).values(
            account_id=account_id, first_name=DEMO_CUSTOMER["first_name"],
            last_name=DEMO_CUSTOMER["last_name"]))
        print(f"Demo customer login: {DEMO_CUSTOMER['email']} / {DEMO_CUSTOMER['password']}")


def main():
    init_db()
    print("Database is ready.")
    if os.environ.get("DEMO_ACCOUNTS") == "1":
        with engine.begin() as conn:
            create_demo_accounts(conn)


if __name__ == "__main__":
    main()
