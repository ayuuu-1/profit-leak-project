USE olist_project;
SET GLOBAL local_infile = 1;

SELECT COUNT(*) FROM orders;

SHOW VARIABLES LIKE 'secure_file_priv';

USE olist_project;
TRUNCATE TABLE orders;
LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/olist_orders_dataset.csv'
INTO TABLE orders
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

CREATE TABLE products (
  product_id VARCHAR(50), product_category_name VARCHAR(100),
  product_name_lenght VARCHAR(10), product_description_lenght VARCHAR(10),
  product_photos_qty VARCHAR(10), product_weight_g VARCHAR(10),
  product_length_cm VARCHAR(10), product_height_cm VARCHAR(10),
  product_width_cm VARCHAR(10)
);

LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/olist_products_dataset.csv'
INTO TABLE products
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

CREATE TABLE order_items (
  order_id VARCHAR(50), order_item_id INT, product_id VARCHAR(50),
  seller_id VARCHAR(50), shipping_limit_date VARCHAR(30),
  price DECIMAL(10,2), freight_value DECIMAL(10,2)
);

LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/olist_order_items_dataset.csv'
INTO TABLE order_items
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

CREATE TABLE order_payments (
  order_id VARCHAR(50), payment_sequential INT, payment_type VARCHAR(30),
  payment_installments INT, payment_value DECIMAL(10,2)
);

LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/olist_order_payments_dataset.csv'
INTO TABLE order_payments
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

CREATE TABLE reviews (
  review_id VARCHAR(50), order_id VARCHAR(50), review_score INT,
  review_comment_title TEXT, review_comment_message TEXT,
  review_creation_date VARCHAR(30), review_answer_timestamp VARCHAR(30)
);

LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/olist_order_reviews_dataset.csv'
INTO TABLE reviews
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

SELECT COUNT(*) FROM reviews;
SELECT * FROM reviews WHERE review_creation_date NOT LIKE '20%' LIMIT 10;

DELETE FROM reviews WHERE review_creation_date NOT LIKE '20%';

CREATE TABLE customers (
  customer_id VARCHAR(50), customer_unique_id VARCHAR(50),
  customer_zip_code_prefix VARCHAR(10), customer_city VARCHAR(100),
  customer_state VARCHAR(5)
);

LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/olist_customers_dataset.csv'
INTO TABLE customers
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;


CREATE TABLE sellers (
  seller_id VARCHAR(50), seller_zip_code_prefix VARCHAR(10),
  seller_city VARCHAR(100), seller_state VARCHAR(5)
);

LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/olist_sellers_dataset.csv'
INTO TABLE sellers
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

CREATE TABLE category_translation (
	product_category_name VARCHAR(50), product_category_name_english VARCHAR(50)
);

LOAD DATA LOCAL INFILE 'A:/Data science/New folder/profit-leak-project/raw_data/product_category_name_translation.csv'
INTO TABLE category_translation
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;




USE olist_project;

SELECT 'customers' AS tbl, COUNT(*) AS n FROM customers
UNION ALL SELECT 'payments', COUNT(*) FROM order_payments
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'reviews', COUNT(*) FROM reviews
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation;

-- Check 1: duplicate items (expect 0 rows)
SELECT order_id, order_item_id, COUNT(*) AS n
FROM order_items
GROUP BY order_id, order_item_id
HAVING COUNT(*) > 1;

-- Check 2: items with no matching order, product or seller (expect 0, 0, 0)
SELECT
  SUM(o.order_id IS NULL)   AS items_without_order,
  SUM(p.product_id IS NULL) AS items_without_product,
  SUM(s.seller_id IS NULL)  AS items_without_seller
FROM order_items oi
LEFT JOIN orders o   ON o.order_id = oi.order_id
LEFT JOIN products p ON p.product_id = oi.product_id
LEFT JOIN sellers s  ON s.seller_id = oi.seller_id;

-- Check 3: order status mix
SELECT order_status, COUNT(*) AS orders
FROM orders
GROUP BY order_status
UNION ALL
SELECT 'TOTAL', COUNT(*) FROM orders;

-- Check 4: products with no category (expect about 610)
SELECT COUNT(*) AS products_without_category
FROM products
WHERE product_category_name IS NULL OR product_category_name = '';

-- Check 5: bad prices (expect 0)
SELECT COUNT(*) AS bad_prices
FROM order_items
WHERE CAST(price AS DECIMAL(10,2)) <= 0;

-- Check 6: orders with more than one payment row
SELECT COUNT(*) AS orders_with_multiple_payments
FROM (
  SELECT order_id FROM order_payments GROUP BY order_id HAVING COUNT(*) > 1
) t;

DROP TABLE IF EXISTS reviews_clean;

CREATE TABLE reviews_clean AS
SELECT
  order_id,
  MIN(CAST(review_score AS UNSIGNED)) AS review_score
FROM reviews
GROUP BY order_id;

SELECT COUNT(*) AS rows_in_reviews_clean,
       (SELECT COUNT(DISTINCT order_id) FROM reviews) AS unique_orders_in_reviews
FROM reviews_clean;


use olist_project;

DROP TABLE IF EXISTS base_items;

CREATE TABLE base_items AS
SELECT
  oi.order_id,
  oi.order_item_id,
  oi.product_id,
  oi.seller_id,
  CAST(oi.price AS DECIMAL(10,2))          AS price,
  CAST(oi.freight_value AS DECIMAL(10,2))  AS freight_value,
  o.order_status,
  CAST(o.order_purchase_timestamp AS DATETIME) AS purchase_date,
  COALESCE(ct.product_category_name_english,
           NULLIF(p.product_category_name, ''),
           'unknown')                      AS category,
  s.seller_city,
  s.seller_state,
  rc.review_score
FROM order_items oi
JOIN orders o                      ON o.order_id = oi.order_id
LEFT JOIN products p               ON p.product_id = oi.product_id
LEFT JOIN category_translation ct  ON ct.product_category_name = p.product_category_name
LEFT JOIN sellers s                ON s.seller_id = oi.seller_id
LEFT JOIN reviews_clean rc         ON rc.order_id = oi.order_id;

SELECT COUNT(*) AS rows_count,
       ROUND(SUM(price), 0) AS total_price,
       ROUND(SUM(freight_value), 0) AS total_freight
FROM base_items;

-- how many items ended up as "unknown" category (expect about 1,603 or a bit fewer)
SELECT COUNT(*) AS unknown_category_items
FROM base_items WHERE category = 'unknown';

-- how many items have no review
SELECT COUNT(*) AS items_without_review
FROM base_items WHERE review_score IS NULL;

DROP TABLE IF EXISTS assumptions;

CREATE TABLE assumptions (
  param VARCHAR(40) PRIMARY KEY,
  value DECIMAL(6,3),
  note  VARCHAR(200)
);

INSERT INTO assumptions VALUES
('marketplace_fee_pct',   0.120, 'Marketplace commission as % of item price'),
('ad_spend_pct',          0.060, 'Advertising cost as % of item price'),
('freight_subsidy_pct',   0.400, 'Share of freight the seller absorbs'),
('return_prob_low_review',0.300, 'Chance an item with review score 1-2 is refunded/returned');

DROP TABLE IF EXISTS category_assumptions;

CREATE TABLE category_assumptions (
  category VARCHAR(80) PRIMARY KEY,
  cogs_pct DECIMAL(4,2)
);

-- every category in our data starts at 55%
INSERT INTO category_assumptions (category, cogs_pct)
SELECT DISTINCT category, 0.55 FROM base_items;

-- low-margin categories (electronics, devices): the seller pays more per item
UPDATE category_assumptions SET cogs_pct = 0.70
WHERE category IN ('computers_accessories','computers','electronics','telephony',
                   'consoles_games','small_appliances','home_appliances','audio',
                   'tablets_printing_image','fixed_telephony');

-- high-margin categories (beauty, fashion, gifts)
UPDATE category_assumptions SET cogs_pct = 0.40
WHERE category IN ('perfumery','health_beauty','fashion_bags_accessories',
                   'fashion_shoes','watches_gifts','cool_stuff','toys');

-- 1) how many categories at each COGS level
SELECT cogs_pct, COUNT(*) AS categories
FROM category_assumptions
GROUP BY cogs_pct
ORDER BY cogs_pct;

SELECT * FROM assumptions;

SELECT category, LENGTH(category) AS len, HEX(RIGHT(category,1)) AS last_char
FROM category_assumptions
WHERE category LIKE 'health%' OR category LIKE 'toys%';

SET SQL_SAFE_UPDATES = 0;

UPDATE category_translation
SET product_category_name_english = REPLACE(product_category_name_english, '\r', '');

UPDATE sellers
SET seller_state = REPLACE(seller_state, '\r', '');

SET SQL_SAFE_UPDATES = 1;

DROP TABLE IF EXISTS base_items;

CREATE TABLE base_items AS
SELECT
  oi.order_id, oi.order_item_id, oi.product_id, oi.seller_id,
  CAST(oi.price AS DECIMAL(10,2))          AS price,
  CAST(oi.freight_value AS DECIMAL(10,2))  AS freight_value,
  o.order_status,
  CAST(o.order_purchase_timestamp AS DATETIME) AS purchase_date,
  COALESCE(ct.product_category_name_english,
           NULLIF(p.product_category_name, ''),
           'unknown')                      AS category,
  s.seller_city, s.seller_state, rc.review_score
FROM order_items oi
JOIN orders o                      ON o.order_id = oi.order_id
LEFT JOIN products p               ON p.product_id = oi.product_id
LEFT JOIN category_translation ct  ON ct.product_category_name = p.product_category_name
LEFT JOIN sellers s                ON s.seller_id = oi.seller_id
LEFT JOIN reviews_clean rc         ON rc.order_id = oi.order_id;


DROP TABLE IF EXISTS category_assumptions;

CREATE TABLE category_assumptions (
  category VARCHAR(80) PRIMARY KEY,
  cogs_pct DECIMAL(4,2)
);

INSERT INTO category_assumptions (category, cogs_pct)
SELECT DISTINCT category, 0.55 FROM base_items;

SET SQL_SAFE_UPDATES = 0;

UPDATE category_assumptions SET cogs_pct = 0.70
WHERE category IN ('computers_accessories','computers','electronics','telephony',
                   'consoles_games','small_appliances','home_appliances','audio',
                   'tablets_printing_image','fixed_telephony');

UPDATE category_assumptions SET cogs_pct = 0.40
WHERE category IN ('perfumery','health_beauty','fashion_bags_accessories',
                   'fashion_shoes','watches_gifts','cool_stuff','toys');

SET SQL_SAFE_UPDATES = 1;

SELECT COUNT(*) AS rows_count, ROUND(SUM(price),0) AS total_price
FROM base_items;
-- must still be 112,650 and about 13,591,644

SELECT cogs_pct, COUNT(*) AS categories
FROM category_assumptions
GROUP BY cogs_pct
ORDER BY cogs_pct;
-- should now be 3 rows: 0.40, 0.55, 0.70

DROP VIEW IF EXISTS profit_items;

CREATE VIEW profit_items AS
SELECT
  b.order_id, b.order_item_id, b.product_id, b.seller_id,
  b.category, b.seller_state, b.purchase_date, b.review_score,
  b.price, b.freight_value,

  CASE WHEN b.review_score <= 2 THEN 1 ELSE 0 END AS is_low_review,

  ROUND(CASE WHEN b.review_score <= 2 THEN b.price * a.return_prob ELSE 0 END, 2) AS refund_proxy,

  ROUND(b.price * ca.cogs_pct, 2)           AS cogs,
  ROUND(b.price * a.fee_pct, 2)             AS marketplace_fee,
  ROUND(b.price * a.ad_pct, 2)              AS ad_spend,
  ROUND(b.freight_value * a.freight_sub, 2) AS freight_absorbed,
  ROUND(CASE WHEN b.review_score <= 2 THEN b.freight_value * a.return_prob ELSE 0 END, 2) AS return_handling
FROM base_items b
JOIN category_assumptions ca ON ca.category = b.category
CROSS JOIN (
  SELECT
    MAX(CASE WHEN param = 'marketplace_fee_pct'    THEN value END) AS fee_pct,
    MAX(CASE WHEN param = 'ad_spend_pct'           THEN value END) AS ad_pct,
    MAX(CASE WHEN param = 'freight_subsidy_pct'    THEN value END) AS freight_sub,
    MAX(CASE WHEN param = 'return_prob_low_review' THEN value END) AS return_prob
  FROM assumptions
) a
WHERE b.order_status = 'delivered';

SELECT
  COUNT(*)                            AS rows_count,
  ROUND(SUM(price), 0)                AS gross_revenue,
  ROUND(SUM(refund_proxy), 0)         AS refunds,
  ROUND(SUM(price - refund_proxy), 0) AS net_revenue,
  ROUND(SUM(cogs + marketplace_fee + ad_spend + freight_absorbed + return_handling), 0) AS total_cost,
  ROUND(SUM(price - refund_proxy - cogs - marketplace_fee - ad_spend
            - freight_absorbed - return_handling), 0) AS true_profit
FROM profit_items;


SELECT
  category,
  COUNT(*)             AS items,
  ROUND(SUM(price), 0) AS revenue,
  ROUND(SUM(price - refund_proxy - cogs - marketplace_fee - ad_spend
            - freight_absorbed - return_handling), 0) AS true_profit,
  ROUND(100 * SUM(price - refund_proxy - cogs - marketplace_fee - ad_spend
            - freight_absorbed - return_handling) / SUM(price - refund_proxy), 1) AS true_margin_pct
FROM profit_items
GROUP BY category
ORDER BY revenue DESC
LIMIT 15;

SELECT order_id, category, price, freight_value, review_score,
       refund_proxy, cogs, marketplace_fee, ad_spend, freight_absorbed, return_handling
FROM profit_items
WHERE category = 'computers_accessories'
LIMIT 3;


SELECT
  ROUND(SUM(price), 0)            AS gross_revenue,
  ROUND(SUM(refund_proxy), 0)     AS refunds,
  ROUND(SUM(cogs), 0)             AS cogs,
  ROUND(SUM(marketplace_fee), 0)  AS fees,
  ROUND(SUM(ad_spend), 0)         AS ads,
  ROUND(SUM(freight_absorbed), 0) AS freight,
  ROUND(SUM(return_handling), 0)  AS return_handling
FROM profit_items;


DROP VIEW IF EXISTS profit_final;

CREATE VIEW profit_final AS
SELECT *,
  (price - refund_proxy)                                   AS net_revenue,
  (cogs + marketplace_fee + ad_spend + freight_absorbed + return_handling) AS total_cost,
  (price - refund_proxy - cogs - marketplace_fee - ad_spend
         - freight_absorbed - return_handling)             AS true_profit
FROM profit_items;



SELECT
  seller_id,
  seller_state,
  COUNT(*)                                AS items,
  ROUND(SUM(price), 0)                    AS revenue,
  ROUND(SUM(true_profit), 0)              AS true_profit,
  ROUND(100 * SUM(true_profit) / SUM(net_revenue), 1) AS true_margin_pct,
  ROUND(100 * AVG(is_low_review), 1)      AS low_review_pct
FROM profit_final
GROUP BY seller_id, seller_state
HAVING COUNT(*) >= 50
ORDER BY true_profit ASC
LIMIT 15;



WITH seller_stats AS (
  SELECT seller_id,
         COUNT(*)              AS items,
         SUM(price)            AS revenue,
         SUM(freight_value)    AS freight,
         SUM(true_profit)      AS true_profit,
         AVG(is_low_review)    AS low_review
  FROM profit_final
  GROUP BY seller_id
  HAVING COUNT(*) >= 50
)
SELECT
  CASE WHEN true_profit < 0 THEN 'loss-making' ELSE 'profitable' END AS grp,
  COUNT(*)                                     AS sellers,
  ROUND(SUM(revenue) / SUM(items), 1)          AS avg_price_per_item,
  ROUND(100 * SUM(freight) / SUM(revenue), 1)  AS freight_pct_of_price,
  ROUND(100 * AVG(low_review), 1)              AS low_review_pct
FROM seller_stats
GROUP BY grp;


CREATE TABLE profit_export AS
SELECT pf.*, ca.cogs_pct
FROM profit_final pf
JOIN category_assumptions ca ON ca.category = pf.category;

SELECT COUNT(*) FROM profit_export;

SELECT COUNT(*) FROM profit_final;

SELECT 'order_id','order_item_id','product_id','seller_id','category','seller_state',
       'purchase_date','review_score','price','freight_value','refund_proxy','cogs',
       'marketplace_fee','ad_spend','freight_absorbed','return_handling',
       'net_revenue','total_cost','true_profit','is_low_review','cogs_pct'
UNION ALL
SELECT order_id, order_item_id, product_id, seller_id, category, seller_state,
       purchase_date, review_score, price, freight_value, refund_proxy, cogs,
       marketplace_fee, ad_spend, freight_absorbed, return_handling,
       net_revenue, total_cost, true_profit, is_low_review, cogs_pct
FROM profit_export
INTO OUTFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/profit_export.csv'
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n';

SELECT * FROM profit_export WHERE purchase_date < '2018-01-01';

SHOW VARIABLES LIKE 'secure_file_priv';


SELECT category, ROUND(SUM(price),0) AS revenue, ROUND(SUM(true_profit),0) AS true_profit,
       ROUND(100*SUM(true_profit)/SUM(net_revenue),1) AS margin_pct
FROM profit_final WHERE category = 'electronics' GROUP BY category;








