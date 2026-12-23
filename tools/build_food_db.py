#!/usr/bin/env python3
"""Erzeugt die beiden mitgelieferten Lebensmitteldatenbanken.

foods.sqlite     Bundeslebensmittelschlüssel 4.0 (Max Rubner-Institut, CC BY 4.0) mit Alltagsnamen und Portionen
products.sqlite  Barcode-Produkte aus Deutschland (Open Food Facts, ODbL 1.0)

Aufruf: build_food_db.py <bls_full.csv> <off_clean.pkl> <Zielordner>
Die Eingaben entstehen mit bls_read.py bzw. off_filter.awk und off_clean.py (siehe docs/DATENQUELLEN.md).
"""
import array, csv, json, math, os, pickle, re, sqlite3, sys, unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
FOODS = os.path.join(HERE, "data", "foods")

# Schlüssel in der App, Spalte im BLS, Umrechnungsfaktor
NUTRIENTS = [
    ("kcal", "ENERCC", 1), ("water", "WATER", 1), ("protein", "PROT625", 1), ("fat", "FAT", 1), ("carbs", "CHO", 1),
    ("fiber", "FIBT", 1), ("sugar", "SUGAR", 1), ("starch", "STARCH", 1), ("alcohol", "ALC", 1), ("salt", "NACL", 1),
    ("satFat", "FASAT", 1), ("monoFat", "FAMS", 1), ("polyFat", "FAPU", 1), ("omega3", "FAPUN3", 1), ("omega6", "FAPUN6", 1),
    ("epa", "F20:5CN3", 1), ("dha", "F22:6CN3", 1), ("cholesterol", "CHORL", 1),
    ("vitA", "VITAA", 1), ("vitD", "VITD", 1), ("vitE", "VITE", 1), ("vitK", "VITK", 1), ("vitB1", "THIA", 1), ("vitB2", "RIBF", 1),
    ("niacin", "NIAEQ", 1), ("pantothenicAcid", "PANTAC", 1), ("vitB6", "VITB6", 0.001), ("biotin", "BIOT", 1), ("folate", "FOL", 1),
    ("vitB12", "VITB12", 1), ("vitC", "VITC", 1),
    ("sodium", "NA", 1), ("chloride", "CLD", 1), ("potassium", "K", 1), ("calcium", "CA", 1), ("magnesium", "MG", 1), ("phosphorus", "P", 1),
    ("iron", "FE", 1), ("zinc", "ZN", 1), ("iodine", "ID", 1), ("copper", "CU", 0.001), ("manganese", "MN", 0.001),
    ("fluoride", "FD", 1), ("chromium", "CR", 1), ("molybdenum", "MO", 1), ("sulfur", "S", 1),
    ("glucose", "GLUS", 1), ("fructose", "FRUS", 1), ("sucrose", "SUCS", 1), ("lactose", "LACS", 1), ("polyols", "POLYL", 1),
    ("essentialAminoAcids", "AAE9", 1), ("leucine", "LEU", 1),
]
TRACES = {"TR", "<LOD", "<LOQ", "<LOD or <LOQ"}  # nachgewiesen vernachlässigbar: 0. „-“ bleibt „keine Angabe“.
CATS = ["obst", "gemuese", "kartoffeln", "brot", "getreide", "milch", "kaese", "ei", "fleisch", "wurst", "fisch", "huelsenfruechte",
        "nuesse", "fette", "suess", "snacks", "gerichte", "suppen", "sossen", "getraenke", "fruehstueck", "pflanzlich", "gewuerze", "sonstiges"]


def fold(s):
    s = unicodedata.normalize("NFD", s.lower().replace("ß", "ss"))
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"[^0-9a-z\w]+", " ", s).replace("_", " ").strip()


def category(code, name):
    n = name.lower()
    g = code[0]
    if g == "E": return "ei" if re.search(r"hühnerei|eigelb|eiklar|vollei|wachtelei|entenei|gänseei", n) else "getreide"
    if g == "H": return "nuesse" if re.search(r"nuss|nüsse|mandel|kern|samen|pistazie|marone|mus|sesam|mohn|kokos", n) else ("gemuese" if "olive" in n else "huelsenfruechte")
    if g == "K": return "gemuese" if re.search(r"pilz|champignon|pfifferling|trüffel|morchel|reizker|rotkappe", n) else "kartoffeln"
    if g == "M": return "milch" if re.search(r"milch|joghurt|kefir|sahne|quark|skyr|dickmilch|molke|schmand|crème|pudding", n) and "käse" not in n else "kaese"
    if g == "R": return "sossen" if re.search(r"soße|sauce|brühe|bouillon|suppe|senf|ketchup", n) else "gewuerze"
    if g == "X": return "suppen" if re.search(r"suppe|eintopf|brühe", n) else ("sossen" if re.search(r"dressing|^\S*so(ß|ss)e|^\S*sauce", n) else "gerichte")
    return {"B": "brot", "C": "getreide", "D": "suess", "F": "obst", "G": "gemuese", "N": "getraenke", "P": "getraenke", "Q": "fette",
            "S": "suess", "T": "fisch", "U": "fleisch", "V": "fleisch", "W": "wurst", "Y": "gerichte"}[g]


def build_foods(src, out):
    rows = list(csv.reader(open(src, encoding="utf-8")))
    head, rows = rows[0], rows[1:]
    col = {h.split()[0]: i for i, h in enumerate(head) if i > 2}
    rules = [(tuple(r.get("prefix") or [""]), re.compile(r["regex"]) if r.get("regex") else None, r["portions"])
             for r in json.load(open(os.path.join(FOODS, "portion_rules.json"), encoding="utf-8"))]
    curated = {}
    for f in ("curated_basis.json", "curated_gerichte.json", "curated_extra.json"):
        p = os.path.join(FOODS, f)
        if os.path.exists(p):
            for e in json.load(open(p, encoding="utf-8")): curated.setdefault(e["code"], []).append(e)
    if os.path.exists(out): os.remove(out)
    db = sqlite3.connect(out)
    db.executescript("""PRAGMA page_size=4096; PRAGMA journal_mode=OFF;
      CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT) WITHOUT ROWID;
      CREATE TABLE food(id INTEGER PRIMARY KEY, code TEXT NOT NULL, name TEXT NOT NULL, official TEXT NOT NULL, aka TEXT NOT NULL,
        cat INTEGER NOT NULL, rank INTEGER NOT NULL, liquid INTEGER NOT NULL, portions TEXT NOT NULL, nutrients BLOB NOT NULL);""")
    n = 0
    def liquid(cat, name): return int(cat == "getraenke" or bool(re.match(r"(?i)^(vollmilch|fettarme milch|milch|h-milch|magermilch|kuhmilch|kefir|buttermilch|haferdrink|sojadrink|mandeldrink|reisdrink|kokosdrink)", name)))
    for r in rows:
        code, official = r[0].strip(), re.sub(r"\s+", " ", r[1]).strip()
        vec = array.array("f")
        for _, c, k in NUTRIENTS:
            v = r[col[c]].strip()
            if v in TRACES: vec.append(0.0); continue
            try: vec.append(float(v) * k)
            except ValueError: vec.append(math.nan)
        portions = next((p for pre, rx, p in rules if code.startswith(pre) and (rx is None or rx.search(official))), [["1 Portion", 100]])
        entries = curated.get(code) or [{"name": official, "aka": [], "cat": category(code, official), "rank": 0, "portions": portions}]
        for e in entries:
            n += 1
            db.execute("INSERT INTO food VALUES(?,?,?,?,?,?,?,?,?,?)", (n, code, e["name"], official, "|".join(e["aka"]), CATS.index(e["cat"]), e["rank"],
                       liquid(e["cat"], e["name"]), json.dumps(e["portions"], ensure_ascii=False, separators=(",", ":")), vec.tobytes()))
    db.execute("CREATE INDEX food_code ON food(code)")
    meta = {"nutrients": ",".join(k for k, _, _ in NUTRIENTS), "categories": ",".join(CATS),
            "source": "Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), Version 4.0 – Deutsche Nährstoffdatenbank. Karlsruhe. DOI: 10.25826/Data20251217-134202-0",
            "license": "CC BY 4.0", "changes": "Alltagsnamen, Suchbegriffe, Kategorien und Portionsgrößen ergänzt; Auswahl von Nährstoffen; Einheiten vereinheitlicht."}
    db.executemany("INSERT INTO meta VALUES(?,?)", meta.items()); db.commit(); db.execute("VACUUM"); db.close()
    print("foods:", n, "Einträge,", sum(len(v) for v in curated.values()), "kuratiert,", os.path.getsize(out) // 1024, "KB")


OFF_CATS = [("en:waters", "getraenke"), ("en:beverages", "getraenke"), ("en:plant-based-milk", "pflanzlich"), ("en:meat-alternatives", "pflanzlich"), ("en:meat-analogues", "pflanzlich"),
            ("en:cheeses", "kaese"), ("en:eggs", "ei"), ("en:breakfast-cereals", "fruehstueck"), ("en:mueslis", "fruehstueck"), ("en:breads", "brot"), ("en:sausages", "wurst"),
            ("en:hams", "wurst"), ("en:prepared-meats", "wurst"), ("en:meats", "fleisch"), ("en:seafood", "fisch"), ("en:fishes", "fisch"), ("en:chocolates", "suess"), ("en:candies", "suess"),
            ("en:biscuits", "suess"), ("en:cakes", "suess"), ("en:ice-creams", "suess"), ("en:sweet-snacks", "suess"), ("en:desserts", "suess"), ("en:sweet-spreads", "suess"),
            ("en:nuts", "nuesse"), ("en:salty-snacks", "snacks"), ("en:crisps", "snacks"), ("en:snacks", "snacks"), ("en:soups", "suppen"), ("en:sauces", "sossen"), ("en:condiments", "sossen"),
            ("en:meals", "gerichte"), ("en:pizzas", "gerichte"), ("en:pastas", "getreide"), ("en:cereals-and-potatoes", "getreide"), ("en:rice", "getreide"), ("en:legumes", "huelsenfruechte"),
            ("en:vegetable-oils", "fette"), ("en:fats", "fette"), ("en:fruits", "obst"), ("en:vegetables", "gemuese"), ("en:dairies", "milch"), ("en:spices", "gewuerze")]
SMALL = {"und", "mit", "ohne", "in", "aus", "de", "la", "le", "au", "et", "with", "of", "the", "auf", "für", "vom", "zum", "a", "à"}


def nice(name, brand):
    s = re.sub(r"[\u200b-\u200f\u2028-\u202e\ufeff\u00ad]", "", name)
    s = re.sub(r"\s+", " ", s).strip(" -–,;.*|/")
    letters = [c for c in s if c.isalpha()]
    if letters and sum(c.isupper() for c in letters) > 0.75 * len(letters) and len(letters) > 5:
        s = " ".join(w.lower() if w.lower() in SMALL and i else (w if len(w) <= 3 and w.isalpha() and w.isupper() and w.lower() not in SMALL else w[:1].upper() + w[1:].lower())
                     for i, w in enumerate(s.split(" ")))
    if brand and fold(s).startswith(fold(brand) + " ") and len(s) > len(brand) + 3: s = s[len(brand):].strip(" -–,:")
    s = s[:1].upper() + s[1:]
    return s[:72].strip()


def build_products(src, out):
    items = pickle.load(open(src, "rb"))
    rows = []
    for code, name, brand, qty, servq, sserv, prodq, scans, compl, kcal, v, cats, micro, mod in items:
        brand = re.sub(r"\s+", " ", brand).strip()[:32]
        if brand.isupper() and len(brand) > 4: brand = brand.title()
        n = nice(name, brand)
        if len(n) < 2: continue
        german = 1.0 if len(code) == 13 and "400" <= code[:3] <= "440" else (0.7 if len(code) == 8 and code[0] in "24" else 0.0)
        if re.search(r"[äöüß]|(?i:\b(und|mit|ohne|natur|bio|milch|käse|brot)\b)", n): german += 0.35
        score = math.log2(1 + scans) + 2.4 * german + 0.8 * min(compl, 1) + (0.4 if mod > 1672531200 else 0)
        cat = next((c for t, c in OFF_CATS if t in cats), "sonstiges")
        q = re.sub(r"(?i)unknown", "", re.sub(r"\s+", " ", qty)).strip()[:16]
        ml = int(cat == "getraenke" or bool(re.search(r"(?i)\d\s*(ml|cl|l|liter)\b", q)))
        s = servq if servq and 1 <= servq <= 1000 else 0
        i10 = lambda x: -1 if x is None else int(round(x * 10))
        rows.append((score, int(code), n, brand, q, CATS.index(cat), ml, int(round(s)), int(round(kcal)), i10(v["prot"]), i10(v["carb"]), i10(v["fat"]),
                     i10(v["fib"]), i10(v["sug"]), i10(v["sat"]), -1 if v["salt"] is None else int(round(v["salt"] * 100)), i10(v["alc"] * 0.789) if v["alc"] else -1))
    rows.sort(key=lambda r: -r[0])
    if os.path.exists(out): os.remove(out)
    db = sqlite3.connect(out)
    db.executescript("""PRAGMA page_size=4096; PRAGMA journal_mode=OFF;
      CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT) WITHOUT ROWID;
      CREATE TABLE product(id INTEGER PRIMARY KEY, code INTEGER NOT NULL, name TEXT NOT NULL, brand TEXT NOT NULL, qty TEXT NOT NULL, cat INTEGER NOT NULL, liquid INTEGER NOT NULL,
        serving INTEGER NOT NULL, kcal INTEGER NOT NULL, protein INTEGER, carbs INTEGER, fat INTEGER, fiber INTEGER, sugar INTEGER, satFat INTEGER, salt INTEGER, alcohol INTEGER);
      CREATE VIRTUAL TABLE product_fts USING fts5(t, content='', detail=none, columnsize=0, tokenize='ascii');""")
    seen = set(); n = 0
    for r in rows:
        if r[1] in seen: continue
        seen.add(r[1]); n += 1
        db.execute("INSERT INTO product VALUES(" + ",".join("?" * 17) + ")", (n,) + r[1:])
        db.execute("INSERT INTO product_fts(rowid,t) VALUES(?,?)", (n, fold(r[2] + " " + r[3])))
    db.execute("CREATE UNIQUE INDEX product_code ON product(code)")
    db.execute("INSERT INTO product_fts(product_fts) VALUES('optimize')")
    meta = {"categories": ",".join(CATS), "source": "Open Food Facts (openfoodfacts.org), Auszug für Deutschland, Stand 2026-12", "license": "Open Database License (ODbL) 1.0; Inhalte: Database Contents License (DbCL) 1.0"}
    db.executemany("INSERT INTO meta VALUES(?,?)", meta.items()); db.commit(); db.execute("VACUUM"); db.close()
    print("products:", n, "Einträge,", os.path.getsize(out) // 1024, "KB")


if __name__ == "__main__":
    bls, off, target = sys.argv[1:4]
    build_foods(bls, os.path.join(target, "foods.sqlite"))
    build_products(off, os.path.join(target, "products.sqlite"))
