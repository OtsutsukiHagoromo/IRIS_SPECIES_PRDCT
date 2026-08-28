# Deep Time Atlas

A working research kit for mapping ancient sites, the connections claimed between
them, and how strong the evidence for each connection actually is.

It is deliberately small and hand-curated. The point is not to have every site —
it is to have a structure where every claim carries a date, a source, and an
evidence tier, so that adding to it teaches you something.

```
data/sites.csv     88 sites, 3.3 Ma to 1450 CE
data/links.csv     79 claimed connections between them
build.py           validates the data and builds the atlas
atlas.template.html  the atlas UI (edit here, not in atlas.html)
atlas.html         generated — an interactive map + timeline, opens in any browser
METHOD.md          how to do this without fooling yourself. Read this first.
```

## Run it

```bash
python3 build.py          # validate + rebuild atlas.html
python3 build.py --check  # validate the CSVs only
open atlas.html           # or just double-click it
```

`build.py` needs nothing but the standard library. (Regenerating the coastline
geometry in `build/coastlines.txt` needs `geopandas`, but it is cached, so you
only need that if you change the projection.)

## Using the atlas

- The **time slider** is logarithmic on years-before-present, so 3.3 million
  years ago and 500 BCE are both reachable. Sites dim when they are outside
  their occupation span; connections fade when they are outside their active window.
- **Solid arcs** are established connections; **dashed** are debated or contested.
- Click any site — or any bar in the timeline — for its dates, what it changed,
  its sources, and every connection claimed for it with the evidence behind it.
- The **Open questions** panel lists sites with no connection recorded yet. That
  list is the to-do list, not a claim that those places stood alone.

## The data model

`sites.csv`

| column | meaning |
|---|---|
| `id` | stable key used by `links.csv` |
| `lat`, `lon` | decimal degrees, approximate to the site centre |
| `start_year`, `end_year` | signed years — negative is BCE. Approximate spans of the phase that matters, not the full occupation |
| `category` | settlement, urban, ritual, burial, monument, technology, writing, archive, port, trade resource, agriculture, symbolic |
| `confidence` | `established` / `debated` / `contested` — see METHOD.md §3 |
| `significance` | one sentence on why this site changes the picture |
| `sources` | who to read. Not a bibliography — a pointer |

`links.csv`

| column | meaning |
|---|---|
| `source`, `target` | site ids |
| `link_type` | material, trade, crop, technology, script, motif, migration, genetic, archive |
| `directed` | `yes` if the claim has a direction (A → B), `no` if it is mutual contact |
| `evidence` | what physically supports the link |
| `confidence` | the tier of *this claim*, independent of the sites' tiers |

## Adding to it

1. Find the claim in a primary source — an excavation report or a peer-reviewed
   paper, not a summary of one.
2. Add the row. Fill `sources` before anything else; a row without a source is
   noise.
3. Tier it honestly. If you had to argue with yourself to call it established,
   it is debated.
4. `python3 build.py` — it will refuse to build on a dangling site id, an
   impossible date range, an unknown tier, or a missing source.

## Caveats worth stating plainly

- Coordinates are approximate site centres, good enough for a world map and not
  for fieldwork.
- Date spans are compressed judgement calls. Several are contested by decades or
  centuries (Thera and Ban Chiang especially) — the CSV cannot carry that nuance,
  the `significance` field says so where it matters.
- The map is equirectangular, so long arcs are not true great circles and
  distances distort badly at high latitudes.
- This is a compilation of *published claims*, assembled to be argued with.
  Verify against the cited sources before citing it anywhere.
