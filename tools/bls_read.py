import sys, zipfile, re, csv, json
from xml.etree.ElementTree import iterparse
src, out = sys.argv[1], sys.argv[2]
import openpyxl
wb = openpyxl.load_workbook(src, read_only=True, data_only=True)
print(wb.sheetnames)
ws = wb[wb.sheetnames[0]]
rows = ws.iter_rows(values_only=True)
head = next(rows)
print(len(head)); print([str(h)[:60] for h in head[:12]])
keep = [0,1,2] + [i for i in range(3,len(head)) if (i-3)%3==0]
with open(out,"w",newline="",encoding="utf-8") as f:
    w = csv.writer(f); w.writerow([head[i] for i in keep]); n=0
    for r in rows:
        if r[0] is None: continue
        w.writerow([r[i] for i in keep]); n+=1
print(n)
print("\n".join(f"{i}: {head[i]}" for i in keep))
