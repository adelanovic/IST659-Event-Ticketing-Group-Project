-- Group 2 - Event Tickets
-- Queries the website runs, one at a time. Read-only: nothing is changed.
-- Run the UP/DOWN script first. Change the values below to try other shows, searches or accounts.

USE event_tickets;
GO

DECLARE @today DATE = CAST(GETDATE() AS DATE);
DECLARE @search NVARCHAR(100) = 'jazz';
DECLARE @state VARCHAR(10) = 'NY';
DECLARE @event_id INT = (SELECT TOP 1 event_id FROM events
                         WHERE status = 'onsale' AND event_date >= @today
                         ORDER BY event_date, event_time);
DECLARE @artist_id INT = (SELECT TOP 1 artist_id FROM event_artists
                          WHERE event_id = @event_id ORDER BY billing_order);
DECLARE @customer_email VARCHAR(254) = 'demo.customer@example.com';
DECLARE @venue_email VARCHAR(254) = 'demo.venue@example.com';

-- 1. Home page: totals
SELECT
    (SELECT COUNT(*) FROM events WHERE event_date >= @today) AS upcoming_shows,
    (SELECT COUNT(*) FROM venues) AS venues,
    (SELECT COUNT(*) FROM artists) AS artists;

-- 2. Home page: on sale this week
SELECT TOP 6 e.event_id, e.event_date, e.event_time, e.name AS event, v.name AS venue, v.city, v.state
FROM events e
JOIN venues v ON v.venue_id = e.venue_id
WHERE e.status = 'onsale'
  AND e.event_date BETWEEN @today AND DATEADD(DAY, 6, @today)
ORDER BY e.event_date, e.event_time;

-- 3. Home page: genres with the most upcoming shows
SELECT TOP 9 g.name AS genre, COUNT(DISTINCT e.event_id) AS shows
FROM genres g
JOIN artists a ON a.genre_id = g.genre_id
JOIN event_artists ea ON ea.artist_id = a.artist_id
JOIN events e ON e.event_id = ea.event_id
WHERE e.event_date >= @today
GROUP BY g.name
ORDER BY shows DESC, g.name;

-- 4. Home page: busiest venues
SELECT TOP 5 v.venue_id, v.name AS venue, v.city, v.state, COUNT(*) AS upcoming_shows
FROM venues v
JOIN events e ON e.venue_id = v.venue_id
WHERE e.event_date >= @today
GROUP BY v.venue_id, v.name, v.city, v.state
ORDER BY upcoming_shows DESC, v.name;

-- 5. Shows page: search by show, artist, venue or city
SELECT TOP 20 e.event_id, e.event_date, e.event_time, e.name AS event, v.name AS venue, v.city, v.state
FROM events e
JOIN venues v ON v.venue_id = e.venue_id
WHERE e.event_date >= @today
  AND (e.name LIKE '%' + @search + '%'
       OR v.name LIKE '%' + @search + '%'
       OR v.city LIKE '%' + @search + '%'
       OR e.event_id IN (SELECT ea.event_id FROM event_artists ea
                         JOIN artists a ON a.artist_id = ea.artist_id
                         WHERE a.name LIKE '%' + @search + '%'))
ORDER BY e.event_date, e.event_time;

-- 6. Show page: one show and its venue
SELECT e.event_id, e.name AS event, e.event_date, e.event_time, e.status,
       v.name AS venue, v.street, v.city, v.state, v.postal_code
FROM events e
JOIN venues v ON v.venue_id = e.venue_id
WHERE e.event_id = @event_id;

-- 7. Show page: lineup, headliner first
SELECT ea.billing_order, a.artist_id, a.name AS artist, g.name AS genre
FROM event_artists ea
JOIN artists a ON a.artist_id = ea.artist_id
LEFT JOIN genres g ON g.genre_id = a.genre_id
WHERE ea.event_id = @event_id
ORDER BY ea.billing_order;

-- 8. Show page: price tiers and tickets left
SELECT pt.price_tier_id, pt.tier_name, pt.price, pt.quantity_total,
       ISNULL(SUM(oi.quantity), 0) AS sold,
       pt.quantity_total - ISNULL(SUM(oi.quantity), 0) AS tickets_left
FROM price_tiers pt
LEFT JOIN order_items oi ON oi.price_tier_id = pt.price_tier_id
WHERE pt.event_id = @event_id
GROUP BY pt.price_tier_id, pt.tier_name, pt.price, pt.quantity_total
ORDER BY pt.price;

-- 9. Venues page: venues in a state, with upcoming shows and the next date
SELECT v.venue_id, v.name AS venue, v.street, v.city, v.state,
       COUNT(e.event_id) AS upcoming_shows, MIN(e.event_date) AS next_show
FROM venues v
LEFT JOIN events e ON e.venue_id = v.venue_id AND e.event_date >= @today
WHERE v.state = @state
GROUP BY v.venue_id, v.name, v.street, v.city, v.state
ORDER BY upcoming_shows DESC, v.name;

-- 10. Artist page: an artist's upcoming shows
SELECT a.name AS artist, e.event_id, e.event_date, e.name AS event, v.name AS venue, v.city, v.state
FROM artists a
JOIN event_artists ea ON ea.artist_id = a.artist_id
JOIN events e ON e.event_id = ea.event_id
JOIN venues v ON v.venue_id = e.venue_id
WHERE a.artist_id = @artist_id
  AND e.event_date >= @today
ORDER BY e.event_date;

-- 11. Log in: look up an account by email (the website then checks the password hash)
SELECT a.account_id, a.email, a.account_type, a.is_active, a.last_login_at,
       c.first_name, c.last_name, v.name AS manages_venue
FROM accounts a
LEFT JOIN customers c ON c.account_id = a.account_id
LEFT JOIN venues v ON v.account_id = a.account_id
WHERE a.email IN (@customer_email, @venue_email);

-- 12. My shows: a customer's tickets
SELECT o.order_id, o.order_date, e.event_date, e.name AS event, v.name AS venue,
       pt.tier_name, oi.quantity, oi.price_paid, oi.quantity * oi.price_paid AS total_paid
FROM accounts a
JOIN orders o ON o.customer_id = a.account_id
JOIN order_items oi ON oi.order_id = o.order_id
JOIN price_tiers pt ON pt.price_tier_id = oi.price_tier_id
JOIN events e ON e.event_id = pt.event_id
JOIN venues v ON v.venue_id = e.venue_id
WHERE a.email = @customer_email
ORDER BY e.event_date, o.order_id;

-- 13. Venue page: sales for the venue this account manages
SELECT e.event_id, e.event_date, e.name AS event,
       SUM(oi.quantity) AS tickets_sold,
       SUM(oi.quantity * oi.price_paid) AS revenue,
       COUNT(DISTINCT oi.order_id) AS orders
FROM accounts a
JOIN venues v ON v.account_id = a.account_id
JOIN events e ON e.venue_id = v.venue_id
JOIN price_tiers pt ON pt.event_id = e.event_id
JOIN order_items oi ON oi.price_tier_id = pt.price_tier_id
WHERE a.email = @venue_email
GROUP BY e.event_id, e.event_date, e.name
ORDER BY tickets_sold DESC;
GO

-- 14. Demo accounts
SELECT a.account_id, a.email, a.account_type, a.is_active, a.created_at, a.last_login_at,
       c.first_name, c.last_name, v.venue_id, v.name AS manages_venue, a.password_hash
FROM accounts a
LEFT JOIN customers c ON c.account_id = a.account_id
LEFT JOIN venues v ON v.account_id = a.account_id
WHERE a.email LIKE 'demo.%@example.com'
ORDER BY a.account_type;
GO

-- 15. All accounts, newest first
SELECT a.account_id, a.email, a.account_type, a.is_active, a.created_at, a.last_login_at,
       c.first_name, c.last_name, v.venue_id, v.name AS manages_venue
FROM accounts a
LEFT JOIN customers c ON c.account_id = a.account_id
LEFT JOIN venues v ON v.account_id = a.account_id
ORDER BY a.created_at DESC;
GO
