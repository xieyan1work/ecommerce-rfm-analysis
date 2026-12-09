# -*- coding: utf-8 -*-
"""把三条 SQL 结果做成 Excel 看板（三个图表 + 结论页）"""
import csv, os
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.chart import BarChart, Reference
from openpyxl.chart.label import DataLabelList
from openpyxl.utils import get_column_letter

BASE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(BASE, "data")

INK = "1F3B5C"
ACCENT = "C0504D"
LIGHT = "DCE6F1"
GREY = "595959"

thin = Side(style="thin", color="BFBFBF")
BORDER = Border(left=thin, right=thin, top=thin, bottom=thin)


def read_csv(name):
    path = os.path.join(D, name)
    with open(path, encoding="utf-8") as f:
        text = f.read()
    delim = "\t" if "\t" in text.splitlines()[0] else ","
    rows = [line.split(delim) for line in text.splitlines()]
    return [r for r in rows if any(x.strip() for x in r)]


def header(ws, row, cols, widths):
    for i, (c, w) in enumerate(zip(cols, widths), start=1):
        cell = ws.cell(row=row, column=i, value=c)
        cell.font = Font(name="Microsoft YaHei", size=10, bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor=INK)
        cell.alignment = Alignment(horizontal="center", vertical="center")
        cell.border = BORDER
        ws.column_dimensions[get_column_letter(i)].width = w
    ws.row_dimensions[row].height = 22


def title(ws, text, sub=""):
    ws["A1"] = text
    ws["A1"].font = Font(name="Microsoft YaHei", size=14, bold=True, color=INK)
    if sub:
        ws["A2"] = sub
        ws["A2"].font = Font(name="Microsoft YaHei", size=9, color=GREY)


wb = Workbook()

# ---------- Sheet 1: 月度趋势 ----------
ws = wb.active
ws.title = "月度趋势"
title(ws, "月度 GMV 与订单量", "Online Retail 2010-12 ~ 2011-12｜已剔除取消单与退货｜单位：英镑")
header(ws, 4, ["月份", "订单数", "GMV"], [12, 12, 14])

monthly = read_csv("monthly.csv")
for r, row in enumerate(monthly, start=5):
    ws.cell(row=r, column=1, value=row[0])
    ws.cell(row=r, column=2, value=int(row[1]))
    ws.cell(row=r, column=3, value=int(row[2]))
    for c in range(1, 4):
        cell = ws.cell(row=r, column=c)
        cell.border = BORDER
        cell.font = Font(name="Microsoft YaHei", size=10)
        if c == 3:
            cell.number_format = "#,##0"

last = 4 + len(monthly)
bar = BarChart()
bar.type = "col"
bar.title = "月度 GMV（2011-11 为全年峰值）"
bar.y_axis.title = "GMV"
bar.x_axis.title = "月份"
data = Reference(ws, min_col=3, min_row=4, max_row=last)
cats = Reference(ws, min_col=1, min_row=5, max_row=last)
bar.add_data(data, titles_from_data=True)
bar.set_categories(cats)
bar.width, bar.height = 22, 10
bar.legend = None
ws.add_chart(bar, "E4")

# ---------- Sheet 2: RFM ----------
ws2 = wb.create_sheet("客户分层")
title(ws2, "RFM 客户分层：22.5% 的客户贡献 65.2% 收入", "观测日 2011-12-10｜4,334 个有 ID 客户｜NTILE(5) 五分位打分")
header(ws2, 4, ["分层", "客户数", "人数占比%", "收入", "收入占比%", "平均单数", "平均客单"], [14, 10, 11, 14, 11, 10, 10])

rfm = read_csv("rfm.csv")[1:]
for r, row in enumerate(rfm, start=5):
    ws2.cell(row=r, column=1, value=row[0])
    ws2.cell(row=r, column=2, value=int(row[1]))
    ws2.cell(row=r, column=3, value=float(row[2]))
    ws2.cell(row=r, column=4, value=int(row[3]))
    ws2.cell(row=r, column=5, value=float(row[4]))
    ws2.cell(row=r, column=6, value=float(row[6]))
    ws2.cell(row=r, column=7, value=int(row[7]))
    for c in range(1, 8):
        cell = ws2.cell(row=r, column=c)
        cell.border = BORDER
        cell.font = Font(name="Microsoft YaHei", size=10)
        if c in (4, 7):
            cell.number_format = "#,##0"
        if c in (3, 5, 6):
            cell.number_format = "0.0"
    if row[0] == "重要价值":
        for c in range(1, 8):
            ws2.cell(row=r, column=c).fill = PatternFill("solid", fgColor=LIGHT)

last2 = 4 + len(rfm)
# 图表数据放独立隐藏工作表（升序，让最大条形显示在最上方）
wsh = wb.create_sheet("图数据")
wsh["A1"] = "分层"
wsh["B1"] = "收入占比%"
for i, row in enumerate(sorted(rfm, key=lambda x: float(x[4])), start=2):
    wsh.cell(row=i, column=1, value=row[0])
    c = wsh.cell(row=i, column=2, value=float(row[4]))
    c.number_format = "0.0"
wsh.sheet_state = "hidden"

ch = BarChart()
ch.type = "bar"
ch.title = "各分层收入占比（%）"
ch.add_data(Reference(wsh, min_col=2, min_row=1, max_row=1 + len(rfm)), titles_from_data=True)
ch.set_categories(Reference(wsh, min_col=1, min_row=2, max_row=1 + len(rfm)))
ch.width, ch.height = 20, 10
ch.legend = None
ch.gapWidth = 60
ws2.add_chart(ch, "I4")

# ---------- Sheet 3: 集中度 ----------
ws3 = wb.create_sheet("客户集中度")
title(ws3, "客户集中度：Top 5% 客户贡献 50.4% GMV", "按客户累计消费降序排列后计算收入占比")
header(ws3, 4, ["客户分位", "收入占比%"], [14, 14])
for r, row in enumerate(read_csv("concentration.csv"), start=5):
    ws3.cell(row=r, column=1, value=row[0])
    ws3.cell(row=r, column=2, value=float(row[1]))
    for c in (1, 2):
        cell = ws3.cell(row=r, column=c)
        cell.border = BORDER
        cell.font = Font(name="Microsoft YaHei", size=10)
    ws3.cell(row=r, column=2).number_format = "0.0"

ch3 = BarChart()
ch3.type = "col"
ch3.title = "头部客户收入占比"
ch3.add_data(Reference(ws3, min_col=2, min_row=4, max_row=8), titles_from_data=True)
ch3.set_categories(Reference(ws3, min_col=1, min_row=5, max_row=8))
ch3.width, ch3.height = 18, 9
ch3.legend = None
ch3.dataLabels = DataLabelList()
ch3.dataLabels.showVal = True
ch3.dataLabels.showSerName = False
ch3.dataLabels.showCatName = False
ch3.dataLabels.showLegendKey = False
ch3.dataLabels.showPercent = False
ch3.gapWidth = 80
ws3.add_chart(ch3, "E4")

# ---------- Sheet 4: 结论 ----------
ws4 = wb.create_sheet("结论与建议", 0)
ws4.column_dimensions["A"].width = 4
ws4.column_dimensions["B"].width = 110
ws4["B2"] = "电商客户复购分析｜三条结论"
ws4["B2"].font = Font(name="Microsoft YaHei", size=16, bold=True, color=INK)

items = [
    ("1. 复购是这门生意的命脉", "4,334 个有 ID 客户中 65.3% 下过 2 单以上，贡献 92.8% 收入；Top 5% 客户贡献 50.4% GMV。"),
    ("2. 增量只在 73 个人身上", "重要发展层 73 人（1.7%），平均客单 £3,908、平均仅 2.1 单——刚买过、买得贵、买得不勤，是投入产出比最高的唤醒对象。"),
    ("3. 流失客户不值得花钱捞", "流失客户 1,773 人（40.9%）只贡献 7.1% 收入，平均客单 £352，唤醒成本高于客户价值。"),
]
row = 4
for h, body in items:
    ws4.cell(row=row, column=2, value=h).font = Font(name="Microsoft YaHei", size=11, bold=True, color=ACCENT)
    ws4.cell(row=row + 1, column=2, value=body).font = Font(name="Microsoft YaHei", size=10, color="000000")
    ws4.cell(row=row + 1, column=2).alignment = Alignment(wrap_text=True, vertical="top")
    ws4.row_dimensions[row + 1].height = 34
    row += 3

ws4.cell(row=row + 1, column=2, value="数据源：UCI Online Retail（541,909 行）｜工具：MySQL 8.0 + SQL 窗口函数 + Excel 图表").font = Font(
    name="Microsoft YaHei", size=9, color=GREY)

out = os.path.join(BASE, "电商复购分析看板.xlsx")
wb.save(out)
print("saved", out)
