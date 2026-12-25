// Blog post layout. A post source declares its metadata and holds the text:
// ```typst
// #import "@tola/source:0.0.0": tola-meta
// #tola-meta((title: "...", date: "2026-10-19", summary: "...", tags: ("a", "b")))
// ```
// `render-site` (lib.typ) renders it with `post(page, posts)`.

#import "@tola/address:0.0.0": asset-url, output-url, slugify
#import "@tola/collection:0.0.0": adjacent
#import "@tola/document:0.0.0": plain-text
#import "/templates/base.typ": captioned, doc-query, endnotes, figure-anchor
#import "@tola/site:0.0.0": site
#import "/config.typ": extras, social-image, toc-depth
#import "/templates/data.typ": doc-number, pad, series-parts, series-tone
#import "/templates/layout.typ" as layout: fmt-date, label, series-href
#import "/templates/agents.typ": source-output
#import "/templates/page.typ": html-document
#import "/templates/papers.typ": paper-abstract, paper-line, resolve-paper
#import "/templates/social.typ": post-card

// ============================================================================
// Document control block
// ============================================================================
// The NASA tech-report cover table under the post title: document number,
// date, GMT day-of-year and estimated reading time. The "Cite" button beside
// the number copies a citation (assets/scripts/copy.js).

/// "2026:292": year and day of year, as in mission logs.
#let gmt-day(d) = if d == none { none } else { str(d.year()) + ":" + pad(d.ordinal(), 3) }

/// The words of a whole post body, for `read-minutes`. Not @tola/document
/// `plain-text`, which is for titles and labels: it warns at every drawing,
/// formula or `context` that carries no text, and a post has many.
#let body-text(it) = {
  if type(it) == str { it } else if type(it) != content { "" } else if it.has("text") {
    if type(it.text) == str { it.text } else { body-text(it.text) }
  } else if it.has("children") { it.children.map(body-text).join() } else if it.has("body") {
    body-text(it.body)
  } else if it == [ ] { " " } else { "" }
}

/// A caption as plain text, for the figure list's hover title. A reference
/// reads as it renders ("Figure 3"); `plain-text` alone would drop it, as a
/// `ref` carries no text. A formula from utils/mitex.typ reads as its
/// source. Needs `context`.
#let caption-text(it) = {
  if type(it) != content { return plain-text(it) }
  if it.at("label", default: none) == <nasapunk-mitex> { return it.alt }
  if it.func() == ref {
    let target = doc-query(it.target)
    if target.len() == 0 { return plain-text(it) }
    let t = target.first()
    if t.at("numbering", default: none) == none { return plain-text(it) }
    let supplement = it.at("supplement", default: auto)
    if supplement == auto { supplement = t.supplement }
    let c = if t.func() == figure { t.counter } else { counter(t.func()) }
    let n = numbering(t.numbering, ..c.at(t.location()))
    return if supplement in (none, []) { plain-text(n) } else { plain-text(supplement) + " " + plain-text(n) }
  }
  if it.has("children") { return it.children.map(caption-text).sum(default: "") }
  if it.has("child") { return caption-text(it.child) }
  if it.func() != raw and it.has("body") and type(it.body) == content { return caption-text(it.body) }
  plain-text(it)
}

/// Minutes to read, as Hugo estimates it: ~500 units a minute in CJK-led
/// text (where English words are mostly embedded terms), else ~220 words.
#let read-minutes(body) = {
  let text = body-text(body)
  let cjk = text.matches(regex("\p{Han}|\p{Hiragana}|\p{Katakana}|\p{Hangul}")).len()
  let words = text.matches(regex("[\p{Latin}\p{N}_]+")).len()
  let minutes = if cjk > words { (cjk + words) / 500 } else { words / 220 + cjk / 500 }
  calc.max(1, calc.ceil(minutes))
}

#let doc-control(m, body, posts, output) = html.elem("dl", attrs: (class: "doc-control"), {
  // (label, value, Pagefind metadata key for search results)
  let doc = doc-number(posts, output)
  let cells = (
    (
      "Doc no.",
      if doc != none {
        html.elem("span", attrs: (data-pagefind-meta: "doc"), doc)
        // Hidden until copy.js wires it up.
        html.elem("button", attrs: (type: "button", class: "cite-copy", hidden: "", aria-label: "Copy citation"), "Cite")
      },
      none,
    ),
    ("Date", fmt-date(m.date), "date"),
    ..if m.updated != none { (("Revised", fmt-date(m.updated), none),) },
    ("GMT day", gmt-day(m.date), none),
    ("Est. read", str(read-minutes(body)) + " min", none),
  )
  for (key, value, meta) in cells {
    html.div(class: "doc-cell", {
      html.elem("dt", attrs: (class: "label"), key)
      let attrs = if meta != none { (data-pagefind-meta: meta) } else { (:) }
      html.elem("dd", attrs: attrs, if value != none { value } else { "—" })
    })
  }
})

#let post-nav(posts, output) = {
  // `posts` is newest first: the one before is newer, the one after older.
  let near = adjacent(posts, output, key: p => p.output)
  if near == none { return }
  let (newer, older) = (near.at("before", default: none), near.at("after", default: none))
  if older == none and newer == none { return }
  html.nav(class: "post-nav", {
    if older != none {
      html.a(class: "prev", href: older.permalink, { label[← Previous]; html.div(class: "post-nav-title", older.title) })
    }
    if newer != none {
      html.a(class: "next", href: newer.permalink, { label[Next →]; html.div(class: "post-nav-title", newer.title) })
    }
  })
}

// ============================================================================
// Paper
// ============================================================================

/// The paper the post is about (`paper` in tola-meta), under the control
/// block: title, authors, venue, and the abstract folded away.
#let paper-box(paper) = if paper != none {
  html.elem("section", attrs: (class: "subject-paper", aria-label: "Paper", data-pagefind-ignore: ""), {
    html.div(class: "subject-paper-head", {
      html.span(class: "label accent", "Subject paper")
      if paper.id != none { html.a(class: "label", href: "https://arxiv.org/pdf/" + paper.id, "PDF") }
    })
    html.div(class: "paper-title", if paper.url != none { html.a(href: paper.url, paper.title) } else { paper.title })
    let line = paper-line(paper)
    if line != none { html.div(class: "paper-meta", line) }
    paper-abstract(paper)
  })
}

// ============================================================================
// Series
// ============================================================================
// A post joins a series with `series: "Name"` (or `("Name",)`, as Hugo
// front matter writes it; only the first entry counts). Parts run in the
// order of data.typ `series-parts`: `part` numbers, then dates. The head
// links to the series on /series/.

/// "[DDIA 02] Chapter 2 ..." -> "Chapter 2 ...": the series box names the series.
#let part-title(p) = p.title.replace(regex("^\[[^\]]*\]\s*"), "")

#let series-box(name, posts, output) = {
  if name == none { return }
  let parts = series-parts(posts, name)
  let i = parts.position(p => p.output == output)
  if i == none or parts.len() < 2 { return }
  let (older, newer) = (if i > 0 { parts.at(i - 1) }, parts.at(i + 1, default: none))
  html.nav(class: "series", aria-label: "Series", style: series-tone(posts, name), {
    html.div(class: "series-head", {
      html.a(href: series-href(name), "Series / " + name)
      html.span("Part " + str(i + 1) + " of " + str(parts.len()))
    })
    // One segment per part, lit up to this one, as the head says in words.
    html.div(class: "series-track", aria-hidden: true, for j in range(parts.len()) {
      html.span(..if j <= i { (class: "is-lit") })
    })
    html.div(class: "series-nav", {
      if older != none { html.a(class: "prev", href: older.permalink, "← " + part-title(older)) } else { html.span() }
      if newer != none { html.a(class: "next", href: newer.permalink, part-title(newer) + " →") }
    })
    html.elem("details", attrs: (class: "series-all"), {
      html.elem("summary", attrs: (class: "label"), "All parts")
      html.ol(for (j, p) in parts.enumerate() {
        let n = pad(j + 1, 2)
        if j == i {
          html.li(class: "is-current", { html.span(class: "series-num", n); html.span(part-title(p)) })
        } else {
          html.li(html.a(href: p.permalink, { html.span(class: "series-num", n); html.span(part-title(p)) }))
        }
      })
    })
  })
}

// ============================================================================
// Table of contents
// ============================================================================
// Headings get `id = slug of their Typst <label>` when labelled (so CJK
// headings can carry readable English anchors), else `slug of their text`,
// the ASCII slug Tola 0.7 wrote so existing section links keep working. ToC
// links use the same slug. Headings whose slugs repeat get "-2", "-3", ...
// in document order.

/// Base slug of a heading: its `<label>` if labelled, else its plain text.
#let heading-slug(h) = {
  let lbl = h.at("label", default: none)
  let raw = if lbl != none { str(lbl) } else { plain-text(h.body) }
  // slugify rejects text with nothing left to slug, such as a lone symbol.
  if raw.match(regex("[\p{L}\p{N}]")) == none { "section" } else { slugify(raw, mode: "ascii") }
}

/// Fragment id for the `n`th heading with this slug.
#let with-suffix(slug, n) = if n <= 1 { slug } else { slug + "-" + str(n) }

/// Section number shared by headings and the ToC, for a heading of `level`
/// at `loc`. Level 1: "01", "02", ...; level 2: "1.1", "1.2", ...; level 3:
/// "1.1.1", ...; each restarting under its parent. A post without level-1
/// headings numbers from level 2: "1", "1.1", ... Needs `context`.
#let heading-num(level, loc) = {
  let counts = (0,) * 6
  // `before` is inclusive, so the count includes this heading.
  for x in doc-query(selector(heading).before(loc)) {
    let i = calc.min(x.level, 6) - 1
    counts.at(i) += 1
    for j in range(i + 1, 6) { counts.at(j) = 0 }
  }
  let n = counts.first()
  if level == 1 { if n < 10 { "0" } + str(n) } else {
    counts.slice(if n > 0 { 0 } else { 1 }, calc.min(level, 6)).map(str).join(".")
  }
}

#let heading-with-id(it, depth: toc-depth) = context {
  let slug = heading-slug(it)
  let n = doc-query(selector(heading).before(it.location())).filter(h => heading-slug(h) == slug).len()
  let tag = "h" + str(calc.min(it.level + 1, 6))
  let id = with-suffix(slug, n)
  html.elem(tag, attrs: (id: id), {
    // Kept out of search excerpts, where it would run into the title ("02Blocks").
    if it.level <= depth {
      html.elem("span", attrs: (class: "heading-num", data-pagefind-ignore: ""), heading-num(it.level, it.location()))
    }
    it.body
    // Revealed on hover; copy.js copies the section URL on click.
    html.elem("a", attrs: (class: "heading-anchor", href: "#" + id, aria-label: "Copy link to this section", data-pagefind-ignore: ""), "#")
  })
}

/// Floating on wide screens, a box above the text on narrow ones (see CSS).
/// The figures and tables with a caption are listed under the sections.
#let toc(depth: toc-depth) = context {
  let seen = (:)
  let entries = ()
  for h in doc-query(heading) {
    let slug = heading-slug(h)
    seen.insert(slug, seen.at(slug, default: 0) + 1)
    if h.outlined and h.level <= depth { entries.push((h, with-suffix(slug, seen.at(slug)))) }
  }
  if entries.len() < 2 { return }
  html.aside(class: "toc", html.nav(class: "toc-inner", aria-label: "Table of contents", {
    label("Contents", class: "accent")
    html.ol(class: "toc-list", for (h, id) in entries {
      html.li(class: "toc-l" + str(h.level), html.a(href: "#" + id, {
        html.span(class: "toc-num", heading-num(h.level, h.location()))
        // A hand-written footnote ref in a heading carries an id; the heading
        // keeps it, the ToC copy drops it.
        show html.elem.where(tag: "sup"): none
        // Links cannot nest: a symbol or a link in a heading is plain here.
        show link: it => it.body
        html.span(h.body)
      }))
    })
    let figures = doc-query(figure).filter(f => f.numbering != none and captioned(f))
    // Folded until clicked, so a long list doesn't push the sections aside.
    if figures.len() > 0 { html.elem("details", attrs: (class: "toc-sub"), {
      html.elem("summary", attrs: (class: "label accent"), {
        [Figures / tables]
        html.span(class: "toc-count", str(figures.len()))
      })
      // Captions run long: each entry keeps to one line, cut with an
      // ellipsis, and the whole caption shows on hover.
      html.ol(class: "toc-figures", for f in figures {
        html.li(html.a(href: "#" + figure-anchor(f), title: caption-text(f.caption.body), {
          let n = str(f.counter.at(f.location()).first())
          html.span(class: "toc-num", if f.kind == table { "T" } else { "F" } + n)
          // A footnote or link in a caption stays with the caption.
          show html.elem.where(tag: "sup"): none
          show link: it => it.body
          html.span(class: "toc-cap", f.caption.body)
        }))
      })
    }) }
  }))
}

// ============================================================================
// Referenced by
// ============================================================================
// Every link from a post's text to another post leaves a mark (`cite-mark`
// in base.typ): `xref`, `related` and plain links alike. A post lists the
// posts whose marks point at it, newest first; a note on an arXiv paper
// (`paper`) also lists the posts that cite the paper.

#let cited-by(posts, output) = context {
  let trim(s) = s.split("#").first().trim("/")
  let me = posts.find(p => p.output == output)
  if me == none { return }
  // The site is one Bundle: a bare `query` sees every page.
  let from = query(<nasapunk-cite>).map(m => m.value).filter(v => trim(v.to) == trim(me.permalink)).map(v => v.from)
  if me.paper != none and me.paper.id != none {
    from += query(<nasapunk-paper>).map(m => m.value).filter(v => v.id == me.paper.id).map(v => v.from)
  }
  let citing = posts.filter(p => p.output != output and p.output in from)
  if citing.len() == 0 { return }
  html.elem("section", attrs: (class: "cited-by", data-pagefind-ignore: ""), {
    label("Referenced by", class: "accent")
    html.ol(for p in citing {
      html.li(html.a(href: p.permalink, {
        html.div(class: "label accent", doc-number(posts, p.output))
        html.div(class: "cited-title", p.title)
        html.div(class: "label", fmt-date(p.date))
      }))
    })
  })
}

// ============================================================================
// Sharing
// ============================================================================

/// The post's preview image as an `(url:, alt:)` dictionary, `none`, or
/// `auto` for the site's: its own `image` field first, else the card drawn
/// for it when the `social-image` option is `auto`. Images need an origin.
#let post-image(m, output) = {
  if m.image != none {
    // Resolved even without an origin, so a missing file fails every build.
    if m.image.starts-with("/") { let _ = asset-url(m.image) }
    if site.url != none { (url: layout.image-url(m.image), alt: m.title) } else { none }
  } else if social-image == auto {
    if site.url != none { (url: output-url(layout.post-social-output(output), origin: site.origin), alt: m.title) } else { none }
  } else { auto }
}

/// Write one post. `page` is its `(source:, output:)` record; `posts` the
/// published post records, newest first.
#let post(page, posts) = {
  let m = page.source.meta
  let body = include page.source.file
  let article = (published: m.date, updated: m.updated, tags: m.tags)
  if m.image == none and social-image == auto {
    post-card(
      layout.post-social-output(page.output),
      title: m.title,
      summary: m.summary,
      doc: doc-number(posts, page.output),
      date: fmt-date(m.date),
      tags: m.tags,
    )
  }
  let image = post-image(m, page.output)
  html-document(page.output, m.title, description: m.summary, article: article, image: image, source: source-output(page), posts: posts, {
    show heading: heading-with-id.with(depth: m.toc-depth)
    // The data a citation is made from (copy.js).
    let cite = (data-author: layout.author, data-doc: doc-number(posts, page.output), data-date: fmt-date(m.date))
    let cite = cite.pairs().filter(((_, v)) => v != none).to-dict()
    layout.shell(html.elem("article", attrs: (class: "post", ..cite), {
      // Fixed reading-progress bar at the top of the viewport (reading.js).
      html.div(class: "read-progress", role: "presentation")
      html.header(class: "post-head", {
        html.elem("h1", attrs: (class: "post-title", data-pagefind-meta: "title"), m.title)
        if m.summary != none { html.p(class: "post-summary", m.summary) }
        layout.tag-list(m.tags)
        doc-control(m, body, posts, page.output)
        paper-box(resolve-paper(m.paper, m.title))
        series-box(if m.series != none { m.series.at(0, default: none) }, posts, page.output)
      })
      html.div(class: "post-body", {
        toc(depth: m.toc-depth)
        // Only the text is indexed for search (Pagefind); title, date and doc
        // number are tagged as result metadata where they are shown above. The
        // id selects the text for the RSS feed (feeds.typ).
        html.elem("div", attrs: (class: "prose", id: "post-content", data-pagefind-body: ""), { body; endnotes() })
      })
      cited-by(posts, page.output)
      post-nav(posts, page.output)
      // The `post-footer-extra` slot (`render-site`, lib.typ): comments and
      // the like.
      context {
        let footer-extra = extras.get().post-footer-extra
        if footer-extra == none { return }
        let extra = footer-extra((
          title: m.title,
          output: page.output,
          permalink: output-url(page.output),
          url: if site.url != none { output-url(page.output, origin: site.origin) },
          meta: m,
        ))
        if extra != none {
          html.elem("section", attrs: (class: "post-footer-extra", data-pagefind-ignore: ""), extra)
        }
      }
    }))
  })
}
