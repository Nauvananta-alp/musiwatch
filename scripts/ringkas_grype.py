#!/usr/bin/env python3
"""Ringkas keluaran JSON Grype: python3 scripts/ringkas_grype.py grype.json <nama image>"""
import collections
import json
import sys

g = json.load(open(sys.argv[1]))
m = g["matches"]
print("image:", sys.argv[2])
print("grype:", g["descriptor"]["version"])
c = collections.Counter(x["vulnerability"]["severity"] for x in m)
print(f"temuan yang sudah punya perbaikan: {len(m)}  {dict(c)}")
print(f"critical: {c.get('Critical', 0)} -> {'GAGAL' if c.get('Critical') else 'LULUS'}")
print(f"\n{'PAKET':28}{'TERPASANG':20}{'DIPERBAIKI DI':24}{'JENIS':8}{'TINGKAT':12}KERENTANAN")
urutan = ["Critical", "High", "Medium", "Low", "Negligible", "Unknown"]
for x in sorted(m, key=lambda x: (urutan.index(x["vulnerability"]["severity"]), x["artifact"]["name"])):
    a, v = x["artifact"], x["vulnerability"]
    print(f"{a['name']:28}{a['version']:20}{','.join(v['fix']['versions']):24}{a['type']:8}{v['severity']:12}{v['id']}")
