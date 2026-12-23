import json
from decimal import Decimal
from pathlib import Path

import pandas as pd
from sqlalchemy import text

from db import get_engine

QUERIES = {
    "fefo": "fefo.sql",
    "expiry": "expiry_risk.sql",
    "reorder": "reorder.sql",
    "abc": "abc_xyz.sql",
}


def clean(value):
    if isinstance(value, Decimal):
        return float(value)
    if hasattr(value, "isoformat"):
        return value.isoformat()
    return value


def run(engine, filename):
    sql = Path("sql", filename).read_text(encoding="utf-8")
    lines = [ln for ln in sql.splitlines() if not ln.strip().upper().startswith("USE ")]
    df = pd.read_sql(text("\n".join(lines)), engine)
    return [{k: clean(v) for k, v in row.items()} for row in df.to_dict("records")]


def main():
    engine = get_engine()
    data = {name: run(engine, file) for name, file in QUERIES.items()}
    with engine.connect() as conn:
        data["as_of"] = conn.execute(text("SELECT MAX(sale_date) FROM sales")).scalar().isoformat()
    Path("dashboard/data.js").write_text("const DATA = " + json.dumps(data, default=str) + ";", encoding="utf-8")
    for name in QUERIES:
        print(name, len(data[name]))
    print("as_of", data["as_of"])


if __name__ == "__main__":
    main()