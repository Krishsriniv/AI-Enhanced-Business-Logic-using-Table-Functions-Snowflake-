-- inventory_insights.sql
-- AI-Enhanced Business Logic in Snowflake Using Table Functions for an Inventory Use Case

-- Step 1: Creating DB, Schema and Warehouse

USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE DATABASE INVENTORY_DB;
CREATE OR REPLACE SCHEMA INVENTORY_DB.INVENTORY_INSIGHTS;
USE DATABASE INVENTORY_DB;
USE SCHEMA INVENTORY_INSIGHTS;

CREATE OR REPLACE WAREHOUSE INVENTORY_WH
  WAREHOUSE_SIZE = XSMALL
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE;

-- Step 2: Base inventory table definition.

CREATE OR REPLACE TABLE INVENTORY (
    PRODUCT_ID        NUMBER,
    SKU               STRING,
    CATEGORY          STRING,
    SUBCATEGORY       STRING,
    PRODUCT_NAME      STRING,
    STOCK_QTY         NUMBER,
    LAST_REPLENISHED  DATE
);

-- After running this script, go to Snowsight:
--   1. Navigate to DATABASES > INVENTORY_DB > INVENTORY_INSIGHTS.
--   2. Click on the INVENTORY table (after it is created).
--   3. Use the **Load Data** option to upload inventory.csv from your local machine.
-- After loading via Snowsight, you can validate with:
--   SELECT * FROM INVENTORY ORDER BY SKU LIMIT 10;

-- Step 3: Table function encapsulating inventory logic. For demonstration purposes, let's assume stock quantity < 20 is considered low stock

CREATE OR REPLACE FUNCTION GET_STOCK_INFO_F(SKU VARCHAR)
RETURNS TABLE (
    SKU              VARCHAR,
    CATEGORY         VARCHAR,
    SUBCATEGORY      VARCHAR,
    PRODUCT_NAME     VARCHAR,
    STOCK_QTY        NUMBER,
    LAST_REPLENISHED DATE,
    LOW_STOCK_FLAG   STRING
)
AS
$$
    SELECT 
        I.SKU,
        I.CATEGORY,
        I.SUBCATEGORY,
        I.PRODUCT_NAME,
        I.STOCK_QTY,
        I.LAST_REPLENISHED,
        CASE WHEN I.STOCK_QTY < 20 THEN 'YES' ELSE 'NO' END AS LOW_STOCK_FLAG
    FROM INVENTORY I
    WHERE I.SKU = SKU
$$;

-- Step 4: Run a query against the function for a specific SKU

SELECT *
FROM TABLE(GET_STOCK_INFO_F('SKU-121'));

-- Step 5: AI-powered summary over the function output
-- We compute days_since_replenished in SQL so the model reads a relative measure
-- and doesn't have to infer "future" vs "past" dates.

SELECT AI_COMPLETE(
  'mistral-large',
  CONCAT(
  'You are an inventory planning assistant for a retail e-commerce business. ',
                    'Return the response ONLY in markdown bullet points. ',
                    'Do NOT include literal \\n escape characters. ',
                    'Use bullets like "- Stock level is healthy" not paragraphs. ',
                    'The final bullet MUST start with "Recommended action:". ',
                    '\n\n',
                    'Here is the inventory record as JSON: ',
    OBJECT_CONSTRUCT(
      'sku', SKU,
      'category', CATEGORY,
      'subcategory', SUBCATEGORY,
      'product_name', PRODUCT_NAME,
      'stock_qty', STOCK_QTY,
      'days_since_replenished', DATEDIFF('day', LAST_REPLENISHED, CURRENT_DATE()),
      'low_stock_flag', LOW_STOCK_FLAG
    )::string
  )
) AS INVENTORY_SUMMARY
FROM TABLE(GET_STOCK_INFO_F('SKU-121'));
