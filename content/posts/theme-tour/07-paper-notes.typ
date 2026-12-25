#import "@tola/address:0.0.0": output-url
#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": xref

#tola-meta((
  title: "[Tour 07] Notes on a Paper",
  date: "2026-12-01",
  summary: "A post about a paper names it once: the post shows its title, authors and venue, and the Reading page lists it.",
  tags: ("example", "series", "papers"),
  series: "Theme Tour",
  paper: (
    arxiv: "1706.03762",
    title: "Attention Is All You Need",
    authors: (
      "Ashish Vaswani", "Noam Shazeer", "Niki Parmar", "Jakob Uszkoreit",
      "Llion Jones", "Aidan N. Gomez", "Łukasz Kaiser", "Illia Polosukhin",
    ),
    year: 2017,
    venue: "NeurIPS 2017",
  ),
))

The box above comes from the `paper` field of `tola-meta`. With the `arxiv`
option on, the id is enough: the theme's `arxiv` hook fetches the title,
authors, year and abstract.

```typst
#tola-meta((
  title: "Notes on Attention Is All You Need",
  date: "2026-12-01",
  paper: "1706.03762",
))
```

= Venues and other papers

arXiv does not say where a paper appeared. Give it beside the id; any other
field given here replaces what arXiv says:

```typst
paper: (arxiv: "1706.03762", venue: "NeurIPS 2017"),
```

A paper that is not on arXiv is described in full. The title defaults to the
post's own, and every field is optional:

```typst
paper: (
  title: "MapReduce: Simplified Data Processing on Large Clusters",
  authors: ("Jeffrey Dean", "Sanjay Ghemawat"),
  venue: "OSDI 2004",
  url: "https://www.usenix.org/legacy/events/osdi04/tech/dean.html",
),
```

= The Reading page

#link(output-url("reading/index.html"))[Reading] lists every paper the posts are about, by year,
with the notes on each. With the `arxiv` option on it also lists the papers
the posts link to, and which posts cite them. The page and its link in the
header appear once a site has a paper to list.

A post that cites a paper the site has notes on leads to them: the preview of
the citation names the notes, and the notes list the post under "Referenced
by". Links between posts preview the same way; try #xref("05-math").
