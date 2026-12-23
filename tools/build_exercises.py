#!/usr/bin/env python3
"""Führt Stammdaten (exercises_meta.txt) und Texte (exercise_texts/*.json) zur App-Ressource exercises.json zusammen."""
import glob, json, os, sys
H = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(H, "..", "Packages", "TonusCore", "Sources", "TonusCore", "Resources", "exercises.json")
M = dict(cu="chestUpper", cm="chestMid", cl="chestLower", df="deltFront", ds="deltSide", dr="deltRear", tr="traps", la="lats", ub="upperBack", lb="lowerBack",
         bi="biceps", ti="triceps", fo="forearms", wr="wrists", ab="abs", ob="obliques", dc="deepCore", qu="quads", ha="hamstrings", gl="glutes", ca="calves",
         ad="adductors", av="abductors", hf="hipFlexors")
texts = {}
for f in sorted(glob.glob(os.path.join(H, "data", "exercise_texts", "*.json"))): texts.update(json.load(open(f, encoding="utf-8")))
out, errors = [], []
for line in open(os.path.join(H, "data", "exercises_meta.txt"), encoding="utf-8"):
    if line.startswith("#") or not line.strip(): continue
    i, name, pat, typ, reg, lvl, eq, prim, sec, track, uni, stress, youth, easy, hard, rng, rest = [c.strip() for c in line.split("|")]
    t = texts.get(i)
    if not t: errors.append(f"Text fehlt: {i}"); continue
    lo, hi = rng.split("-")
    e = dict(id=i, name=name, aka=t["aka"], pattern=pat, type=typ, region=reg, difficulty=int(lvl), equipment=[o.split("+") for o in eq.split("/")],
             primary=[M[m] for m in prim.split(",") if m], secondary=[M[m] for m in sec.split(",") if m], tracking=track, unilateral=uni == "1",
             stress={s[:2]: int(s[2:]) for s in stress.split(",") if s}, youth=youth, rangeLow=int(lo), rangeHigh=int(hi), rest=int(rest),
             summary=t["summary"], steps=t["steps"], cue=t["cue"], breathing=t["breathing"], mistakes=t["mistakes"], safety=t["safety"])
    if easy: e["easier"] = easy
    if hard: e["harder"] = hard
    for s in [t["summary"], t["cue"], t["breathing"], *t["steps"], *t["safety"], *[m["error"] + m["fix"] for m in t["mistakes"]]]:
        if "—" in s or " – " in s or "!" in s: errors.append(f"Zeichen: {i}: {s[:60]}")
    out.append(e)
if errors: print("\n".join(errors)); sys.exit(1)
json.dump(out, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
print(len(out), "Übungen,", os.path.getsize(OUT) // 1024, "KB")
