# MediStock: Pharmacy Expiry and Stockout Risk Analyzer

A SQL and Python project that finds medicine stock likely to expire unsold and products likely to run out before a new order arrives. It uses synthetic pharmacy data.

## Questions it answers
- Which batches are expired or will expire before they can sell?
- Which batch should be sold first (FEFO: First Expiry, First Out)?
- Which products need reordering now, given supplier lead times?
- Which products drive revenue, and which have unpredictable demand (ABC-XYZ)?

## Tech stack
Python, pandas, Faker, SQLAlchemy, pymysql, MySQL 8, HTML/CSS/JavaScript, Chart.js

## Data
Generated with Python and Faker (seed 42): 6 suppliers, 39 products, 353 batches and 13,036 sales rows over one year. Validation checks confirm that no batch sold more than it received and nothing was sold after its expiry date.

## Key findings
- Rs 2,51,435 of stock (at cost) is expired or likely to expire, and Diclofenac Gel 30g makes up about 97% of it
- 5 products are at or below their reorder point, and Salbutamol Inhaler, Zinc 50mg and Diclofenac 50mg will run out before a new order can arrive
- 7 of 39 products (class A) bring in 80% of revenue

Full details are in `reports/report.md`.

## Project structure
```text
src/        db.py, make_data.py, export.py
sql/        schema.sql, fefo.sql, expiry_risk.sql, reorder.sql, abc_xyz.sql
data/       generated CSV files
dashboard/  index.html, data.js
reports/    report.md
```

## How to run
1. Create a MySQL database named `medistock_db`
2. Create a `.env` file with `DB_USER`, `DB_PASSWORD`, `DB_HOST`, `DB_PORT` and `DB_NAME`
3. Install the libraries and build the data:

```powershell
pip install -r requirements.txt
```

4. Run `sql/schema.sql` in MySQL Workbench
5. Generate the data and the dashboard file:

```powershell
python src/make_data.py
python src/export.py
```

6. Open `dashboard/index.html` in a browser

## Limitations
- The data is synthetic, so the findings show how the method works and are not real pharmacy results
- Demand is estimated from the last 90 days with no seasonality
- Costs are unit costs only, with no holding or disposal costs