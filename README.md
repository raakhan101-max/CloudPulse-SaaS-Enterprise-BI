### Live Interactive Power BI & SQL Portfolio
- **Live Dashboards (No Login Required):** [bi.mdcathub.com](https://bi.mdcathub.com/) — *CloudPulse SaaS (SQL Server 2025 DW, Star Schema, 21 DAX Measures, RLS, Incremental Refresh, On-Premises Gateway) & TradeNova Analytics*
- **Source SQL & Documentation:** [CloudPulse-SaaS-Enterprise-BI](https://github.com/raakhan101-max/CloudPulse-SaaS-Enterprise-BI)
# CloudPulse SaaS — Enterprise Revenue, Churn & Finance Analytics

An end-to-end **Enterprise Business Intelligence** solution built on **SQL Server 2025 Enterprise Developer Edition**, **Power BI Desktop**, **DAX**, **Row-Level Security (RLS)**, **Incremental Refresh**, and an **On-Premises Data Gateway (Standard Mode)** with scheduled cloud refresh in the Power BI Service.

---

## Architecture Overview

```mermaid
flowchart LR
    A["SQL Server 2025<br/>raw_staging.* (Bronze)"] --> B["SQL Server Views<br/>dw.dim_* & dw.fact_* (Gold)"]
    B -->|"100% Query Folding<br/>RangeStart / RangeEnd"| C["Power BI Semantic Model<br/>Star Schema + 21 DAX Measures"]
    C --> D["3-Page Executive Report<br/>+ 4 Regional RLS Roles"]
    B -->|"On-Premises Data Gateway<br/>(pbi_reader / db_datareader)"| E["Power BI Service<br/>Incremental & Scheduled Refresh"]
    D --> E
```

### Key Enterprise Engineering Highlights
- **Two-Layer SQL Data Warehouse (`EnterpriseDW`):** Separated uncleaned `raw_staging.*` source tables (with realistic whitespace, casing, and `NULL` imperfections) from clean, business-ready `dw.*` Star Schema SQL Views ([EnterpriseDW_SaaS_Setup.sql](sql/EnterpriseDW_SaaS_Setup.sql)).
- **100% Query Folding & Incremental Refresh:** Configured `RangeStart` / `RangeEnd` (`Date/Time`) parameters on `Fact Invoices[InvoiceDate]` (`>=` and `<`), verified native SQL folding, and enabled a **5-Year Archive / 2-Month Incremental Refresh** policy with **`Detect data changes`** on `ModifiedDate`.
- **Data Profiling & SQL Reconciliation:** Conducted full-dataset profiling across Power Query and SSMS (`14` raw `NULL` industries, `35` leading-space names, `39` lowercase `fintech` records, `0` duplicate IDs, `0` orphan invoices) and reconciled every headline KPI penny-for-penny against SQL Server.
- **Star Schema & 21 DAX Measures:** Modeled 4 Conformed Dimensions (`Dim Account`, `Dim Date`, `Dim Plan`, `Dim Cost Center`) and 3 Fact tables (`Fact Invoices`, `Fact Subscriptions`, `Fact Expenses`) with 8 single-direction `1:*` relationships, `Dim Date[FullDate]` marked as Date Table, and 21 measures organized into 3 Display Folders.
- **Least-Privilege Security & Governance:** Implemented 4 Regional **Row-Level Security (RLS)** roles (`EMEA_Manager`, `APAC_Manager`, `NA_Manager`, `LATAM_Manager`) and connected Power BI Service to SQL Server via a dedicated read-only **`pbi_reader`** (`db_datareader`) service account over **On-Premises Data Gateway (Standard Mode)**.

---

## Executive Dashboard Showcase

### Page 1 — Revenue & Accounts Receivable (AR)
Tracks **\$8.61M** billed, **\$8.46M** collected (**98.2%** collection rate), **\$153K** open receivables, **18-day** DSO, monthly billed-vs-collected trend with Q4 2026 receivables gap, segment/region mix, and a prioritized Overdue Accounts Action List.

![Page 1 - Revenue & AR](assets/01_revenue_ar.jpg)

### Page 2 — SaaS Growth & Churn
Monitors **\$3.91M Active ARR**, **\$325.97K Active MRR**, **373 Active Subscriptions**, Plan Tier & Billing Cycle mix, Logo vs. Revenue Churn by Segment (**Mid-Market 27.4% churn vs. Enterprise 0.0% churn**), an **Industry × Region ARR Heat Map**, and an interactive **AI Decomposition Tree**.

![Page 2 - SaaS Growth & Churn](assets/02_growth_churn.png)

### Page 3 — Finance & Profitability (Break-Even Inflection)
Analyzes **\$10.52M Total Expenses**, **\$5.03M Gross Profit (58.4% Gross Margin)**, **(\$1.90M) cumulative Operating Profit** with conditional red/green rules, **+69.4% YoY Revenue Growth**, COGS vs. OpEx structure, and department-level cost-center accountability—highlighting CloudPulse crossing operational break-even in mid-2025.

![Page 3 - Monthly Revenue vs. Expenses & Gross Margin](assets/03_finance_combo.png)

---

## Data Modeling, Security & Cloud Automation Proof

### Star Schema Semantic Model (8 `1:*` Relationships)
![Star Schema Model View](assets/04_star_schema.png)

### Live Row-Level Security (`EMEA_Manager` vs. `NA_Manager`)
| `EMEA_Manager` (\$2.31M — Omar Al-Mansoor Only) | `NA_Manager` (\$1.98M — Sarah Jenkins Only) |
| :---: | :---: |
| ![RLS EMEA](assets/05_rls_emea.png) | ![RLS North America](assets/06_rls_na.png) |

### Incremental Refresh Policy (`Fact Invoices`)
![Incremental Refresh Policy](assets/07_incremental_refresh.png)

### Penny-for-Penny SQL Server Reconciliation (SSMS)
| Metric | SQL Server (`EnterpriseDW`) | Power BI Dashboard | Status |
| :--- | ---: | ---: | :---: |
| **Total Billed** | \$8,614,728.05 | \$8.61M | ✅ Verified |
| **Total Collected** | \$8,461,697.40 | \$8.46M | ✅ Verified |
| **Total Outstanding** | \$153,030.65 | \$153K | ✅ Verified |
| **Avg Days to Pay (DSO)** | 17.996 | 18 | ✅ Verified |
| **Active MRR** | \$325,965.15 | \$325.97K | ✅ Verified |
| **Active ARR** | \$3,911,581.80 | \$3.91M | ✅ Verified |
| **Active Subscriptions** | 373 | 373 | ✅ Verified |
| **Total Expenses** | \$10,517,700.00 | \$10.52M | ✅ Verified |

![SSMS SQL Reconciliation](assets/08_sql_reconciliation.jpg)

### Cloud Refresh via On-Premises Data Gateway (Standard Mode)
![Power BI Service Refresh Completed](assets/09_gateway_refresh.png)

---

## Tech Stack
`SQL Server 2025 Enterprise Developer` • `T-SQL` • `SSMS 20` • `Power BI Desktop` • `Power Query (M)` • `DAX` • `Row-Level Security (RLS)` • `Incremental Refresh` • `On-Premises Data Gateway` • `Power BI Service`
