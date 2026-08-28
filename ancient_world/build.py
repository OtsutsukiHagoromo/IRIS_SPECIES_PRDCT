#!/usr/bin/env python3
"""Build the Deep Time Atlas from the CSV datasets.

Usage: python3 build.py            # validates data, writes atlas.html
       python3 build.py --check    # validate only

The CSVs are the source of truth. Edit them, re-run this, and the atlas
updates. Years are signed integers: negative = BCE, positive = CE.
"""
import csv, json, os, sys, math, warnings

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "data")
BUILD = os.path.join(HERE, "build")

MACRO = {
    "North Africa": "Africa", "East Africa": "Africa", "Southern Africa": "Africa",
    "West Africa": "Africa", "Red Sea": "Africa",
    "Southwest Asia": "Southwest Asia", "Levant": "Southwest Asia",
    "Anatolia": "Southwest Asia", "Mesopotamia": "Southwest Asia",
    "Sinai": "Southwest Asia", "Persian Gulf": "Southwest Asia",
    "South Asia": "South Asia",
    "Central Asia": "Central Asia & Steppe", "Eurasian steppe": "Central Asia & Steppe",
    "East Asia": "East Asia", "Southeast Asia": "Southeast Asia",
    "Western Europe": "Europe", "Central Europe": "Europe", "Eastern Europe": "Europe",
    "Southeast Europe": "Europe", "Aegean": "Europe", "Mediterranean": "Europe",
    "Oceania": "Oceania",
    "North America": "Americas", "Mesoamerica": "Americas", "Andes": "Americas",
    "South America": "Americas",
}
MACRO_ORDER = ["Africa", "Southwest Asia", "Europe", "Central Asia & Steppe",
               "South Asia", "East Asia", "Southeast Asia", "Oceania", "Americas"]


def load(name):
    with open(os.path.join(DATA, name), newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def validate(sites, links):
    problems = []
    ids = set()
    for s in sites:
        if s["id"] in ids:
            problems.append(f"duplicate site id: {s['id']}")
        ids.add(s["id"])
        try:
            lat, lon = float(s["lat"]), float(s["lon"])
            a, b = int(s["start_year"]), int(s["end_year"])
        except ValueError:
            problems.append(f"{s['id']}: non-numeric lat/lon/year")
            continue
        if not (-90 <= lat <= 90 and -180 <= lon <= 180):
            problems.append(f"{s['id']}: coordinates off the globe")
        if a > b:
            problems.append(f"{s['id']}: start_year after end_year")
        if s["confidence"] not in ("established", "debated", "contested"):
            problems.append(f"{s['id']}: unknown confidence tier {s['confidence']!r}")
        if s["region"] not in MACRO:
            problems.append(f"{s['id']}: region {s['region']!r} not mapped to a macro-region")
        if not s["sources"].strip():
            problems.append(f"{s['id']}: no source cited")
    for i, l in enumerate(links, 2):
        for end in ("source", "target"):
            if l[end] not in ids:
                problems.append(f"links.csv line {i}: unknown site {l[end]!r}")
        if l["confidence"] not in ("established", "debated", "contested"):
            problems.append(f"links.csv line {i}: unknown confidence tier")
        if not l["sources"].strip():
            problems.append(f"links.csv line {i}: no source cited")
    return problems


def gaps(sites, links):
    """Research prompts: what the dataset does not yet say."""
    linked = {l["source"] for l in links} | {l["target"] for l in links}
    return sorted(s["id"] for s in sites if s["id"] not in linked)


def coastlines():
    """Simplified world coastline as one SVG path, in a 3600x1800 equirectangular box."""
    cached = os.path.join(BUILD, "coastlines.txt")
    if os.path.exists(cached):
        return open(cached, encoding="utf-8").read()
    warnings.filterwarnings("ignore")
    import geopandas as gpd  # only needed when regenerating
    g = gpd.read_file(gpd.datasets.get_path("naturalearth_lowres"))
    geom = g.geometry.simplify(0.35).unary_union
    parts = geom.geoms if geom.geom_type.startswith("Multi") else [geom]
    out = []
    for poly in parts:
        for ring in [poly.exterior] + list(poly.interiors):
            pts = [f"{(x + 180) * 10:.0f},{(90 - y) * 10:.0f}" for x, y in ring.coords]
            if len(pts) >= 4:
                out.append("M" + "L".join(pts) + "Z")
    d = " ".join(out)
    os.makedirs(BUILD, exist_ok=True)
    open(cached, "w", encoding="utf-8").write(d)
    return d


def main():
    sites, links = load("sites.csv"), load("links.csv")
    problems = validate(sites, links)
    for p in problems:
        print("DATA ERROR:", p, file=sys.stderr)
    if problems:
        sys.exit(1)
    unlinked = gaps(sites, links)
    print(f"{len(sites)} sites, {len(links)} links, {len(unlinked)} sites not yet connected to anything")
    if "--check" in sys.argv:
        return

    payload = {
        "sites": [{
            "id": s["id"], "name": s["name"], "country": s["modern_country"],
            "region": s["region"], "macro": MACRO[s["region"]],
            "lat": float(s["lat"]), "lon": float(s["lon"]),
            "t0": int(s["start_year"]), "t1": int(s["end_year"]),
            "culture": s["culture"], "cat": s["category"],
            "conf": s["confidence"], "note": s["significance"], "src": s["sources"],
        } for s in sites],
        "links": [{
            "s": l["source"], "t": l["target"], "kind": l["link_type"],
            "t0": int(l["start_year"]), "t1": int(l["end_year"]),
            "dir": l["directed"] == "yes", "conf": l["confidence"],
            "ev": l["evidence"], "src": l["sources"],
        } for l in links],
        "macroOrder": MACRO_ORDER,
        "unlinked": unlinked,
    }
    tpl = open(os.path.join(HERE, "atlas.template.html"), encoding="utf-8").read()
    html = tpl.replace("__COASTLINES__", coastlines()).replace(
        "__DATA__", json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
    out = os.path.join(HERE, "atlas.html")
    open(out, "w", encoding="utf-8").write(html)
    print("wrote", out, f"({len(html) / 1024:.0f} KB)")


if __name__ == "__main__":
    main()
