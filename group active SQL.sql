-- Section 1:
--DDL.
DROP TABLE IF EXISTS new_customer;
CREATE TEMP TABLE new_customer (
    store_id SMALLINT NOT NULL DEFAULT 1,
    first_name VARCHAR(45) NOT NULL,
    last_name VARCHAR(45) NOT NULL,
    email VARCHAR(50),
    address_id SMALLINT NOT NULL,
    activebool BOOLEAN NOT NULL DEFAULT TRUE,
    create_date DATE NOT NULL DEFAULT CURRENT_DATE,
    active INT DEFAULT 1
);

INSERT INTO new_customer (
    store_id,
    first_name,
    last_name,
    email,
    address_id,
    activebool,
    create_date,
    active
)
VALUES (
    1,
    'Maya',
    'Lin',
    'maya.lin@example.com',
    1,
    TRUE,
    CURRENT_DATE,
    1
);

WITH inserted_customer AS (
    INSERT INTO customer (
        store_id,
        first_name,
        last_name,
        email,
        address_id,
        activebool,
        create_date,
        active
    )
    SELECT
        store_id,
        first_name,
        last_name,
        email,
        address_id,
        activebool,
        create_date,
        active
    FROM new_customer
    RETURNING customer_id
),
inserted_rental AS (
    INSERT INTO rental (
        rental_date,
        inventory_id,
        customer_id,
        staff_id
    )
    SELECT
        CURRENT_TIMESTAMP,
        1,
        customer_id,
        1
    FROM inserted_customer
    RETURNING rental_id, customer_id
)
INSERT INTO payment (
    customer_id,
    staff_id,
    rental_id,
    amount,
    payment_date
)
SELECT
    customer_id,
    1,
    rental_id,
    4.99,
    CURRENT_TIMESTAMP
FROM inserted_rental;

COMMIT;
-- Section 2:

CREATE TEMP TABLE new_film (
    title VARCHAR(255) NOT NULL,
    description TEXT,
    release_year INT,
    language_id SMALLINT NOT NULL,
    rental_duration SMALLINT NOT NULL DEFAULT 3,
    rental_rate NUMERIC(4,2) NOT NULL DEFAULT 4.99,
    length SMALLINT,
    replacement_cost NUMERIC(5,2) NOT NULL DEFAULT 19.99,
    rating mpaa_rating DEFAULT 'PG'
);

INSERT INTO new_film (
    title,
    description,
    release_year,
    language_id,
    rental_duration,
    rental_rate,
    length,
    replacement_cost,
    rating
)
VALUES (
    'THE MIDNIGHT ARCHIVE',
    'A quiet archivist uncovers a reel of footage that predicts tomorrow''s headlines.',
    2026,
    1,
    5,
    4.99,
    118,
    21.99,
    'PG-13'
);

WITH inserted_film AS (
    INSERT INTO film (
        title,
        description,
        release_year,
        language_id,
        rental_duration,
        rental_rate,
        length,
        replacement_cost,
        rating
    )
    SELECT
        title,
        description,
        release_year,
        language_id,
        rental_duration,
        rental_rate,
        length,
        replacement_cost,
        rating
    FROM new_film
    RETURNING film_id
),
inventory_slots AS (
    SELECT
        f.film_id,
        v.store_id
    FROM inserted_film f
    CROSS JOIN (VALUES (1), (1), (2)) AS v(store_id)
)
INSERT INTO inventory (
    film_id,
    store_id,
    last_update
)
SELECT
    film_id,
    store_id,
    CURRENT_TIMESTAMP
FROM inventory_slots;

COMMIT;

-- Section 3: DQL 

-- Top 10 longest movies along with their length and title
SELECT
    title AS movie_title,
    length AS duration_minutes
FROM film
ORDER BY length DESC, title ASC
LIMIT 10;

-- Customers who have rented more than 10 movies
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name,
    COUNT(r.rental_id) AS total_rentals
FROM customer c
INNER JOIN rental r ON c.customer_id = r.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(r.rental_id) > 10
ORDER BY total_rentals DESC, customer_name ASC;

-- Average rental rate for each movie rating
SELECT
    rating AS movie_rating,
    ROUND(AVG(rental_rate), 2) AS avg_rental_rate
FROM film
GROUP BY rating
ORDER BY avg_rental_rate DESC, movie_rating ASC;

-- Top 5 cities with the most customers
SELECT
    ci.city AS city_name,
    COUNT(cu.customer_id) AS customer_count
FROM city ci
INNER JOIN address a ON ci.city_id = a.city_id
INNER JOIN customer cu ON a.address_id = cu.address_id
GROUP BY ci.city_id, ci.city
ORDER BY customer_count DESC, city_name ASC
LIMIT 5;

-- Total revenue collected by each staff member
SELECT
    s.staff_id,
    s.first_name || ' ' || s.last_name AS staff_name,
    SUM(p.amount) AS total_revenue
FROM staff s
INNER JOIN payment p ON s.staff_id = p.staff_id
GROUP BY s.staff_id, s.first_name, s.last_name
ORDER BY total_revenue DESC, staff_name ASC;

-- 10 most rented films along with rental count
SELECT
    f.film_id,
    f.title AS film_title,
    COUNT(r.rental_id) AS rental_count
FROM film f
INNER JOIN inventory i ON f.film_id = i.film_id
INNER JOIN rental r ON i.inventory_id = r.inventory_id
GROUP BY f.film_id, f.title
ORDER BY rental_count DESC, film_title ASC
LIMIT 10;

-- Customer who has spent the most in total payments
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name,
    SUM(p.amount) AS total_spent
FROM customer c
INNER JOIN payment p ON c.customer_id = p.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_spent DESC
LIMIT 1;

-- Movies that have never been rented (NULL-safe with NOT EXISTS)
SELECT
    f.film_id,
    f.title AS movie_title
FROM film f
WHERE NOT EXISTS (
    SELECT 1
    FROM inventory i
    INNER JOIN rental r ON i.inventory_id = r.inventory_id
    WHERE i.film_id = f.film_id
)
ORDER BY f.title ASC;

-- Section 4:

-- Each rental with customer full name, film title, and rental date
SELECT
    r.rental_id,
    c.first_name || ' ' || c.last_name AS customer_full_name,
    f.title AS film_title,
    r.rental_date
FROM rental r
INNER JOIN customer c ON r.customer_id = c.customer_id
INNER JOIN inventory i ON r.inventory_id = i.inventory_id
INNER JOIN film f ON i.film_id = f.film_id
ORDER BY r.rental_date DESC, r.rental_id ASC;

-- Customers who have rented a film categorized as "Comedy"
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name
FROM customer c
WHERE EXISTS (
    SELECT 1
    FROM rental r
    INNER JOIN inventory i ON r.inventory_id = i.inventory_id
    INNER JOIN film_category fc ON i.film_id = fc.film_id
    INNER JOIN category cat ON fc.category_id = cat.category_id
    WHERE r.customer_id = c.customer_id
      AND LOWER(cat.name) = 'comedy'
)
ORDER BY customer_name ASC;

-- Names of staff members who processed rentals in 2006
SELECT
    s.staff_id,
    s.first_name || ' ' || s.last_name AS staff_name
FROM staff s
WHERE EXISTS (
    SELECT 1
    FROM rental r
    WHERE r.staff_id = s.staff_id
      AND EXTRACT(YEAR FROM r.rental_date) = 2006
)
ORDER BY staff_name ASC;

-- Customers who rented a film with a rental rate greater than the average rental rate
WITH avg_rate AS (
    SELECT AVG(rental_rate) AS mean_rental_rate
    FROM film
)
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name
FROM customer c
WHERE EXISTS (
    SELECT 1
    FROM rental r
    INNER JOIN inventory i ON r.inventory_id = i.inventory_id
    INNER JOIN film f ON i.film_id = f.film_id
    CROSS JOIN avg_rate ar
    WHERE r.customer_id = c.customer_id
      AND f.rental_rate > ar.mean_rental_rate
)
ORDER BY customer_name ASC;

-- Actors who have appeared in more than 20 films
SELECT
    a.actor_id,
    a.first_name || ' ' || a.last_name AS actor_name,
    COUNT(fa.film_id) AS film_count
FROM actor a
INNER JOIN film_actor fa ON a.actor_id = fa.actor_id
GROUP BY a.actor_id, a.first_name, a.last_name
HAVING COUNT(fa.film_id) > 20
ORDER BY film_count DESC, actor_name ASC;