-- Group 2 - Venue & Customer Ticketing Platform
-- UP/DOWN script

USE master;
GO
DROP DATABASE IF EXISTS event_tickets;
GO
CREATE DATABASE event_tickets;
GO
USE event_tickets;
GO

-- DOWN
DROP PROCEDURE IF EXISTS p_buy_tickets;
DROP VIEW IF EXISTS v_event_sales;
DROP VIEW IF EXISTS v_tickets_left;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS price_tiers;
DROP TABLE IF EXISTS event_artists;
DROP TABLE IF EXISTS events;
DROP TABLE IF EXISTS artists;
DROP TABLE IF EXISTS genres;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS venues;
DROP TABLE IF EXISTS accounts;
GO

-- UP
CREATE TABLE accounts (
    account_id INT IDENTITY(1, 1) NOT NULL,
    email VARCHAR(254) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    account_type VARCHAR(20) NOT NULL,
    is_active BIT NOT NULL
        CONSTRAINT df_accounts_is_active DEFAULT 1,
    created_at DATETIME NOT NULL
        CONSTRAINT df_accounts_created_at DEFAULT GETDATE(),
    updated_at DATETIME NULL,
    last_login_at DATETIME NULL,
    CONSTRAINT pk_accounts PRIMARY KEY (account_id),
    CONSTRAINT u_accounts_email UNIQUE (email),
    CONSTRAINT ck_accounts_account_type CHECK (account_type IN ('customer', 'venue', 'admin'))
);
GO

CREATE TABLE customers (
    account_id INT NOT NULL,
    first_name NVARCHAR(50) NOT NULL,
    last_name NVARCHAR(50) NOT NULL,
    phone VARCHAR(20) NULL,
    street NVARCHAR(100) NULL,
    city NVARCHAR(60) NULL,
    state CHAR(2) NULL,
    postal_code VARCHAR(10) NULL,
    date_of_birth DATE NULL,
    CONSTRAINT pk_customers PRIMARY KEY (account_id),
    CONSTRAINT fk_customers_account_id FOREIGN KEY (account_id)
        REFERENCES accounts (account_id)
);
GO

CREATE TABLE venues (
    venue_id INT IDENTITY(1, 1) NOT NULL,
    account_id INT NULL,
    name NVARCHAR(200) NOT NULL,
    street NVARCHAR(200) NULL,
    city NVARCHAR(100) NULL,
    state VARCHAR(10) NULL,
    postal_code VARCHAR(12) NULL,
    country_code CHAR(2) NULL,
    timezone VARCHAR(40) NULL,
    capacity INT NULL,
    is_active BIT NOT NULL
        CONSTRAINT df_venues_is_active DEFAULT 1,
    CONSTRAINT pk_venues PRIMARY KEY (venue_id),
    CONSTRAINT ck_venues_capacity CHECK (capacity > 0),
    CONSTRAINT fk_venues_account_id FOREIGN KEY (account_id)
        REFERENCES accounts (account_id)
);
GO

-- UNIQUE allows only one NULL in SQL Server, so this uses a filtered index
CREATE UNIQUE INDEX u_venues_account_id ON venues (account_id) WHERE account_id IS NOT NULL;
GO

-- Soft delete: DELETE sets is_active = 0 instead of removing the row
CREATE TRIGGER tr_accounts_soft_delete ON accounts
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE a
    SET is_active = 0,
        updated_at = GETDATE()
    FROM accounts a
    JOIN deleted d ON a.account_id = d.account_id;
END;
GO

CREATE TRIGGER tr_venues_soft_delete ON venues
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE v
    SET is_active = 0
    FROM venues v
    JOIN deleted d ON v.venue_id = d.venue_id;
END;
GO

CREATE TRIGGER tr_customers_no_delete ON customers
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50001, 'Customers cannot be deleted. Set accounts.is_active = 0 instead.', 1;
END;
GO

CREATE TABLE genres (
    genre_id INT IDENTITY(1, 1) NOT NULL,
    name NVARCHAR(50) NOT NULL,
    CONSTRAINT pk_genres PRIMARY KEY (genre_id),
    CONSTRAINT u_genres_name UNIQUE (name)
);
GO

CREATE TABLE artists (
    artist_id INT IDENTITY(1, 1) NOT NULL,
    genre_id INT NULL,
    name NVARCHAR(100) NOT NULL,
    CONSTRAINT pk_artists PRIMARY KEY (artist_id),
    CONSTRAINT fk_artists_genre_id FOREIGN KEY (genre_id)
        REFERENCES genres (genre_id)
);
GO

CREATE TABLE events (
    event_id INT IDENTITY(1, 1) NOT NULL,
    venue_id INT NOT NULL,
    name NVARCHAR(200) NOT NULL,
    event_date DATE NOT NULL,
    event_time TIME(0) NULL,
    status VARCHAR(20) NOT NULL
        CONSTRAINT df_events_status DEFAULT 'onsale',
    CONSTRAINT pk_events PRIMARY KEY (event_id),
    CONSTRAINT fk_events_venue_id FOREIGN KEY (venue_id)
        REFERENCES venues (venue_id),
    CONSTRAINT ck_events_status
        CHECK (status IN ('onsale', 'offsale', 'cancelled', 'rescheduled', 'postponed'))
);
GO

CREATE TABLE event_artists (
    event_id INT NOT NULL,
    artist_id INT NOT NULL,
    billing_order INT NOT NULL,
    CONSTRAINT pk_event_artists PRIMARY KEY (event_id, artist_id),
    CONSTRAINT u_event_artists_event_id_billing_order UNIQUE (event_id, billing_order),
    CONSTRAINT ck_event_artists_billing_order CHECK (billing_order >= 1),
    CONSTRAINT fk_event_artists_event_id FOREIGN KEY (event_id)
        REFERENCES events (event_id),
    CONSTRAINT fk_event_artists_artist_id FOREIGN KEY (artist_id)
        REFERENCES artists (artist_id)
);
GO

CREATE TABLE price_tiers (
    price_tier_id INT IDENTITY(1, 1) NOT NULL,
    event_id INT NOT NULL,
    tier_name NVARCHAR(50) NOT NULL,
    price DECIMAL(10, 2) NOT NULL,
    quantity_total INT NOT NULL,
    CONSTRAINT pk_price_tiers PRIMARY KEY (price_tier_id),
    CONSTRAINT u_price_tiers_event_id_tier_name UNIQUE (event_id, tier_name),
    CONSTRAINT ck_price_tiers_price CHECK (price >= 0),
    CONSTRAINT ck_price_tiers_quantity_total CHECK (quantity_total > 0),
    CONSTRAINT fk_price_tiers_event_id FOREIGN KEY (event_id)
        REFERENCES events (event_id)
);
GO

CREATE TABLE orders (
    order_id INT IDENTITY(1, 1) NOT NULL,
    customer_id INT NOT NULL,
    order_date DATETIME NOT NULL
        CONSTRAINT df_orders_order_date DEFAULT GETDATE(),
    CONSTRAINT pk_orders PRIMARY KEY (order_id),
    CONSTRAINT fk_orders_customer_id FOREIGN KEY (customer_id)
        REFERENCES customers (account_id)
);
GO

CREATE TABLE order_items (
    order_id INT NOT NULL,
    price_tier_id INT NOT NULL,
    quantity INT NOT NULL,
    price_paid DECIMAL(10, 2) NOT NULL,
    CONSTRAINT pk_order_items PRIMARY KEY (order_id, price_tier_id),
    CONSTRAINT ck_order_items_quantity CHECK (quantity > 0),
    CONSTRAINT ck_order_items_price_paid CHECK (price_paid >= 0),
    CONSTRAINT fk_order_items_order_id FOREIGN KEY (order_id)
        REFERENCES orders (order_id),
    CONSTRAINT fk_order_items_price_tier_id FOREIGN KEY (price_tier_id)
        REFERENCES price_tiers (price_tier_id)
);
GO

-- Indexes on foreign keys
CREATE INDEX ix_artists_genre_id ON artists (genre_id);
CREATE INDEX ix_events_venue_id ON events (venue_id);
CREATE INDEX ix_events_event_date ON events (event_date);
CREATE INDEX ix_event_artists_artist_id ON event_artists (artist_id);
CREATE INDEX ix_orders_customer_id ON orders (customer_id);
CREATE INDEX ix_order_items_price_tier_id ON order_items (price_tier_id);
GO

-- Views
-- Tickets sold and left in each price tier
CREATE VIEW v_tickets_left AS
SELECT pt.price_tier_id, pt.event_id, pt.tier_name, pt.price, pt.quantity_total,
    COALESCE(SUM(oi.quantity), 0) AS quantity_sold,
    pt.quantity_total - COALESCE(SUM(oi.quantity), 0) AS quantity_left
FROM price_tiers pt
LEFT JOIN order_items oi ON oi.price_tier_id = pt.price_tier_id
GROUP BY pt.price_tier_id, pt.event_id, pt.tier_name, pt.price, pt.quantity_total;
GO

-- Orders, tickets sold and revenue for each event
CREATE VIEW v_event_sales AS
SELECT e.event_id, e.venue_id, v.name AS venue_name, e.name AS event_name, e.event_date,
    COUNT(DISTINCT oi.order_id) AS orders,
    COALESCE(SUM(oi.quantity), 0) AS tickets_sold,
    COALESCE(SUM(oi.quantity * oi.price_paid), 0) AS revenue
FROM events e
JOIN venues v ON v.venue_id = e.venue_id
JOIN price_tiers pt ON pt.event_id = e.event_id
LEFT JOIN order_items oi ON oi.price_tier_id = pt.price_tier_id
GROUP BY e.event_id, e.venue_id, v.name, e.name, e.event_date;
GO

-- Procedure
-- The team used Claude to research how locking works in SQL especially with
-- ticketing platforms such as this one to avoid race conditions.
-- Buys tickets in one price tier as a single order
CREATE PROCEDURE p_buy_tickets
    @customer_id INT,
    @price_tier_id INT,
    @quantity INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @quantity < 1 OR @quantity > 10
        THROW 50002, 'Quantity must be between 1 and 10.', 1;

    BEGIN TRANSACTION;

    -- Lock the tier row so two buyers can't take the same tickets
    DECLARE @price DECIMAL(10, 2), @total INT;
    SELECT @price = price, @total = quantity_total
    FROM price_tiers WITH (UPDLOCK, HOLDLOCK)
    WHERE price_tier_id = @price_tier_id;

    IF @price IS NULL
        THROW 50003, 'Price tier not found.', 1;

    DECLARE @sold INT = (SELECT COALESCE(SUM(quantity), 0) FROM order_items WHERE price_tier_id = @price_tier_id);
    IF @sold + @quantity > @total
        THROW 50004, 'Not enough tickets left in this tier.', 1;

    INSERT INTO orders (customer_id) VALUES (@customer_id);
    DECLARE @order_id INT = SCOPE_IDENTITY();

    INSERT INTO order_items (order_id, price_tier_id, quantity, price_paid)
    VALUES (@order_id, @price_tier_id, @quantity, @price);

    COMMIT;

    SELECT @order_id AS order_id, @quantity AS tickets, @quantity * @price AS total;
END;
GO

-- DATA
-- Run sql\copy_csvs_to_sqlserver.bat first: BULK INSERT reads the CSVs from the
-- SQL Server container, as UTF-16 files. Change @csv_dir if yours are elsewhere.
-- Each CSV loads into a temp table shaped like the file, then into the real table.
DECLARE @csv_dir VARCHAR(260) = '/var/opt/mssql/import/';
DECLARE @options VARCHAR(300) = ' WITH (FORMAT = ''CSV'', DATAFILETYPE = ''widechar'', FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''\r\n'', KEEPNULLS, TABLOCK);';
DECLARE @load VARCHAR(MAX);

CREATE TABLE #genres (genre_id INT, name NVARCHAR(50));
CREATE TABLE #venues (venue_id INT, name NVARCHAR(200), address NVARCHAR(200), city NVARCHAR(100), state VARCHAR(10), postal_code VARCHAR(12));
CREATE TABLE #artists (artist_id INT, name NVARCHAR(100), genre_id INT);
CREATE TABLE #events (event_id INT, name NVARCHAR(200), venue_id INT, event_date DATE, event_time TIME(0), status VARCHAR(20));
CREATE TABLE #event_artists (event_id INT, artist_id INT, billing_order INT);

SET @load = 'BULK INSERT #genres FROM ''' + @csv_dir + 'genres.csv''' + @options; EXEC (@load);
SET @load = 'BULK INSERT #venues FROM ''' + @csv_dir + 'venues.csv''' + @options; EXEC (@load);
SET @load = 'BULK INSERT #artists FROM ''' + @csv_dir + 'artists.csv''' + @options; EXEC (@load);
SET @load = 'BULK INSERT #events FROM ''' + @csv_dir + 'events.csv''' + @options; EXEC (@load);
SET @load = 'BULK INSERT #event_artists FROM ''' + @csv_dir + 'event_artists.csv''' + @options; EXEC (@load);

SET IDENTITY_INSERT genres ON;
INSERT INTO genres (genre_id, name)
SELECT genre_id, name FROM #genres;
SET IDENTITY_INSERT genres OFF;

SET IDENTITY_INSERT venues ON;
INSERT INTO venues (venue_id, name, street, city, state, postal_code, country_code)
SELECT venue_id, name, address, city, state, postal_code, 'US' FROM #venues;
SET IDENTITY_INSERT venues OFF;

SET IDENTITY_INSERT artists ON;
INSERT INTO artists (artist_id, genre_id, name)
SELECT artist_id, genre_id, name FROM #artists;
SET IDENTITY_INSERT artists OFF;

SET IDENTITY_INSERT events ON;
INSERT INTO events (event_id, venue_id, name, event_date, event_time, status)
SELECT event_id, venue_id, name, event_date, event_time, status FROM #events;
SET IDENTITY_INSERT events OFF;

INSERT INTO event_artists (event_id, artist_id, billing_order)
SELECT event_id, artist_id, billing_order FROM #event_artists;

DROP TABLE #genres, #venues, #artists, #events, #event_artists;
GO

-- Three price tiers for every event
INSERT INTO price_tiers (event_id, tier_name, price, quantity_total)
SELECT e.event_id, t.tier_name, t.price, t.quantity_total
FROM events e
CROSS JOIN (VALUES
    ('General Admission', 50.00, 200),
    ('Reserved', 100.00, 100),
    ('VIP', 150.00, 25)
) AS t (tier_name, price, quantity_total);
GO

SELECT 'genres' AS [table], COUNT(*) AS [rows] FROM genres
UNION ALL SELECT 'venues', COUNT(*) FROM venues
UNION ALL SELECT 'artists', COUNT(*) FROM artists
UNION ALL SELECT 'events', COUNT(*) FROM events
UNION ALL SELECT 'event_artists', COUNT(*) FROM event_artists
UNION ALL SELECT 'price_tiers', COUNT(*) FROM price_tiers;
GO
