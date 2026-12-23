import random
from datetime import date, timedelta

import numpy as np
import pandas as pd
from faker import Faker
from sqlalchemy import text

from db import get_engine

SEED = 42
random.seed(SEED)
np.random.seed(SEED)
Faker.seed(SEED)
fake = Faker("en_IN")

POLICIES = {"balanced": (45, 1.5), "overstock": (240, 3.0), "understock": (20, 0.7)}

PRODUCTS = [
    ("Paracetamol 500mg Tablet", "Analgesic", 1.2),
    ("Ibuprofen 400mg Tablet", "Analgesic", 1.8),
    ("Diclofenac 50mg Tablet", "Analgesic", 2.0),
    ("Diclofenac Gel 30g", "Analgesic", 70),
    ("Amoxicillin 500mg Capsule", "Antibiotic", 6.5),
    ("Azithromycin 500mg Tablet", "Antibiotic", 18),
    ("Ciprofloxacin 500mg Tablet", "Antibiotic", 7),
    ("Cefixime 200mg Tablet", "Antibiotic", 14),
    ("Doxycycline 100mg Capsule", "Antibiotic", 5),
    ("Metformin 500mg Tablet", "Antidiabetic", 1.5),
    ("Glimepiride 2mg Tablet", "Antidiabetic", 3),
    ("Insulin Glargine Pen", "Antidiabetic", 650),
    ("Amlodipine 5mg Tablet", "Cardiac", 1.4),
    ("Atorvastatin 10mg Tablet", "Cardiac", 4.5),
    ("Losartan 50mg Tablet", "Cardiac", 3.5),
    ("Telmisartan 40mg Tablet", "Cardiac", 4),
    ("Metoprolol 50mg Tablet", "Cardiac", 3),
    ("Clopidogrel 75mg Tablet", "Cardiac", 4),
    ("Aspirin 75mg Tablet", "Cardiac", 0.9),
    ("Pantoprazole 40mg Tablet", "Gastro", 4),
    ("Omeprazole 20mg Capsule", "Gastro", 3),
    ("Domperidone 10mg Tablet", "Gastro", 2.5),
    ("Ondansetron 4mg Tablet", "Gastro", 3.5),
    ("Cetirizine 10mg Tablet", "Antiallergic", 1.2),
    ("Levocetirizine 5mg Tablet", "Antiallergic", 2.5),
    ("Montelukast 10mg Tablet", "Respiratory", 8),
    ("Salbutamol Inhaler", "Respiratory", 95),
    ("Cough Syrup 100ml", "Respiratory", 60),
    ("Vitamin D3 60000 IU Capsule", "Supplement", 12),
    ("Vitamin B Complex Tablet", "Supplement", 1.8),
    ("Calcium + D3 Tablet", "Supplement", 3.5),
    ("Iron + Folic Acid Tablet", "Supplement", 1.6),
    ("Multivitamin Tablet", "Supplement", 2.5),
    ("Zinc 50mg Tablet", "Supplement", 2),
    ("ORS Powder Sachet", "Rehydration", 12),
    ("Povidone Iodine 100ml", "Antiseptic", 55),
    ("Thyroxine 50mcg Tablet", "Hormone", 2.2),
    ("Fluconazole 150mg Tablet", "Antifungal", 9),
    ("Clotrimazole Cream 15g", "Antifungal", 38),
]


def build_suppliers():
    names = set()
    while len(names) < 6:
        names.add(fake.company())
    return pd.DataFrame(
        {
            "supplier_id": range(1, 7),
            "supplier_name": sorted(names),
            "lead_time_days": [2, 3, 4, 5, 7, 10],
        }
    )


def build_products(suppliers):
    ids = suppliers["supplier_id"].tolist()
    rows = []
    for i, (name, category, cost) in enumerate(PRODUCTS, start=1):
        price = round(cost * random.uniform(1.25, 1.6), 2)
        rows.append((i, name, category, cost, price, random.choice(ids)))
    columns = ["product_id", "product_name", "category", "unit_cost", "unit_price", "supplier_id"]
    return pd.DataFrame(rows, columns=columns)


def new_batch(batches, stock, batch_id, product_id, day, qty):
    batch_id += 1
    expiry = day + timedelta(days=random.choice([90, 120, 180, 365, 540, 730]))
    batch_no = f"B{product_id:03d}-{batch_id:05d}"
    batches.append((batch_id, product_id, batch_no, qty, day, expiry))
    stock.append([batch_id, expiry, qty])
    return batch_id


def simulate(products, suppliers, start, end):
    lead = dict(zip(suppliers["supplier_id"], suppliers["lead_time_days"]))
    batches, sales = [], []
    batch_id = 0
    for p in products.itertuples():
        rate = float(np.random.lognormal(1.6, 0.9))
        policy = random.choices(list(POLICIES), weights=[0.5, 0.25, 0.25])[0]
        cover, trigger = POLICIES[policy]
        burst_prob = random.choice([0.02, 0.08, 0.2])
        lt = lead[p.supplier_id]
        stock = []
        pending = None
        batch_id = new_batch(batches, stock, batch_id, p.product_id, start, max(10, int(rate * 60)))
        for offset in range((end - start).days + 1):
            day = start + timedelta(days=offset)
            if pending and pending[0] <= day:
                batch_id = new_batch(batches, stock, batch_id, p.product_id, pending[0], pending[1])
                pending = None
            sellable = sorted((s for s in stock if s[1] > day and s[2] > 0), key=lambda s: s[1])
            season = 1 + 0.25 * np.sin(2 * np.pi * day.timetuple().tm_yday / 365)
            weekday = 1.15 if day.weekday() < 5 else 0.8
            burst = 4.0 if random.random() < burst_prob else 0.85
            need = int(np.random.poisson(rate * season * weekday * burst))
            for s in sellable:
                if need == 0:
                    break
                take = min(need, s[2])
                s[2] -= take
                need -= take
                sales.append((p.product_id, s[0], day, take))
            on_hand = sum(s[2] for s in sellable)
            if pending is None and on_hand <= rate * lt * trigger:
                pending = (day + timedelta(days=lt), max(10, int(rate * cover)))
    batch_cols = ["batch_id", "product_id", "batch_no", "quantity_received", "received_date", "expiry_date"]
    sale_cols = ["product_id", "batch_id", "sale_date", "quantity"]
    return pd.DataFrame(batches, columns=batch_cols), pd.DataFrame(sales, columns=sale_cols)


def main():
    end = date.today()
    start = end - timedelta(days=365)
    suppliers = build_suppliers()
    products = build_products(suppliers)
    batches, sales = simulate(products, suppliers, start, end)
    engine = get_engine()
    with engine.begin() as conn:
        for table in ["sales", "batches", "products", "suppliers"]:
            conn.execute(text(f"DELETE FROM {table}"))
    tables = [("suppliers", suppliers), ("products", products), ("batches", batches), ("sales", sales)]
    for name, df in tables:
        df.to_sql(name, engine, if_exists="append", index=False, chunksize=2000)
        df.to_csv(f"data/{name}.csv", index=False)
        print(name, len(df))


if __name__ == "__main__":
    main()