# MediStock: Pharmacy Expiry and Stockout Risk Report

## Data
- Synthetic data generated with Python and Faker (seed 42), as of 22 Dec 2026
- 6 suppliers, 39 products, 353 batches, 13,036 sales rows over one year
- Validation: no batch sold more than it received, and nothing was sold after its expiry date

## Method
- FEFO: stock per batch is ranked by expiry date, earliest first
- Expiry risk: units that cannot sell before expiry at the last 90 days' average daily sales
- Reorder point: demand during supplier lead time plus safety stock (z = 1.65, about 95% service level)
- ABC by revenue share (A up to 80%, B up to 95%, C the rest) and XYZ by coefficient of variation of weekly sales (X up to 0.5, Y up to 1, Z above 1)

## Findings

### Expiry risk
- Rs 2,51,435 of stock (at cost) is expired or likely to expire: 8 expired batches and 3 at risk
- Diclofenac Gel 30g accounts for about 97% of that value (Rs 2,43,810)

### Stockout risk
5 products are at or below their reorder point:

| Product | On hand | Days of cover | Supplier lead time (days) |
|---|---|---|---|
| Salbutamol Inhaler | 2 | 2.3 | 10 |
| Zinc 50mg Tablet | 39 | 3.8 | 10 |
| Vitamin B Complex Tablet | 26 | 4.4 | 5 |
| Diclofenac 50mg Tablet | 80 | 8.6 | 10 |
| Cetirizine 10mg Tablet | 19 | 9.0 | 7 |

Salbutamol, Zinc and Diclofenac 50mg will run out before a new order can arrive, because cover is shorter than the lead time.

### ABC-XYZ
- 7 of 39 products (class A) make up 80% of revenue, and the top 3 (Clotrimazole Cream, Insulin Glargine Pen, Diclofenac Gel) make up 70%
- Salbutamol Inhaler is the only class A product with variable demand (AY), and it is also the most urgent reorder
- No product falls in Z, because weekly totals smooth out daily swings

## Limitations
- Data is synthetic, so the findings show how the method works and are not real pharmacy results
- The last 90 days of sales are used as the demand rate, and seasonality is not modelled
- Expiry risk is judged per product with a constant sales rate
- Costs are unit costs only, with no holding or disposal costs
- Safety stock assumes demand follows a normal distribution