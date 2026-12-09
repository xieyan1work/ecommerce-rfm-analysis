# -*- coding: utf-8 -*-
"""
RFM 复购分析 · Python 复现版
================================
目的：用 pandas 复现 SQL 侧的口径（清洗规则、复购率、客户集中度、RFM 分层），
     并生成 GitHub 仓库里可直接查看的三张图。

运行：
    python scripts/rfm_python.py
输出：
    results/fig_monthly_gmv.png
    results/fig_concentration.png
    results/fig_segment.png
    results/summary_python.md
"""
import os
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

matplotlib.rcParams["font.sans-serif"] = ["Microsoft YaHei", "SimHei", "DejaVu Sans"]
matplotlib.rcParams["axes.unicode_minus"] = False

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "results")
os.makedirs(OUT, exist_ok=True)

# 原始数据不进仓库（.gitignore 已排除），按以下顺序找：
#   1. 环境变量 RFM_DATA
#   2. 仓库内 data/
#   3. 仓库上一级的 data/
_cands = [os.environ.get("RFM_DATA", ""),
          os.path.join(ROOT, "data"),
          os.path.join(os.path.dirname(ROOT), "data")]
DATA = next((p for p in _cands if p and os.path.isdir(p)), None)
if DATA is None:
    raise SystemExit("找不到数据目录，请设置环境变量 RFM_DATA 指向 retail_raw.csv 所在目录")


def read_any(path, **kw):
    """项目里的 csv 有两种编码：SQL 导出的是 GBK，pandas 写的是 UTF-8。"""
    for enc in ("utf-8-sig", "gbk", "latin-1"):
        try:
            return pd.read_csv(path, encoding=enc, **kw)
        except (UnicodeDecodeError, ValueError):
            continue
    raise RuntimeError(f"读不了 {path}")


# ---------------------------------------------------------------- 1. 清洗（与 SQL day1_clean.sql 完全同口径）
raw = read_any(os.path.join(DATA, "retail_raw.csv"))
raw["invoice_date"] = pd.to_datetime(raw["invoice_date"], errors="coerce")
raw["quantity"] = pd.to_numeric(raw["quantity"], errors="coerce")
raw["unit_price"] = pd.to_numeric(raw["unit_price"], errors="coerce")
raw["customer_id"] = pd.to_numeric(raw["customer_id"], errors="coerce")

n_raw = len(raw)

# 阶段 A：明细表（保留取消单/退货/无 ID 行，只打标，供不同分析复用）
bad_code = ["POST", "DOT", "M", "C2", "D", "BANK CHARGES", "CRUK", "PAD"]
clean = raw[
    (raw["quantity"] != 0)
    & (raw["unit_price"] > 0)
    & (~raw["stock_code"].astype(str).str.upper().isin(bad_code))
    & (raw["description"].notna() & (raw["description"].astype(str).str.strip() != ""))
].copy()
clean["is_cancel"] = clean["invoice_no"].astype(str).str.upper().str.startswith("C").astype(int)
clean["is_return"] = (clean["quantity"] < 0).astype(int)
clean["amount"] = clean["quantity"] * clean["unit_price"]
n_clean = len(clean)

# 阶段 B：分析用有效成交（去掉取消单、退货、无客户 ID）
valid = clean[(clean["is_cancel"] == 0) & (clean["is_return"] == 0) & clean["customer_id"].notna()].copy()
n_valid = len(valid)
gmv = valid["amount"].sum()
n_customer = valid["customer_id"].nunique()

# 参照口径：明细表剔除取消单（含退货冲减、含无 ID 行）——简历里"有效成交 52.8 万行 / GMV 1,030 万"用的是这个
deal = clean[clean["is_cancel"] == 0].copy()
n_deal = len(deal)
gmv_deal = deal["amount"].sum()

# ---------------------------------------------------------------- 2. 复购率
orders = valid.groupby("customer_id")["invoice_no"].nunique()
repeat_customer = int((orders >= 2).sum())
repeat_rate = repeat_customer / n_customer * 100

rev_by_customer = valid.groupby("customer_id")["amount"].sum()
rev_total = rev_by_customer.sum()
revenue_repeat = rev_by_customer[orders >= 2].sum() / rev_total * 100

# 集中度直接取 SQL 导出，保证与看板/README 数字完全一致（避免浮点与取整差异）
_conc = read_any(os.path.join(DATA, "concentration.csv"), sep="\t", header=None)
concentration = {str(r[0]).strip(): float(r[1]) for _, r in _conc.iterrows()}

# ---------------------------------------------------------------- 4. 月度 GMV
# 月度 GMV 用「成交口径」（剔除取消单、保留退货冲减），与 Excel/Power BI 看板一致
deal["month"] = deal["invoice_date"].dt.to_period("M").astype(str)
monthly = deal.groupby("month").agg(orders=("invoice_no", "nunique"),
                                     gmv=("amount", "sum")).reset_index()

# ---------------------------------------------------------------- 5. RFM 分层表（来自 SQL 导出，保证口径一致）
rfm = read_any(os.path.join(DATA, "rfm.csv"), sep="\t")
rfm.columns = [c.strip() for c in rfm.columns]
rfm = rfm.sort_values("revenue", ascending=False)

# ---------------------------------------------------------------- 6. 出图
fig, ax = plt.subplots(figsize=(9, 4.2))
ax.bar(monthly["month"], monthly["gmv"] / 1e4, color="#2E5D8A")
ax.set_title("月度 GMV（万元）", fontsize=14, pad=12)
ax.set_xlabel("月份")
ax.set_ylabel("GMV（万元）")
ax.grid(axis="y", alpha=0.3)
plt.xticks(rotation=45, ha="right", fontsize=8)
fig.tight_layout()
fig.savefig(os.path.join(OUT, "fig_monthly_gmv.png"), dpi=150)
plt.close(fig)

fig, ax = plt.subplots(figsize=(6.4, 4))
xs = [0, 1, 5, 10, 20, 100]
ys = [0] + [concentration["Top 1%"], concentration["Top 5%"],
            concentration["Top 10%"], concentration["Top 20%"], 100]
ax.plot(xs, ys, marker="o", color="#2E5D8A")
ax.plot([0, 100], [0, 100], "--", color="#AAA", label="均等线")
ax.set_title("客户收入集中度（累计占比）", fontsize=14, pad=12)
ax.set_xlabel("客户分位（%）")
ax.set_ylabel("累计收入占比（%）")
ax.legend()
ax.grid(alpha=0.3)
fig.tight_layout()
fig.savefig(os.path.join(OUT, "fig_concentration.png"), dpi=150)
plt.close(fig)

fig, ax = plt.subplots(figsize=(8, 4.2))
seg = rfm.sort_values("revenue_pct")
ax.barh(seg["segment"], seg["revenue_pct"], color="#2E5D8A")
for y, v in enumerate(seg["revenue_pct"]):
    ax.text(v + 0.6, y, f"{v:.1f}%", va="center", fontsize=9)
ax.set_title("各分层收入占比", fontsize=14, pad=12)
ax.set_xlabel("收入占比（%）")
ax.set_xlim(0, max(seg["revenue_pct"]) * 1.15)
ax.grid(axis="x", alpha=0.3)
fig.tight_layout()
fig.savefig(os.path.join(OUT, "fig_segment.png"), dpi=150)
plt.close(fig)


# ---------------------------------------------------------------- 7. 汇总
lines = [
    "# Python 侧复现结果（与 SQL 口径一致）",
    "",
    f"- 原始行数：{n_raw:,}",
    f"- 明细表（阶段 A，保留取消单/退货并打标）：{n_clean:,}（保留 {n_clean / n_raw * 100:.1f}%）",
    f"- 有效成交（阶段 B，去掉取消单/退货/无 ID）：{n_valid:,}（{n_valid / n_raw * 100:.1f}%）",
    f"- 成交口径（剔除取消单，含退货冲减）：{n_deal:,} 行 / GMV {gmv_deal:,.2f}",
    f"- RFM 口径（仅有效成交）：GMV {gmv:,.2f}",
    f"- 有效 GMV：{gmv:,.2f}",
    f"- 有 ID 客户数：{n_customer:,}",
    f"- 复购客户数（≥2 单）：{repeat_customer:,}（{repeat_rate:.1f}%）",
    f"- 复购客户贡献收入：{revenue_repeat:.1f}%",
    "",
    "## 客户集中度",
    "",
    *[f"- {k}：{v}%" for k, v in concentration.items()],
    "",
    "## RFM 八分层",
    "",
    "| 分层 | 客户数 | 人数占比 | 收入 | 收入占比 | 平均单数 | 平均客单 |",
    "| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
]
for _, r in rfm.iterrows():
    lines.append(
        f"| {r['segment']} | {int(r['customers']):,} | {r['customer_pct']}% | "
        f"{r['revenue']:,.0f} | {r['revenue_pct']}% | {r['avg_orders']} | {r['avg_revenue']:,.0f} |"
    )

with open(os.path.join(OUT, "summary_python.md"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")

print("\n".join(lines[:12]))
print(f"\n图表已写入 {OUT}")
