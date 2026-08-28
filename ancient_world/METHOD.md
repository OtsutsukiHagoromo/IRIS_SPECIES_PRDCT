# How to do this without fooling yourself

Connecting dots between ancient civilisations is the most seductive and the most
error-prone thing you can do with archaeology. Two sites having stepped pyramids,
flood myths, or similar symbols is *not* evidence they are connected. Humans are
one species with one cognitive toolkit facing similar problems — convergence is
the null hypothesis, not the exception.

This file is the discipline that keeps the project honest. The dataset in `data/`
follows it.

---

## 1. Turn the big question into answerable ones

"How did civilisation begin and spread" cannot be tested. These can:

| Vague | Answerable |
|---|---|
| Where did civilisation start? | Where and when do we first see *X* — sedentism, monumental labour, writing, metallurgy, standardised weights — and how do those dates relate to each other? |
| Did they all connect? | Does material *M* from a single known source appear at site *S*, and what is the earliest secure date for it there? |
| Did India/Turkey change everything? | Does the new evidence move the earliest secure date for *X* in that region, and by how much, and does the dated sample come from the same context as the object? |
| Are these two cultures related? | Do the sequence of dates form a gradient consistent with transmission, and are there intermediate finds along the route? |

Each answerable question names a **thing**, a **place**, a **date**, and a
**way of being wrong**.

## 2. Know what each kind of evidence can and cannot prove

Strongest to weakest for demonstrating contact:

1. **Provenance science** — obsidian by trace-element fingerprint, lapis by
   source geology, tin and copper by isotope ratio, amber by IR spectrum. If the
   object at site B can only have come from the ground at site A, you have
   contact. This is the single best tool in the box.
2. **Ancient DNA** — proves people moved, and roughly when. It says nothing
   about *why*, and it is not a proxy for culture (see Xiaohe: three culture
   packages, one isolated gene pool).
3. **Isotopes in teeth and bone** — strontium and oxygen show where an
   individual grew up. Proves individual mobility, not systems of exchange.
4. **Radiocarbon with Bayesian modelling** — sequences and rates. Its weakness
   is *association*: the date belongs to the sample, not the object beside it.
5. **Domesticates** — crops and animals carry their wild progenitor's geography
   with them. Wheat cannot be domesticated where the wild grass never grew.
6. **Writing and language** — script forms and loanwords track transmission
   well; deep language relationships are much weaker evidence than they feel.
7. **Style, motif, and myth** — the weakest, and the one everybody reaches for
   first. Useful only *within* an already-demonstrated contact network.

## 3. Tier every claim, and never let a tier drift upward

The dataset uses three tiers, and they are the whole point of it:

- **established** — reproduced, published in peer-reviewed venues, no serious
  dissent among people who work on the material.
- **debated** — the evidence is real and published, but specialists disagree on
  the interpretation, the chronology, or the direction of transmission.
- **contested** — the claim is asserted, but the method, the context
  association, or the peer review is missing or has failed.

Two rules: a claim's tier lives with the claim forever, and a chain of
"debated" links does not add up to an established conclusion. It multiplies down.

## 4. The four tests before drawing a line between two sites

Before adding a connection, ask:

1. **Chronology** — is A actually earlier than B, using calibrated dates with
   error bars, not round numbers? Overlapping error bars mean you cannot claim
   direction.
2. **Intermediates** — is there anything between them? Real diffusion leaves a
   trail. A link with 3,000 km and no finds in between is a hypothesis.
3. **Specificity** — is the shared trait arbitrary enough that convergence is
   implausible? A pyramid is a stable solution to stacking stone. A specific
   sign order, an alloy recipe, or a weight ratio is arbitrary.
4. **Package coherence** — do several unrelated traits travel together? One
   shared motif is noise; a crop suite plus its tools plus its vocabulary is
   transmission.

**Galton's problem**: cultures are not independent samples. Similar neighbours
inflate every correlation you compute across them. If you do statistics on this
data, you must control for shared ancestry and proximity, or your result is
guaranteed and meaningless.

## 5. Red flags — the checklist for anything you read

- The date is announced at a press conference or in a government report before
  peer review (the claim may still be right — but it is untested).
- The dated material is charcoal or sediment *near* the object rather than the
  object's own context.
- A single site carries the whole argument.
- The argument runs "mainstream archaeology refuses to consider…"
- Lost continents, ancient global civilisations, or anyone but the local
  ancestors credited with the monuments. This one has a political history:
  Great Zimbabwe's African authorship was officially denied for decades.

Two cases are in the dataset on purpose as calibration:

- **Gunung Padang** — a 2023 paper claiming a 25,000-year-old buried pyramid was
  retracted by the journal in 2024. The real site is a late Holocene megalithic
  terrace. This shows peer review working, slowly.
- **Visoko ("Bosnian pyramid")** — a natural hill, rejected by geologists and by
  the European Association of Archaeologists, still drawing tourists.

And one live case worth following in real time:

- **Sivagalai, Tamil Nadu** — a 2025 state-department report dates iron
  artefacts to 3345–2953 BCE, which would make it the earliest iron in the
  world. AMS and OSL work by outside labs, ten reviewers, released as a
  departmental report rather than a journal article. The question that decides
  it is not "is the lab good" but **"is the dated sample from the same sealed
  context as the iron?"** Watch for the peer-reviewed publication and for
  independent re-excavation. Treat as `contested` until then — which is a
  statement about publication status, not about Tamil Nadu.

The same discipline applies to Göbekli Tepe (`established`: dozens of dates,
a dozen sister sites, decades of excavation) — the age is not in doubt; the
*interpretation* as a "temple" built by pure foragers is where the argument now is.

## 6. Where the data actually lives — all free

**Site gazetteers and excavation archives**
- Pleiades — ancient places gazetteer with coordinates: <https://pleiades.stoa.org>
- Open Context — published, reusable excavation datasets: <https://opencontext.org>
- Archaeology Data Service (UK): <https://archaeologydataservice.ac.uk>
- tDAR (US): <https://core.tdar.org>
- ARIADNE portal — federated European archaeology data: <https://portal.ariadne-infrastructure.eu>
- UNESCO World Heritage list (coordinates + official descriptions): <https://whc.unesco.org/en/list/>

**Dates**
- XRONOS — aggregated chronometric dates: <https://xronos.ch>
- p3k14c — global radiocarbon compilation published in *Scientific Data* (2022);
  the R package `rcarbon` builds summed probability distributions from it
- CARD 2.0 (Americas), RADON / RADON-B (Europe) — regional radiocarbon databases
- OxCal — the standard calibration and Bayesian sequence tool: <https://c14.arch.ox.ac.uk>

**Genetics and language**
- AADR (Allen Ancient DNA Resource, Reich Lab) — the standard ancient-genome dataset
- Glottolog and Grambank — language classification and structural features:
  <https://glottolog.org>
- D-PLACE — cultural and environmental data on societies: <https://d-place.org>

**Texts and objects**
- ORACC — annotated cuneiform corpora: <http://oracc.museum.upenn.edu>
- CDLI — Cuneiform Digital Library Initiative (search for the current host)
- Seshat Global History Databank — coded social complexity variables:
  <https://seshatdatabank.info> (note: its coding has itself been criticised —
  read the critiques alongside it)

**Comparative / spatial**
- ORBIS — model of Roman world travel time and cost: <https://orbis.stanford.edu>
- Natural Earth — base map geometry: <https://www.naturalearthdata.com>
- Copernicus and USGS EarthExplorer — free satellite imagery for landscape work

**Reading that will save you a year**
- David Wengrow & David Graeber, *The Dawn of Everything* (argumentative, but the
  best map of what the last 30 years of evidence did to the old story)
- David Anthony, *The Horse, the Wheel and Language* (how to argue diffusion properly)
- Ian Hodder on Çatalhöyük; Jonathan Kenoyer on the Indus; Kristian Kristiansen
  on Bronze Age networks
- *Antiquity*, *Journal of Archaeological Science*, and *PNAS* anthropology —
  and check every popular claim against them

## 7. Four projects that are actually doable from a laptop

1. **Rate of the Neolithic spread.** Take first-appearance calibrated dates for
   the founder-crop package across Southwest Asia and Europe, regress date on
   great-circle distance from the Levant. The classic answer is ~1 km/year. Where
   does the model break — and what is at those places?
2. **One contested claim, end to end.** Take the Sivagalai dates. Write down, in
   advance, what evidence would make you accept and what would make you reject.
   Then follow the publication trail. This teaches more than ten summaries.
3. **A summed probability distribution as a population proxy.** Pull one region's
   radiocarbon dates, build an SPD with `rcarbon`, and then read the critiques of
   SPDs as demography. Learning why a method is contested is the skill.
4. **Test a motif claim against the null.** Pick a "shared symbol" claim (Indus
   graffiti to South Indian megalithic graffiti is a good one). Count how many
   matches you would expect by chance given the sign inventories. Almost every
   such claim dies here — and knowing why is what separates this from YouTube.

---

*Rule of thumb for the whole project: the interesting finding is almost never
"they were all connected". It is "these two were connected, and here is the
physical object that proves it" — or "these two invented the same thing
independently, which is stranger and more interesting than contact."*
