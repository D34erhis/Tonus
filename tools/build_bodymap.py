#!/usr/bin/env python3
"""Zeichnet die Körperkarte (eigene Vektorgrafik) und schreibt bodymap.json für die App.

Jede Form ist eine geschlossene, geglättete Kurve durch wenige Stützpunkte (Catmull-Rom → Bézier).
Koordinaten: x relativ zur Körpermitte (rechte Bildhälfte), y von oben; die linke Hälfte wird gespiegelt.
Faserlinien folgen grob dem Verlauf der Muskelfasern.
"""
import json, math, os, sys
from shapely.geometry import LineString, MultiLineString, Polygon
from shapely.ops import unary_union

CX, W, H = 200, 400, 860


def spline(pts, closed=True, k=0.5, step=None):
    """Liefert Bézier-Segmente [(p0,c1,c2,p1)]. Punkte mit drittem Wert 'c' bleiben Ecken."""
    n = len(pts); P = [(p[0], p[1]) for p in pts]; corner = [len(p) > 2 for p in pts]
    segs = []
    for i in range(n if closed else n - 1):
        p0, p1, p2, p3 = P[(i - 1) % n], P[i], P[(i + 1) % n], P[(i + 2) % n]
        d1, d2, d3 = (max(math.dist(a, b), 1e-6) ** k for a, b in ((p0, p1), (p1, p2), (p2, p3)))
        def tan(a, b, c, da, db):
            return tuple((b[j] - a[j]) / da - (c[j] - a[j]) / (da + db) + (c[j] - b[j]) / db for j in (0, 1))
        t1 = tan(p0, p1, p2, d1, d2); t2 = tan(p1, p2, p3, d2, d3)
        c1 = p1 if corner[i] else (p1[0] + t1[0] * d2 / 3, p1[1] + t1[1] * d2 / 3)
        c2 = p2 if corner[(i + 1) % n] else (p2[0] - t2[0] * d2 / 3, p2[1] - t2[1] * d2 / 3)
        segs.append((p1, c1, c2, p2))
    return segs


def flatten(segs, n=10):
    out = []
    for a, b, c, d in segs:
        for i in range(n):
            t = i / n; u = 1 - t
            out.append(tuple(u ** 3 * a[j] + 3 * u * u * t * b[j] + 3 * u * t * t * c[j] + t ** 3 * d[j] for j in (0, 1)))
    return out


def path(segs, mirror):
    f = lambda p: f"{(CX - p[0]) if mirror else (CX + p[0]):.1f} {p[1]:.1f}"
    return "M" + f(segs[0][0]) + "".join(f"C{f(b)} {f(c)} {f(d)}" for _, b, c, d in segs) + "Z"


def limb(a, b):
    """Koordinaten entlang eines Körperteils: t von a nach b, s in Punkten nach außen."""
    L = math.dist(a, b); d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L); n = (d[1], -d[0])
    return lambda pts: [((a[0] + (b[0] - a[0]) * p[0] + n[0] * p[1], a[1] + (b[1] - a[1]) * p[0] + n[1] * p[1]) + tuple(p[2:])) for p in pts]


UP = limb((103, 172), (141, 300))      # Oberarm
FO = limb((141, 300), (171, 414))      # Unterarm mit Hand
N = None

# (Muskel oder None, Punkte, Faserangabe): ("a", Winkel in Grad) parallel, ("f", x, y) Fächer aus einem Punkt
FRONT = [
    ("n:head", [(0, 18), (15, 20), (27, 34), (31, 54), (31, 72), (28, 92), (20, 108), (9, 117), (0, 119)], N),
    ("n:ear", [(31, 62), (36, 59), (37, 69), (35, 79), (31, 82)], N),
    ("n:neck", [(18, 110), (26, 100), (27, 120), (25, 132), (14, 148), (5, 156), (4, 140), (9, 126)], N),
    ("traps", [(29, 127), (36, 136), (52, 144), (72, 150), (86, 153), (68, 156), (46, 156), (28, 153), (18, 150), (26, 140)], ("a", 20)),
    ("chestUpper", [(6, 166, "c"), (26, 160), (48, 160), (66, 166), (78, 178), (90, 192), (70, 188), (48, 186), (26, 186), (6, 188, "c")], ("f", 116, 206)),
    ("chestMid", [(6, 192, "c"), (28, 190), (50, 190), (72, 193), (93, 198), (97, 205), (90, 211), (70, 212), (46, 213), (24, 214), (6, 216, "c")], ("f", 122, 206)),
    ("chestLower", [(6, 220, "c"), (26, 218), (48, 217), (72, 216), (89, 215), (84, 228), (70, 240), (52, 246), (32, 246), (16, 241), (7, 233)], ("f", 118, 200)),
    ("deltFront", [(71, 160), (86, 156), (98, 160), (107, 172), (111, 189), (110, 206), (105, 221), (99, 205), (92, 189), (82, 174)], ("f", 108, 240)),
    ("deltSide", [(102, 158), (116, 164), (127, 178), (132, 197), (131, 214), (125, 229), (117, 238), (112, 226), (115, 208), (115, 188), (110, 171)], ("f", 116, 258)),
    ("biceps", UP([(0.44, -7), (0.50, 3), (0.60, 10), (0.73, 13), (0.86, 9), (0.95, 1), (0.92, -6), (0.80, -12), (0.66, -14), (0.53, -12)]), ("a", 73)),
    ("triceps", UP([(0.55, 15), (0.64, 19), (0.77, 19.5), (0.88, 15), (0.95, 9), (0.86, 12.5), (0.75, 17), (0.64, 15)]), N),
    ("triceps", UP([(0.42, -13), (0.53, -18), (0.67, -20), (0.82, -17), (0.92, -10.5), (0.80, -15.5), (0.65, -17), (0.51, -15)]), N),
    ("forearms", FO([(-0.12, 12), (0.0, 17), (0.18, 20), (0.36, 17), (0.54, 10.5), (0.67, 7), (0.55, 4), (0.36, 6), (0.16, 7), (0.0, 7)]), ("a", 78)),
    ("forearms", FO([(0.02, -11), (0.14, -16), (0.32, -16), (0.50, -12), (0.67, -8), (0.67, 2), (0.50, 1), (0.30, 3), (0.12, 3), (0.03, -2)]), ("a", 73)),
    ("wrists", FO([(0.71, -7.2), (0.71, 6.4), (0.84, 6), (0.96, 6.2), (0.975, 0), (0.96, -6.5), (0.84, -6.4)]), ("a", 75)),
    ("obliques", [(83, 235), (95, 225), (97, 237), (92, 247), (82, 248), (74, 245)], ("a", 30)),
    ("obliques", [(63, 250), (77, 249), (93, 251), (90, 263), (80, 267), (61, 261), (51, 253)], ("a", 32)),
    ("obliques", [(43, 254), (57, 264), (78, 271), (88, 269), (84, 284), (72, 287), (53, 280), (41, 270)], ("a", 34)),
    ("obliques", [(41, 275), (53, 285), (72, 291), (82, 289), (77, 303), (73, 318), (74, 334), (78, 350), (82, 364), (72, 367), (57, 371), (42, 376), (38, 352), (41, 328), (42, 300)], ("a", 38)),
    ("abs", [(4, 250, "c"), (18, 251), (32, 253), (37, 262), (37, 276), (31, 282), (4, 283, "c")], ("a", 90)),
    ("abs", [(4, 287, "c"), (30, 286), (37, 291), (38, 306), (33, 314), (4, 315, "c")], ("a", 90)),
    ("abs", [(4, 319, "c"), (32, 318), (37, 324), (36, 342), (31, 350), (4, 351, "c")], ("a", 90)),
    ("abs", [(4, 355, "c"), (30, 354), (34, 362), (31, 382), (22, 404), (10, 422), (4, 427, "c")], ("a", 88)),
    ("deepCore", [(41, 380), (57, 375), (72, 371), (81, 372), (73, 386), (59, 401), (43, 416), (27, 428), (17, 427), (28, 408), (37, 393)], ("a", 148)),
    ("hipFlexors", [(83, 377), (87, 391), (85, 409), (79, 425), (69, 430), (56, 426), (42, 425), (56, 412), (70, 396)], ("a", 118)),
    ("abductors", [(87, 372), (93, 388), (98, 410), (100, 432), (98, 452), (93, 442), (90, 422), (90, 402)], ("a", 82)),
    ("adductors", [(5, 436), (18, 435), (35, 431), (46, 432), (43, 458), (37, 490), (30, 520), (22, 544), (16, 516), (10, 482), (6, 456)], ("f", 2, 420)),
    ("quads", [(54, 434), (71, 435), (80, 443), (83, 474), (82, 512), (77, 552), (69, 590), (61, 598), (54, 588), (50, 552), (48, 512), (49, 470)], ("a", 92)),
    ("quads", [(88, 440), (95, 458), (101, 488), (102, 524), (99, 562), (92, 596), (84, 614), (75, 609), (78, 584), (84, 548), (87, 508), (87, 472)], ("a", 97)),
    ("quads", [(40, 498), (45, 520), (47, 552), (52, 586), (56, 604), (49, 619), (38, 622), (30, 607), (28, 582), (32, 546)], ("a", 72)),
    ("d:knee", [(46, 630), (57, 612), (69, 615), (79, 625), (78, 642), (69, 655), (57, 659), (47, 650)], N),
    ("calves", [(60, 667), (70, 664), (76, 684), (77, 716), (72, 754), (65, 788), (59, 804), (56, 782), (56, 742), (56, 700)], ("a", 92)),
    ("calves", [(80, 660), (88, 680), (91, 712), (87, 744), (79, 780), (71, 803), (70, 784), (76, 752), (81, 716), (81, 688)], ("a", 95)),
    ("calves", [(41, 657), (50, 667), (52, 692), (51, 724), (46, 752), (39, 764), (32, 742), (28, 708), (32, 676)], ("a", 88)),
]

BACK = [
    ("n:head", [(0, 18), (15, 20), (27, 34), (31, 54), (31, 72), (28, 90), (21, 104), (10, 110), (0, 111)], N),
    ("n:ear", [(31, 62), (36, 59), (37, 69), (35, 79), (31, 82)], N),
    ("traps", [(3, 114, "c"), (15, 112), (22, 126), (36, 140), (58, 149), (80, 154), (88, 160), (74, 167), (55, 172), (42, 182), (33, 200), (25, 226), (15, 258), (5, 288), (3, 292, "c")], ("f", 100, 158)),
    ("deltRear", [(78, 171), (92, 163), (105, 163), (110, 177), (107, 193), (98, 203), (84, 200), (71, 190), (65, 180)], ("f", 122, 236)),
    ("deltSide", [(109, 161), (120, 169), (129, 184), (133, 203), (131, 220), (125, 233), (117, 239), (111, 226), (113, 209), (116, 192), (115, 175)], ("f", 116, 258)),
    ("upperBack", [(49, 184), (61, 184), (77, 199), (93, 208), (97, 214), (85, 223), (68, 226), (50, 218), (39, 206), (40, 194)], ("f", 110, 206)),
    ("upperBack", [(56, 227), (72, 231), (89, 226), (101, 218), (102, 231), (94, 245), (80, 249), (64, 244)], ("f", 116, 214)),
    ("upperBack", [(35, 210), (46, 221), (55, 234), (48, 242), (36, 246), (24, 252), (27, 236)], ("a", 128)),
    ("lats", [(22, 257), (36, 251), (52, 247), (64, 250), (80, 255), (94, 252), (92, 273), (83, 297), (73, 319), (60, 339), (47, 351), (38, 340), (30, 316), (21, 294), (14, 280)], ("f", 110, 214)),
    ("lowerBack", [(4, 298, "c"), (11, 288), (18, 300), (26, 322), (34, 344), (37, 364), (32, 388), (20, 406), (4, 412, "c")], ("a", 88)),
    ("obliques", [(75, 322), (74, 338), (78, 354), (83, 368), (76, 375), (64, 375), (55, 371), (51, 358), (62, 344)], ("a", 125)),
    ("deepCore", [(42, 355), (50, 363), (55, 375), (46, 384), (37, 392), (39, 376), (41, 366)], N),
    ("abductors", [(39, 396), (56, 383), (74, 380), (87, 379), (93, 394), (97, 414), (87, 416), (72, 409), (54, 408), (37, 412)], ("f", 98, 440)),
    ("glutes", [(5, 418), (20, 412), (40, 414), (60, 413), (80, 418), (95, 425), (101, 448), (98, 474), (86, 494), (64, 505), (40, 506), (18, 498), (6, 484)], ("a", 32)),
    ("hamstrings", [(58, 512), (76, 505), (87, 506), (91, 530), (91, 562), (86, 598), (80, 628), (73, 640), (69, 620), (64, 586), (58, 548)], ("a", 86)),
    ("hamstrings", [(27, 509), (42, 512), (53, 514), (54, 546), (58, 584), (57, 612), (50, 634), (42, 642), (37, 624), (33, 590), (28, 548)], ("a", 86)),
    ("adductors", [(6, 494), (21, 506), (23, 536), (27, 572), (30, 604), (24, 590), (17, 560), (10, 526)], ("a", 84)),
    ("quads", [(93, 500), (101, 484), (103, 512), (101, 548), (95, 588), (87, 616), (89, 594), (94, 560), (95, 528)], ("a", 96)),
    ("calves", [(35, 653), (46, 657), (55, 663), (57, 688), (56, 718), (50, 742), (41, 749), (32, 734), (27, 704), (29, 674)], ("a", 86)),
    ("calves", [(61, 663), (72, 657), (83, 652), (90, 676), (91, 706), (86, 733), (75, 745), (65, 738), (60, 712), (59, 686)], ("a", 94)),
    ("calves", [(42, 754), (53, 744), (61, 741), (70, 750), (79, 746), (75, 770), (69, 794), (64, 812), (56, 812), (50, 794), (45, 774)], ("a", 90)),
    ("triceps", UP([(0.45, -3), (0.54, -12), (0.66, -17), (0.79, -16), (0.88, -10), (0.82, -4), (0.68, -3), (0.55, 0)]), ("a", 76)),
    ("triceps", UP([(0.49, 6), (0.57, 12), (0.66, 18), (0.79, 18), (0.88, 13), (0.92, 6), (0.84, 2), (0.69, 1), (0.57, 3)]), ("a", 70)),
    ("d:elbow", UP([(0.94, -7), (0.94, 5), (1.02, 7), (1.07, 1), (1.02, -7)]), N),
    ("forearms", FO([(-0.07, 12), (0.04, 16.5), (0.20, 19), (0.38, 16), (0.55, 10.5), (0.68, 7), (0.56, 3), (0.36, 4), (0.18, 5), (0.04, 7)]), ("a", 78)),
    ("forearms", FO([(0.06, -12), (0.18, -16), (0.34, -15), (0.52, -11.5), (0.68, -8), (0.68, 2), (0.50, -0.5), (0.32, 0.5), (0.16, 1.5), (0.07, -3)]), ("a", 73)),
    ("wrists", FO([(0.72, -7.2), (0.72, 6.4), (0.84, 6), (0.96, 6.2), (0.975, 0), (0.96, -6.5), (0.84, -6.4)]), ("a", 75)),
]


def capsule(points, radii):
    """Weiche Röhre mit wechselnder Dicke, für Finger, Füße und Übergänge."""
    from shapely.geometry import Point
    pieces = []
    for (a, ra), (b, rb) in zip(list(zip(points, radii))[:-1], list(zip(points, radii))[1:]):
        steps = max(2, int(math.dist(a, b) / 2))
        pieces += [Point(a[0] + (b[0] - a[0]) * i / steps, a[1] + (b[1] - a[1]) * i / steps).buffer(ra + (rb - ra) * i / steps) for i in range(steps + 1)]
    return unary_union(pieces)


# Neutrale Körperteile, die nur zur Silhouette gehören
HAND = [
    (FO([(1.0, 0), (1.12, 1), (1.28, 1.5), (1.44, 0.5), (1.60, -2)]), (5, 7.6, 7.4, 5.4, 2.4)),
    (FO([(1.07, -4), (1.20, -12.5), (1.34, -14.5)]), (4, 2.8, 1.6)),
]
EXTRA_FRONT = HAND + [
    ([(56, 800), (58, 818), (64, 836)], (10, 11, 13)), ([(60, 832), (72, 846)], (13, 9)),            # Fuß
    ([(44, 760), (52, 800)], (9, 11)), ([(55, 620), (58, 660)], (24, 21)),                           # Knöchel, Knie
    ([(0, 420), (30, 425)], (14, 14)), ([(66, 372), (78, 420)], (22, 20)), ([(92, 212), (103, 238)], (16, 9)),
    ([(0, 160), (0, 400)], (20, 20)), ([(0, 105), (0, 150)], (22, 24)),
]
EXTRA_BACK = HAND + [
    ([(60, 806), (61, 822), (63, 840)], (9, 11, 13)), ([(58, 836), (70, 846)], (12, 9)),
    ([(56, 632), (58, 660)], (23, 21)), ([(50, 600), (54, 640)], (18, 20)), ([(0, 440), (20, 480)], (14, 16)),
    ([(0, 105), (0, 140)], (22, 24)), ([(20, 300), (60, 380)], (20, 22)), ([(92, 212), (103, 238)], (15, 9)), ([(0, 170), (0, 420)], (20, 20)),
]


def fibers(poly, spec, gap=6.4):
    if not spec: return []
    inner = poly.buffer(-2.2)
    if inner.is_empty: return []
    x0, y0, x1, y1 = poly.bounds; R = 900; lines = []
    if spec[0] == "a":
        a = math.radians(spec[1]); d = (math.cos(a), math.sin(a)); n = (-d[1], d[0]); c = ((x0 + x1) / 2, (y0 + y1) / 2)
        for i in range(-60, 61):
            o = (c[0] + n[0] * gap * (i + .5), c[1] + n[1] * gap * (i + .5)); lines.append(LineString([(o[0] - d[0] * R, o[1] - d[1] * R), (o[0] + d[0] * R, o[1] + d[1] * R)]))
    else:
        px, py = spec[1:]; pts = list(poly.exterior.coords); far = max(math.hypot(x - px, y - py) for x, y in pts)
        step = gap / (far * 0.72)
        for i in range(int(2 * math.pi / step)):
            a = i * step; lines.append(LineString([(px, py), (px + math.cos(a) * R, py + math.sin(a) * R)]))
    out = []
    for l in lines:
        g = l.intersection(inner)
        for s in (g.geoms if isinstance(g, MultiLineString) else [g]):
            if s.geom_type == "LineString" and s.length > 7: out.append([s.coords[0], s.coords[-1]])
    return out


def build(shapes, extras):
    parts, polys = [], []
    for name, pts, spec in shapes:
        central = name in ("n:head",)
        if central:
            full = [p for p in pts] + [(-p[0], p[1]) for p in reversed(pts[1:-1])]
            segs = spline(full); poly = Polygon(flatten(segs)).buffer(0); polys.append(poly)
            parts.append({"m": name, "d": path(segs, False), "f": []}); continue
        segs = spline(pts); poly = Polygon(flatten(segs)).buffer(0); polys.append(poly); polys.append(Polygon([(-x, y) for x, y in flatten(segs)]).buffer(0))
        fib = fibers(poly, spec)
        for mirror in (False, True):
            f = lambda p: f"{(CX - p[0]) if mirror else (CX + p[0]):.1f} {p[1]:.1f}"
            parts.append({"m": name, "d": path(segs, mirror), "f": ["M" + f(a) + "L" + f(b) for a, b in fib], "side": "l" if mirror else "r"})
    # Grundkörper: Vereinigung aller Formen, Lücken geschlossen, Kontur geglättet
    for pts, radii in extras:
        polys.append(capsule(pts, radii)); polys.append(capsule([(-x, y) for x, y in pts], radii))
    base = unary_union(polys).buffer(3.6)
    body = base.buffer(11).buffer(-11)            # Übergänge zwischen Muskeln weich schließen
    hands = unary_union([p.buffer(3.6) for p in polys if p.bounds[3] > 414 and p.bounds[1] < 520 and max(abs(p.bounds[0]), abs(p.bounds[2])) > 150])
    cut = Polygon([(-400, 424), (400, 424), (400, 560), (150, 560), (150, 424), (-150, 424), (-150, 560), (-400, 560)]).buffer(0)
    body = unary_union([body.difference(cut), base.intersection(cut), hands.buffer(1.2).buffer(-1.2)])
    base = body.buffer(-3).buffer(6).buffer(-3).buffer(2.2).buffer(-2.2)
    geoms = base.geoms if base.geom_type == "MultiPolygon" else [base]
    d = ""
    for g in geoms:
        if g.area < 400: continue
        for ring in [g.exterior] + [i for i in g.interiors if Polygon(i).area > 260]:
            c = list(ring.simplify(0.35).coords)[:-1]
            d += path(spline([(x, y) for x, y in c]), False)
    return {"base": d, "parts": parts}


if __name__ == "__main__":
    data = {"width": W, "height": H, "front": build(FRONT, EXTRA_FRONT), "back": build(BACK, EXTRA_BACK)}
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "Packages", "TonusCore", "Sources", "TonusCore", "Resources", "bodymap.json")
    json.dump(data, open(out, "w"), separators=(",", ":"))
    print(os.path.getsize(out) // 1024, "KB", {k: len(data[k]["parts"]) for k in ("front", "back")})
    if len(sys.argv) > 1:
        sel = set(sys.argv[2].split(",")) if len(sys.argv) > 2 else set()
        dark = len(sys.argv) > 3
        bg, body, mus, line, hot, mid = ("#0E1012", "#1D2124", "#3A4046", "#0E1012", "#E5392B", "#2A2F33") if dark else ("#F4F5F3", "#DCDFDD", "#A9B0B0", "#F4F5F3", "#D9291C", "#CBD0CE")
        s = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {2*W} {H}" width="{2*W}" height="{H}"><rect width="{2*W}" height="{H}" fill="{bg}"/>'
        for i, v in enumerate(("front", "back")):
            s += f'<g transform="translate({i*W} 0)"><path d="{data[v]["base"]}" fill="{body}" fill-rule="evenodd"/>'
            for p in data[v]["parts"]:
                neutral = p["m"][1] == ":"; c = (body if p["m"][0] == "n" else mid) if neutral else (hot if p["m"] in sel else mus)
                s += f'<path d="{p["d"]}" fill="{c}"/>' + ("" if neutral and False else "".join(f'<path d="{f}" stroke="{line}" stroke-opacity="{.34 if p["m"] in sel else .3}" stroke-width="1" stroke-linecap="round"/>' for f in p["f"]))
            s += "</g>"
        open(sys.argv[1], "w").write(s + "</svg>")
