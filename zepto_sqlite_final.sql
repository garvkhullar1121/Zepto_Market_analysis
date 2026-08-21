-- ============================================================
-- ZEPTO ANALYSIS | SQLite (sqliteonline.com)
--
-- Ye script CSV ke column names pe depend NAHI karta.
-- Bas STEP 1 aur STEP 3 padho, ek naam edit karo, baaki as-is chalao.
-- Har statement alag select karke Ctrl+Enter maaro.
-- ============================================================


-- ============================================================
-- STEP 1 : apna imported table ka naam pata karo
-- ============================================================
SELECT name FROM sqlite_master WHERE type = 'table';

-- Jo naam dikhe (zepto / zepto_v2 / Sheet1 / jo bhi) wo yaad rakho.
-- Neeche STEP 3 mein wahi naam daalna hai.

-- column order confirm karne ke liye (naam galat ho sakte hain, ORDER matter karta hai):
-- PRAGMA table_info(zepto_v2);
-- Order aisa hona chahiye:
--   1 category  2 name  3 mrp  4 discountPercent  5 availableQuantity
--   6 discountedSellingPrice  7 weightInGms  8 outOfStock  9 quantity


-- ============================================================
-- STEP 2 : saaf table banao proper naamon ke saath
-- ============================================================
DROP TABLE IF EXISTS zepto_clean;

CREATE TABLE zepto_clean (
    category               TEXT,
    name                   TEXT,
    mrp                    REAL,
    discountPercent        REAL,
    availableQuantity      INTEGER,
    discountedSellingPrice REAL,
    weightInGms            INTEGER,
    outOfStock             INTEGER,
    quantity               INTEGER
);


-- ============================================================
-- STEP 3 : data copy karo  <<< YAHAN APNA TABLE NAAM DAALO >>>
-- SELECT * positional hai - source ke column names kuch bhi hon, fark nahi padta.
-- ============================================================
INSERT INTO zepto_clean
SELECT * FROM zepto_v2;          -- <<< EDIT: apna imported table naam

-- Agar "table has 10 columns but 9 values" error aaye, matlab import ne
-- ek extra ID column bana diya hai. Tab upar wali line ki jagah ye chalao:
--   INSERT INTO zepto_clean
--   SELECT "col2","col3","col4","col5","col6","col7","col8","col9","col10"
--   FROM zepto_v2;
-- (PRAGMA table_info se actual naam dekh ke likhna)


-- ============================================================
-- STEP 4 : cleaning
-- ============================================================

-- agar header row bhi data ban gayi thi to hatao
DELETE FROM zepto_clean WHERE LOWER(TRIM(name)) = 'name';

-- 'True'/'False' text ko 0/1 banao
UPDATE zepto_clean
SET outOfStock = CASE WHEN LOWER(TRIM(outOfStock)) IN ('true','1') THEN 1 ELSE 0 END;

-- TEXT ko asli numbers banao (CSV import sab text laata hai)
UPDATE zepto_clean
SET mrp                    = CAST(mrp AS REAL),
    discountPercent        = CAST(discountPercent AS REAL),
    discountedSellingPrice = CAST(discountedSellingPrice AS REAL),
    weightInGms            = CAST(weightInGms AS INTEGER),
    availableQuantity      = CAST(availableQuantity AS INTEGER),
    quantity               = CAST(quantity AS INTEGER);

-- zero-price products dekho, phir hatao
SELECT * FROM zepto_clean WHERE mrp = 0 OR discountedSellingPrice = 0;

DELETE FROM zepto_clean WHERE mrp = 0;

-- paise -> rupees   >>> SIRF EK BAAR CHALAO <<<
UPDATE zepto_clean
SET mrp = mrp / 100.0,
    discountedSellingPrice = discountedSellingPrice / 100.0;

-- sanity check: mrp values 10-2000 range mein dikhne chahiye
SELECT MIN(mrp), MAX(mrp), MIN(discountedSellingPrice), MAX(discountedSellingPrice)
FROM zepto_clean;


-- ============================================================
-- STEP 5 : DATA EXPLORATION
-- ============================================================

-- count of rows
SELECT COUNT(*) AS total_rows FROM zepto_clean;

-- sample data
SELECT rowid AS sku_id, * FROM zepto_clean LIMIT 10;

-- null / blank values
SELECT * FROM zepto_clean
WHERE name IS NULL OR name = ''
   OR category IS NULL OR category = ''
   OR mrp IS NULL
   OR discountPercent IS NULL
   OR discountedSellingPrice IS NULL
   OR weightInGms IS NULL
   OR availableQuantity IS NULL
   OR outOfStock IS NULL
   OR quantity IS NULL;

-- different product categories
SELECT DISTINCT category FROM zepto_clean ORDER BY category;

-- in stock vs out of stock
SELECT outOfStock, COUNT(*) AS sku_count
FROM zepto_clean
GROUP BY outOfStock;

-- product names present multiple times
SELECT name, COUNT(*) AS "Number of SKUs"
FROM zepto_clean
GROUP BY name
HAVING COUNT(*) > 1
ORDER BY COUNT(*) DESC;


-- ============================================================
-- STEP 6 : DATA ANALYSIS
-- ============================================================

-- Q1. Top 10 best-value products by discount percentage
SELECT DISTINCT name, mrp, discountPercent
FROM zepto_clean
ORDER BY discountPercent DESC
LIMIT 10;

-- Q2. High MRP but out of stock
SELECT DISTINCT name, mrp
FROM zepto_clean
WHERE outOfStock = 1 AND mrp > 300
ORDER BY mrp DESC;

-- Q3. Estimated revenue per category
SELECT category,
       SUM(discountedSellingPrice * availableQuantity) AS total_revenue
FROM zepto_clean
GROUP BY category
ORDER BY total_revenue;

-- Q4. MRP > 500 and discount < 10%
SELECT DISTINCT name, mrp, discountPercent
FROM zepto_clean
WHERE mrp > 500 AND discountPercent < 10
ORDER BY mrp DESC, discountPercent DESC;

-- Q5. Top 5 categories by average discount
SELECT category,
       ROUND(AVG(discountPercent), 2) AS avg_discount
FROM zepto_clean
GROUP BY category
ORDER BY avg_discount DESC
LIMIT 5;

-- Q6. Price per gram for products >= 100g
-- 1.0 * zaroori: warna SQLite integer division karke 0 de dega
SELECT DISTINCT name, weightInGms, discountedSellingPrice,
       ROUND(1.0 * discountedSellingPrice / weightInGms, 2) AS price_per_gram
FROM zepto_clean
WHERE weightInGms >= 100
ORDER BY price_per_gram;

-- Q7. Low / Medium / Bulk buckets
SELECT DISTINCT name, weightInGms,
       CASE WHEN weightInGms < 1000 THEN 'Low'
            WHEN weightInGms < 5000 THEN 'Medium'
            ELSE 'Bulk'
       END AS weight_category
FROM zepto_clean;

-- Q8. Total inventory weight per category
SELECT category,
       SUM(weightInGms * availableQuantity) AS total_weight
FROM zepto_clean
GROUP BY category
ORDER BY total_weight;
