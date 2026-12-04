/* ============================================================================
   EnterpriseDW - B2B SaaS Revenue & Finance Data Warehouse
   Architecture:
     1. raw_staging schema : Raw operational source tables (with realistic imperfections)
     2. dw schema          : Clean Star Schema SQL Views (Dimensions & Facts) for Power BI
   Target Engine: SQL Server 2025 Enterprise Developer Edition (localhost)
   ============================================================================ */

IF DB_ID('EnterpriseDW') IS NULL
BEGIN
    CREATE DATABASE EnterpriseDW;
END
GO

USE EnterpriseDW;
GO

/* ----------------------------------------------------------------------------
   1. Create Schemas (raw_staging = Bronze/Raw, dw = Gold/Semantic Layer)
   ---------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'raw_staging')
    EXEC('CREATE SCHEMA raw_staging');
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dw')
    EXEC('CREATE SCHEMA dw');
GO

/* ----------------------------------------------------------------------------
   2. Drop Existing Views & Tables (Idempotent Re-run Support)
   ---------------------------------------------------------------------------- */
DROP VIEW IF EXISTS dw.fact_expenses;
DROP VIEW IF EXISTS dw.fact_invoices;
DROP VIEW IF EXISTS dw.fact_subscriptions;
DROP VIEW IF EXISTS dw.dim_cost_center;
DROP VIEW IF EXISTS dw.dim_plan;
DROP VIEW IF EXISTS dw.dim_account;
DROP VIEW IF EXISTS dw.dim_date;
GO

DROP TABLE IF EXISTS raw_staging.expenses;
DROP TABLE IF EXISTS raw_staging.invoices;
DROP TABLE IF EXISTS raw_staging.subscriptions;
DROP TABLE IF EXISTS raw_staging.cost_centers;
DROP TABLE IF EXISTS raw_staging.plans;
DROP TABLE IF EXISTS raw_staging.accounts;
GO

/* ----------------------------------------------------------------------------
   3. Create Raw Staging Tables
   ---------------------------------------------------------------------------- */
CREATE TABLE raw_staging.accounts (
    account_id        INT           NOT NULL PRIMARY KEY,
    account_name      NVARCHAR(120) NOT NULL,
    industry          NVARCHAR(60)  NULL,
    segment           NVARCHAR(30)  NOT NULL, -- SMB, Mid-Market, Enterprise
    region            NVARCHAR(30)  NOT NULL, -- North America, EMEA, APAC, LATAM
    country           NVARCHAR(50)  NOT NULL,
    account_manager   NVARCHAR(80)  NOT NULL,
    signup_date       DATE          NOT NULL,
    updated_at        DATETIME2(0)  NOT NULL
);

CREATE TABLE raw_staging.plans (
    plan_id           INT           NOT NULL PRIMARY KEY,
    plan_code         VARCHAR(20)   NOT NULL,
    plan_name         NVARCHAR(60)  NOT NULL,
    plan_tier         NVARCHAR(30)  NOT NULL,
    billing_cycle     VARCHAR(20)   NOT NULL, -- Monthly, Annual
    list_price_mrr    DECIMAL(12,2) NOT NULL,
    included_seats    INT           NOT NULL
);

CREATE TABLE raw_staging.cost_centers (
    cost_center_id    INT           NOT NULL PRIMARY KEY,
    department        NVARCHAR(50)  NOT NULL,
    expense_category  NVARCHAR(30)  NOT NULL, -- COGS, OpEx
    cost_center_owner NVARCHAR(80)  NOT NULL
);

CREATE TABLE raw_staging.subscriptions (
    subscription_id   INT           NOT NULL PRIMARY KEY,
    account_id        INT           NOT NULL,
    plan_id           INT           NOT NULL,
    start_date        DATE          NOT NULL,
    end_date          DATE          NULL,
    status            VARCHAR(20)   NOT NULL, -- Active, Churned, Expanded
    seat_count        INT           NOT NULL,
    discount_pct      DECIMAL(5,2)  NOT NULL,
    mrr_usd           DECIMAL(12,2) NOT NULL,
    updated_at        DATETIME2(0)  NOT NULL
);

CREATE TABLE raw_staging.invoices (
    invoice_id        INT           NOT NULL PRIMARY KEY,
    subscription_id   INT           NOT NULL,
    account_id        INT           NOT NULL,
    plan_id           INT           NOT NULL,
    invoice_date      DATE          NOT NULL,
    due_date          DATE          NOT NULL,
    paid_date         DATE          NULL,
    amount_billed_usd DECIMAL(12,2) NOT NULL,
    amount_paid_usd   DECIMAL(12,2) NOT NULL,
    invoice_status    VARCHAR(20)   NOT NULL, -- Paid, Open, Overdue
    updated_at        DATETIME2(0)  NOT NULL
);

CREATE TABLE raw_staging.expenses (
    expense_id        INT           NOT NULL PRIMARY KEY,
    cost_center_id    INT           NOT NULL,
    expense_month     DATE          NOT NULL,
    amount_usd        DECIMAL(12,2) NOT NULL,
    updated_at        DATETIME2(0)  NOT NULL
);
GO

/* ----------------------------------------------------------------------------
   4. Populate Reference & Multi-Year Synthetic Enterprise Data (2023 - 2026)
   ---------------------------------------------------------------------------- */

-- 4a. Plans
INSERT INTO raw_staging.plans (plan_id, plan_code, plan_name, plan_tier, billing_cycle, list_price_mrr, included_seats)
VALUES
(1, 'STR-M', 'Starter Monthly',     'Starter',    'Monthly',  199.00,   5),
(2, 'STR-A', 'Starter Annual',      'Starter',    'Annual',   169.00,   5),
(3, 'GRW-M', 'Growth Monthly',      'Growth',     'Monthly',  699.00,  20),
(4, 'GRW-A', 'Growth Annual',       'Growth',     'Annual',   599.00,  20),
(5, 'ENT-M', 'Enterprise Monthly',  'Enterprise', 'Monthly', 2400.00, 100),
(6, 'ENT-A', 'Enterprise Annual',   'Enterprise', 'Annual',  1999.00, 100);

-- 4b. Cost Centers
INSERT INTO raw_staging.cost_centers (cost_center_id, department, expense_category, cost_center_owner)
VALUES
(1, 'Cloud Infrastructure', 'COGS', 'Tariq Mahmood'),
(2, 'Customer Support',     'COGS', 'Elena Rostova'),
(3, 'Sales & Marketing',    'OpEx', 'Marcus Vance'),
(4, 'Research & Dev',       'OpEx', 'Priya Nair'),
(5, 'General & Admin',      'OpEx', 'Claire Bennett');

-- 4c. Generate 250 B2B Accounts (with realistic messy whitespace/casing in staging)
;WITH Nums AS (
    SELECT TOP (250) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO raw_staging.accounts (
    account_id, account_name, industry, segment, region, country, account_manager, signup_date, updated_at
)
SELECT
    n AS account_id,
    CASE WHEN n % 7 = 0 THEN '  ' ELSE '' END +
    CHOOSE((n % 10) + 1,
        'Apex', 'Nova', 'Vertex', 'Stratos', 'Meridian',
        'Pulse', 'Quantum', 'Cobalt', 'Horizon', 'Summit'
    ) + ' ' +
    CHOOSE(((n / 10) % 10) + 1,
        'Systems', 'Logistics', 'Analytics', 'Cloud', 'Health',
        'Capital', 'Retail', 'Dynamics', 'Labs', 'Group'
    ) + ' #' + CAST(n AS VARCHAR(10)) AS account_name,
    CASE
        WHEN n % 17 = 0 THEN NULL -- realistic missing industry in raw staging
        ELSE CHOOSE((n % 6) + 1, 'fintech', 'Healthcare', 'E-Commerce', 'Manufacturing', 'Logistics', 'SaaS')
    END AS industry,
    CASE
        WHEN n % 10 IN (1, 2)       THEN 'Enterprise'
        WHEN n % 10 IN (3, 4, 5)    THEN 'Mid-Market'
        ELSE 'SMB'
    END AS segment,
    CASE (n % 4)
        WHEN 0 THEN 'North America'
        WHEN 1 THEN 'EMEA'
        WHEN 2 THEN 'APAC'
        ELSE 'LATAM'
    END AS region,
    CASE (n % 4)
        WHEN 0 THEN CASE WHEN n % 8 = 0 THEN 'Canada' ELSE 'United States' END
        WHEN 1 THEN CASE WHEN n % 3 = 0 THEN 'United Kingdom' WHEN n % 3 = 1 THEN 'Germany' ELSE 'UAE' END
        WHEN 2 THEN CASE WHEN n % 2 = 0 THEN 'Singapore' ELSE 'Australia' END
        ELSE CASE WHEN n % 2 = 0 THEN 'Brazil' ELSE 'Mexico' END
    END AS country,
    CASE (n % 4)
        WHEN 0 THEN 'Sarah Jenkins'
        WHEN 1 THEN 'Omar Al-Mansoor'
        WHEN 2 THEN 'Kenji Takahashi'
        ELSE 'Lucia Fernandez'
    END AS account_manager,
    DATEADD(DAY, (n * 5) % 1200, CAST('2023-01-01' AS DATE)) AS signup_date,
    DATEADD(HOUR, n, CAST('2026-11-01 08:00:00' AS DATETIME2(0))) AS updated_at
FROM Nums;

-- 4d. Generate 450 Subscriptions (Initial + Expansions + Churn)
;WITH SubNums AS (
    SELECT TOP (450) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS s
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
),
BaseSubs AS (
    SELECT
        s AS subscription_id,
        ((s - 1) % 250) + 1 AS account_id,
        s
    FROM SubNums
)
INSERT INTO raw_staging.subscriptions (
    subscription_id, account_id, plan_id, start_date, end_date, status, seat_count, discount_pct, mrr_usd, updated_at
)
SELECT
    b.subscription_id,
    b.account_id,
    p.plan_id,
    DATEADD(DAY, CASE WHEN b.s > 250 THEN 180 + (b.s % 300) ELSE 0 END, a.signup_date) AS start_date,
    CASE
        WHEN b.s % 5 = 0 AND DATEADD(MONTH, 9 + (b.s % 14), a.signup_date) <= '2026-11-15'
            THEN DATEADD(MONTH, 9 + (b.s % 14), a.signup_date)
        ELSE NULL
    END AS end_date,
    CASE
        WHEN b.s % 5 = 0 AND DATEADD(MONTH, 9 + (b.s % 14), a.signup_date) <= '2026-11-15' THEN 'Churned'
        WHEN b.s > 250 THEN 'Expanded'
        ELSE 'Active'
    END AS status,
    p.included_seats + (b.s % 15) AS seat_count,
    CASE WHEN b.s % 4 = 0 THEN 10.00 WHEN b.s % 9 = 0 THEN 15.00 ELSE 0.00 END AS discount_pct,
    CAST(
        p.list_price_mrr * (1.0 - (CASE WHEN b.s % 4 = 0 THEN 0.10 WHEN b.s % 9 = 0 THEN 0.15 ELSE 0.00 END))
        + ((b.s % 15) * 18.00)
        AS DECIMAL(12,2)
    ) AS mrr_usd,
    CAST('2026-11-28 12:00:00' AS DATETIME2(0)) AS updated_at
FROM BaseSubs b
JOIN raw_staging.accounts a ON a.account_id = b.account_id
JOIN raw_staging.plans p ON p.plan_id = CASE
    WHEN a.segment = 'Enterprise' THEN CASE WHEN b.s % 3 = 0 THEN 5 ELSE 6 END
    WHEN a.segment = 'Mid-Market' THEN CASE WHEN b.s % 3 = 0 THEN 3 ELSE 4 END
    ELSE CASE WHEN b.s % 3 = 0 THEN 1 ELSE 2 END
END
WHERE DATEADD(DAY, CASE WHEN b.s > 250 THEN 180 + (b.s % 300) ELSE 0 END, a.signup_date) <= '2026-11-15';

-- 4e. Generate Monthly Invoices per Subscription across 2023-2026
;WITH Months AS (
    SELECT TOP (48)
        DATEADD(MONTH, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1, CAST('2023-01-01' AS DATE)) AS month_start
    FROM sys.all_objects
),
SubInvoices AS (
    SELECT
        ROW_NUMBER() OVER (ORDER BY s.subscription_id, m.month_start) AS invoice_id,
        s.subscription_id,
        s.account_id,
        s.plan_id,
        DATEFROMPARTS(YEAR(m.month_start), MONTH(m.month_start), CASE WHEN DAY(s.start_date) > 28 THEN 28 ELSE DAY(s.start_date) END) AS invoice_date,
        s.mrr_usd,
        s.status AS sub_status
    FROM raw_staging.subscriptions s
    CROSS JOIN Months m
    WHERE m.month_start >= DATEFROMPARTS(YEAR(s.start_date), MONTH(s.start_date), 1)
      AND m.month_start <= COALESCE(s.end_date, CAST('2026-11-30' AS DATE))
)
INSERT INTO raw_staging.invoices (
    invoice_id, subscription_id, account_id, plan_id, invoice_date, due_date, paid_date, amount_billed_usd, amount_paid_usd, invoice_status, updated_at
)
SELECT
    invoice_id,
    subscription_id,
    account_id,
    plan_id,
    invoice_date,
    DATEADD(DAY, 30, invoice_date) AS due_date,
    CASE
        WHEN invoice_date >= '2026-11-01' AND invoice_id % 3 = 0 THEN NULL
        WHEN invoice_date >= '2026-09-15' AND invoice_id % 11 = 0 THEN NULL
        ELSE DATEADD(DAY, 4 + (invoice_id % 29), invoice_date)
    END AS paid_date,
    mrr_usd AS amount_billed_usd,
    CASE
        WHEN invoice_date >= '2026-11-01' AND invoice_id % 3 = 0 THEN 0.00
        WHEN invoice_date >= '2026-09-15' AND invoice_id % 11 = 0 THEN 0.00
        ELSE mrr_usd
    END AS amount_paid_usd,
    CASE
        WHEN invoice_date >= '2026-11-01' AND invoice_id % 3 = 0 THEN 'Open'
        WHEN invoice_date >= '2026-09-15' AND invoice_id % 11 = 0 THEN 'Overdue'
        ELSE 'Paid'
    END AS invoice_status,
    DATEADD(DAY, 1, CAST(invoice_date AS DATETIME2(0))) AS updated_at
FROM SubInvoices
WHERE invoice_date <= '2026-11-30';

-- 4f. Generate Monthly Expenses by Cost Center (2023-01 to 2026-11)
;WITH Months AS (
    SELECT TOP (47)
        ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS m_idx,
        DATEADD(MONTH, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1, CAST('2023-01-01' AS DATE)) AS month_start
    FROM sys.all_objects
)
INSERT INTO raw_staging.expenses (expense_id, cost_center_id, expense_month, amount_usd, updated_at)
SELECT
    ROW_NUMBER() OVER (ORDER BY m.month_start, c.cost_center_id) AS expense_id,
    c.cost_center_id,
    m.month_start AS expense_month,
    CAST(
        CASE c.cost_center_id
            WHEN 1 THEN 22000 + (m.m_idx * 950)  + ((m.m_idx % 4) * 1200)
            WHEN 2 THEN 18000 + (m.m_idx * 450)  + ((m.m_idx % 3) * 800)
            WHEN 3 THEN 35000 + (m.m_idx * 1100) + ((m.m_idx % 5) * 2500)
            WHEN 4 THEN 42000 + (m.m_idx * 700)  + ((m.m_idx % 2) * 1500)
            ELSE        15000 + (m.m_idx * 250)  + ((m.m_idx % 3) * 600)
        END AS DECIMAL(12,2)
    ) AS amount_usd,
    DATEADD(DAY, 2, CAST(m.month_start AS DATETIME2(0))) AS updated_at
FROM Months m
CROSS JOIN raw_staging.cost_centers c;
GO

/* ----------------------------------------------------------------------------
   5. Performance Indexes on Raw Staging (Supports Query Folding & Fast Scans)
   ---------------------------------------------------------------------------- */
CREATE INDEX IX_invoices_date ON raw_staging.invoices (invoice_date, updated_at) INCLUDE (account_id, plan_id, amount_billed_usd, amount_paid_usd, invoice_status);
CREATE INDEX IX_subs_account  ON raw_staging.subscriptions (account_id, plan_id, start_date);
GO

/* ----------------------------------------------------------------------------
   6. Create Clean Star Schema Views (dw schema) for Power BI
   ---------------------------------------------------------------------------- */

-- 6a. dw.dim_date (2023-01-01 to 2026-12-31)
CREATE VIEW dw.dim_date AS
WITH E1(N) AS (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1),
     E2(N) AS (SELECT 1 FROM E1 a CROSS JOIN E1 b),
     E4(N) AS (SELECT 1 FROM E2 a CROSS JOIN E2 b),
     Dates AS (
         SELECT TOP (1461)
             DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1, CAST('2023-01-01' AS DATE)) AS FullDate
         FROM E4
     )
SELECT
    CONVERT(INT, CONVERT(CHAR(8), FullDate, 112)) AS DateKey,
    FullDate,
    YEAR(FullDate)                               AS CalendarYear,
    DATEPART(QUARTER, FullDate)                  AS CalendarQuarter,
    'Q' + CAST(DATEPART(QUARTER, FullDate) AS CHAR(1)) AS QuarterLabel,
    MONTH(FullDate)                              AS MonthNumber,
    DATENAME(MONTH, FullDate)                    AS MonthName,
    LEFT(DATENAME(MONTH, FullDate), 3)           AS MonthShort,
    FORMAT(FullDate, 'yyyy-MM')                  AS YearMonth,
    DATEFROMPARTS(YEAR(FullDate), MONTH(FullDate), 1) AS MonthStartDate
FROM Dates;
GO

-- 6b. dw.dim_account (Cleaned & Standardized from raw_staging.accounts)
CREATE VIEW dw.dim_account AS
SELECT
    account_id                                   AS AccountKey,
    LTRIM(RTRIM(account_name))                   AS AccountName,
    CASE
        WHEN industry IS NULL THEN 'Unspecified'
        WHEN LOWER(LTRIM(RTRIM(industry))) = 'fintech' THEN 'FinTech'
        ELSE LTRIM(RTRIM(industry))
    END                                          AS Industry,
    segment                                      AS Segment,
    region                                       AS Region,
    country                                      AS Country,
    account_manager                              AS AccountManager,
    signup_date                                  AS SignupDate,
    CONVERT(INT, CONVERT(CHAR(8), signup_date, 112)) AS SignupDateKey
FROM raw_staging.accounts;
GO

-- 6c. dw.dim_plan
CREATE VIEW dw.dim_plan AS
SELECT
    plan_id        AS PlanKey,
    plan_code      AS PlanCode,
    plan_name      AS PlanName,
    plan_tier      AS PlanTier,
    billing_cycle  AS BillingCycle,
    list_price_mrr AS ListPriceMRR,
    included_seats AS IncludedSeats
FROM raw_staging.plans;
GO

-- 6d. dw.dim_cost_center
CREATE VIEW dw.dim_cost_center AS
SELECT
    cost_center_id    AS CostCenterKey,
    department        AS Department,
    expense_category  AS ExpenseCategory,
    cost_center_owner AS CostCenterOwner
FROM raw_staging.cost_centers;
GO

-- 6e. dw.fact_subscriptions
CREATE VIEW dw.fact_subscriptions AS
SELECT
    subscription_id                               AS SubscriptionID,
    account_id                                    AS AccountKey,
    plan_id                                       AS PlanKey,
    CONVERT(INT, CONVERT(CHAR(8), start_date, 112)) AS StartDateKey,
    start_date                                    AS StartDate,
    end_date                                      AS EndDate,
    status                                        AS SubscriptionStatus,
    seat_count                                    AS SeatCount,
    discount_pct                                  AS DiscountPct,
    mrr_usd                                       AS MRR_USD,
    CAST(mrr_usd * 12 AS DECIMAL(14,2))           AS ARR_USD,
    updated_at                                    AS ModifiedDate
FROM raw_staging.subscriptions;
GO

-- 6f. dw.fact_invoices (Incremental Refresh Ready via InvoiceDate / ModifiedDate)
CREATE VIEW dw.fact_invoices AS
SELECT
    invoice_id                                      AS InvoiceID,
    subscription_id                                 AS SubscriptionID,
    account_id                                      AS AccountKey,
    plan_id                                         AS PlanKey,
    CONVERT(INT, CONVERT(CHAR(8), invoice_date, 112)) AS InvoiceDateKey,
    invoice_date                                    AS InvoiceDate,
    due_date                                        AS DueDate,
    paid_date                                       AS PaidDate,
    amount_billed_usd                               AS BilledAmountUSD,
    amount_paid_usd                                 AS PaidAmountUSD,
    amount_billed_usd - amount_paid_usd             AS OutstandingAmountUSD,
    CASE WHEN paid_date IS NOT NULL THEN DATEDIFF(DAY, invoice_date, paid_date) ELSE NULL END AS DaysToPay,
    invoice_status                                  AS InvoiceStatus,
    updated_at                                      AS ModifiedDate
FROM raw_staging.invoices;
GO

-- 6g. dw.fact_expenses
CREATE VIEW dw.fact_expenses AS
SELECT
    expense_id                                       AS ExpenseID,
    cost_center_id                                   AS CostCenterKey,
    CONVERT(INT, CONVERT(CHAR(8), expense_month, 112)) AS ExpenseDateKey,
    expense_month                                    AS ExpenseMonth,
    amount_usd                                       AS ExpenseAmountUSD,
    updated_at                                       AS ModifiedDate
FROM raw_staging.expenses;
GO
