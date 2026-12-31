# Olist E-Commerce Analytics (SQL + Ruby + Power BI)

End-to-end data analysis of the [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (2016–2018), built with **Ruby** (ETL & CSV export), **SQLite + SQL** (relational schema & analytical queries), and **Power BI** (interactive executive dashboard).

## Dashboard Overview

![Olist E-Commerce Power BI Dashboard](assets/dashboard_overview.png)

## Key Business Insights

- **Delivery delays sharply hurt customer satisfaction:** Orders delivered *on time or before* average **4.3 / 5**, while *delayed* orders drop to **2.3 / 5** (a full **2.0-star decrease**).
- **Strong growth into 2018:** Monthly revenue grew steadily throughout 2017, peaking during **November 2017 (~1.16M)** and stabilizing around **~1.0M/month** in early-to-mid 2018.
- **Top revenue categories:** **health_beauty (1.23M)**, **watches_gifts (1.17M)**, and **bed_bath_table (1.02M)** lead total product sales.
- **Payment behavior (~104K payments):** **Credit card** dominates (**73.92%**, ~77K payments), followed by **boleto** (**19.04%**, ~20K) and **voucher** (**5.56%**, ~6K).
- **Regional shipping bottlenecks:** Northern and Northeastern states experience the highest late-delivery rates, led by **AL (21%)**, **MA (17%)**, and **SE (15%)**.

## Tech Stack

- **Ruby** (`csv`, `sqlite3`) — ETL loader (UTF-8 BOM cleanup, `NULL` normalization, typo fix for `product_name_lenght`/`product_description_lenght`, transactional bulk inserts) and Power BI CSV exporter.
- **SQLite & SQL** — Normalized 9-table schema, foreign keys, indexes, CTEs, `JOIN` / `LEFT JOIN`, `CASE WHEN`, date arithmetic (`julianday`, `strftime`), and window functions.
- **Power BI Desktop** — Executive dashboard and visual storytelling.

## Project Structure

```text
olist-ecommerce-sql-ruby/
├── assets/
│   └── dashboard_overview.png
├── data/                        # Raw Kaggle CSVs (gitignored)
├── db/
│   └── olist.db                 # Generated SQLite DB (gitignored)
├── exports/                     # Clean CSVs exported for Power BI
├── scripts/
│   ├── load_data.rb             # Ruby ETL: CSVs -> SQLite
│   └── export_for_powerbi.rb    # Ruby script: SQL queries -> Power BI CSVs
├── sql/
│   ├── 01_schema.sql            # 9 tables, PKs/FKs & indexes
│   └── 02_analysis.sql          # Business analysis queries
├── .gitignore
└── README.md
```

## Database Schema

```mermaid
erDiagram
    CUSTOMERS ||--o{ ORDERS : places
    ORDERS ||--|{ ORDER_ITEMS : contains
    ORDERS ||--o{ ORDER_PAYMENTS : paid_by
    ORDERS ||--o{ ORDER_REVIEWS : reviewed_by
    PRODUCTS ||--o{ ORDER_ITEMS : ordered_in
    SELLERS ||--o{ ORDER_ITEMS : fulfills
    PRODUCT_CATEGORY_NAME_TRANSLATION ||--o{ PRODUCTS : translates
```

## How to Reproduce

1. **Download the dataset** from [Kaggle (Olist)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) and unzip the 9 CSV files into `data/`.
2. **Install dependencies:**
   ```bash
   gem install sqlite3
   ```
3. **Build the SQLite database (`db/olist.db`):**
   ```bash
   ruby scripts/load_data.rb
   ```
4. **Run the SQL analysis directly:**
   ```bash
   sqlite3 -header -column db/olist.db < sql/02_analysis.sql
   ```
5. **Export clean CSVs for Power BI (`exports/`):**
   ```bash
   ruby scripts/export_for_powerbi.rb
   ```
