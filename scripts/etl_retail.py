# -*- coding: utf-8 -*-
"""Online Retail.xlsx -> retail_raw.csv（供 MySQL LOAD DATA 使用）"""
import os, time
import pandas as pd

BASE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(BASE, "data", "online_retail.xlsx")
DST = os.path.join(BASE, "data", "retail_raw.csv")

t0 = time.time()
print("reading xlsx ...", flush=True)
sheets = pd.ExcelFile(SRC).sheet_names
print("sheets:", sheets, flush=True)

frames = []
for sh in sheets:
    df = pd.read_excel(SRC, sheet_name=sh, engine="openpyxl")
    print(f"  {sh}: {len(df):,} rows, cols={list(df.columns)}", flush=True)
    frames.append(df)

df = pd.concat(frames, ignore_index=True)

df.columns = [
    "invoice_no", "stock_code", "description", "quantity",
    "invoice_date", "unit_price", "customer_id", "country",
][: len(df.columns)]

df["invoice_date"] = pd.to_datetime(df["invoice_date"], errors="coerce")
df["description"] = df["description"].astype("string").str.replace(r"\s+", " ", regex=True).str.strip()
df["country"] = df["country"].astype("string").str.strip()
df["customer_id"] = pd.to_numeric(df["customer_id"], errors="coerce").astype("Int64")

df["invoice_date"] = df["invoice_date"].dt.strftime("%Y-%m-%d %H:%M:%S")
df.to_csv(DST, index=False, encoding="utf-8", quoting=1)

print(f"wrote {DST}: {len(df):,} rows in {time.time()-t0:.0f}s", flush=True)
print(df.head(3).to_string(), flush=True)
