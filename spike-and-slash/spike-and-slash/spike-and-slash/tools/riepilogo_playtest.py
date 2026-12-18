#!/usr/bin/env python3
"""Riepilogo del log di playtest (playtest.csv). Uso: python3 riepilogo_playtest.py percorso/playtest.csv"""
import csv, sys
from collections import Counter

rows = list(csv.DictReader(open(sys.argv[1], encoding="utf-8")))
if not rows:
    sys.exit("Log vuoto")
n = len(rows)
print(f"Gironi giocati: {n}")
print("Esiti:", dict(Counter(r["esito"] for r in rows)))
morti = [r for r in rows if r["esito"] == "morto"]
if morti:
    print("Causa di morte:", dict(Counter(r["causa_morte"] or "?" for r in morti)))
    print("Dove si muore (partita/ondata):", dict(Counter(f'{r["partita"]}/{r["ondata"]}' for r in morti)))
col, mis = sum(int(r["colpi"]) for r in rows), sum(int(r["mancati"]) for r in rows)
if col + mis:
    print(f"Colpi riusciti: {col} su {col + mis} tentativi ({100 * col / (col + mis):.0f}%)")
print("Rally massimo medio:", round(sum(int(r["rally_max"]) for r in rows) / n, 1))
print("Danni subiti per girone: runner %.0f, boss %.0f, proiettili %.0f" % tuple(
    sum(int(r[k]) for r in rows) / n for k in ("danni_runner", "danni_boss", "danni_proiettili")))
print("Tempo medio (s):", round(sum(float(r["tempo_s"]) for r in rows) / n, 1))
