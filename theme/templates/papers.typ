// The papers a site is about: those its posts are notes on (the `paper`
// field of `tola-meta`) and the arXiv papers its posts link to (the `arxiv`
// option). Posts, the "References" list and /reading/ (pages.typ) show them.
// Import: #import "/templates/papers.typ": arxiv-id, paper-field, resolve-paper, paper-slug, paper-authors, paper-line, paper-abstract, papers-listed

#import "@tola/schema:0.0.0": nullable, one-or-many, optional, schema, union
#import "/config.typ": arxiv-papers

// ============================================================================
// arXiv ids
// ============================================================================

#let _id = "(\\d{4}\\.\\d{4,5}|[a-z-]+(?:\\.[A-Z]{2})?/\\d{7})"

/// A link to an arXiv abstract, PDF or HTML page; the id is the first
/// capture, without its version. Kept in step with `ID` in scripts/arxiv.nu.
#let arxiv-pattern = regex("^https?://(?:www\\.|export\\.)?arxiv\\.org/(?:abs|pdf|html)/" + _id + "(?:v\\d+)?(?:\\.pdf)?/?(?:[?#].*)?$")

/// The id of the paper `dest` links to, if the `arxiv` hook has fetched it.
#let arxiv-id(dest) = {
  if arxiv-papers == none or type(dest) != str { return none }
  let m = dest.match(arxiv-pattern)
  if m != none and m.captures.first() in arxiv-papers { m.captures.first() }
}

/// The id in "2401.09670", "arXiv:2401.09670v2" or an arXiv address.
#let _parse-id(value) = {
  let m = value.match(regex("^(?:(?i:arxiv):\\s*)?" + _id + "(?:v\\d+)?$"))
  if m == none { m = value.match(arxiv-pattern) }
  assert(m != none, message: "paper: \"" + value + "\" is not an arXiv id, such as \"2401.09670\"; for a paper that is not on arXiv, write `paper: (title: \"...\", authors: (\"...\",), year: 2024, venue: \"...\", url: \"...\")`")
  m.captures.first()
}

// ============================================================================
// Records
// ============================================================================

/// What `paper` in `tola-meta` accepts: an arXiv id, or a dictionary. With an
/// `arxiv` id the rest is optional and replaces what arXiv says.
#let paper-field = union(str, schema((
  arxiv: optional(nullable(str), default: none),
  title: optional(nullable(str), default: none),
  authors: optional(one-or-many(str), default: ()),
  year: optional(nullable(int), default: none),
  // Where it appeared, e.g. "OSDI 2024".
  venue: optional(nullable(str), default: none),
  url: optional(nullable(str), default: none),
)))

/// The arXiv paper `id` as a record: `(id:, title:, authors:, year:, date:,
/// venue:, url:, abstract:)`. A paper the hook has not fetched has an id and
/// an address only.
#let arxiv-paper(id) = {
  let known = if arxiv-papers != none { arxiv-papers.at(id, default: none) }
  let record = (id: id, title: none, authors: (), year: none, date: "", venue: none, url: "https://arxiv.org/abs/" + id, abstract: "")
  if known == none { return record }
  record + (
    title: known.title,
    authors: known.authors,
    year: int(known.published.slice(0, 4)),
    date: known.published,
    abstract: known.abstract,
  )
}

/// A post's `paper` field as a record like `arxiv-paper`'s, or `none`. The
/// title defaults to the post's own.
#let resolve-paper(field, post-title) = {
  if field == none { return none }
  let own = if type(field) == str { (arxiv: field) } else { field }
  let id = own.at("arxiv", default: none)
  let record = if id != none { arxiv-paper(_parse-id(id)) } else {
    (id: none, title: none, authors: (), year: none, date: "", venue: none, url: none, abstract: "")
  }
  for key in ("title", "authors", "year", "venue", "url") {
    let value = own.at(key, default: none)
    if value not in (none, ()) { record.insert(key, value) }
  }
  if record.title == none { record.title = post-title }
  record
}

/// What tells one paper from another: its arXiv id, else its title.
#let paper-key(p) = if p.id != none { p.id } else { lower(p.title).replace(regex("[^\\p{L}\\p{N}]+"), "-").trim("-") }

/// Slug of a paper: its entry in a list has the id "paper-" + slug, and the
/// first link to it "paperref-" + slug. Old-style ids hold a slash.
#let paper-slug(key) = key.replace("/", "-")

// ============================================================================
// Text
// ============================================================================

/// "A, B, C" for up to four authors, else "A, B, C et al.".
#let paper-authors(names) = if names.len() <= 4 { names.join(", ") } else { names.slice(0, 3).join(", ") + " et al." }

/// "A, B, C et al. · OSDI 2024 · arXiv:2401.09670". The year is left out
/// after a venue that names it.
#let paper-line(p) = (
  if p.authors.len() > 0 { paper-authors(p.authors) },
  p.venue,
  if p.year != none and (p.venue == none or str(p.year) not in p.venue) { str(p.year) },
  if p.id != none { "arXiv:" + p.id },
).filter(part => part != none).join(" · ")

/// The abstract folded under its name; nothing without one. Kept out of
/// search: abstracts would match queries the post itself is not about.
#let paper-abstract(p) = if p.abstract != "" {
  html.elem("details", attrs: (class: "paper-abstract", data-pagefind-ignore: ""), {
    html.elem("summary", "Abstract")
    html.p(p.abstract)
  })
}

/// Whether the site lists its papers on /reading/: some post is a note on
/// one, or the `arxiv` option is on. Set by `render-site` (lib.typ), for the
/// navigation; read in `context`.
#let papers-listed = state("nasapunk-papers-listed", false)
#let lists-papers(posts) = arxiv-papers != none or posts.any(p => p.paper != none)
