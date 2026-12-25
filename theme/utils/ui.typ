// In-article components: callouts, hints, folds, Q&A lists, terms, symbols, images,
// columns, cross-post links and source-plus-output demos.
// Import: #import "/utils/ui.typ": callout, hint, fold, qa, term, symbols, img, gallery, cols, xref, related, demo

#import "@tola/address:0.0.0": asset-url
#import "@tola/image:0.0.0": image-metadata, img as responsive-img
#import "@tola/site:0.0.0": project-path
#import "/templates/base.typ": cite-mark, doc-query, palette, term-slug
#import "/config.typ": content-width
#import "/templates/data.typ": left-out-index, left-out-note, post-index
#import "/templates/latex.typ": latex-key
#import "/templates/layout.typ": fmt-date, label, spans

/// Instrument-panel callout. Color is paired with a readable status label.
/// kind: note | info | warning | success | danger; title: optional content.
#let callout(body, kind: "note", title: auto) = {
  let styles = (
    note: (code: "01", title: [NOTE]),
    info: (code: "02", title: [INFO]),
    warning: (code: "03", title: [CAUTION / CHECK]),
    success: (code: "04", title: [VERIFIED / GO]),
    danger: (code: "05", title: [ALERT / NO-GO]),
  )
  assert(kind in styles, message: "Unknown callout kind: " + kind)
  let style = styles.at(kind)
  html.aside(class: "callout callout-" + kind, {
    html.div(class: "callout-head", {
      html.span(if title == auto { style.title } else { title })
      html.span[/#style.code]
    })
    html.div(class: "callout-body", body)
  })
}

// Registration target; drawn by Typst, embedded as SVG.
#let _target = html.frame(box(width: 30pt, height: 30pt)[
  #place(top + left, dx: 3pt, dy: 3pt, circle(width: 12pt, stroke: 1pt + palette.orange))
  #place(top + left, dy: 9pt, line(length: 23pt, stroke: 1pt + palette.orange))
  #place(top + left, dx: 9pt, line(end: (0pt, 22pt), stroke: 1pt + palette.orange))
  #place(top + left, dx: 9pt, dy: 23pt, line(
    end: (0pt, 7pt),
    stroke: (paint: palette.muted, thickness: .6pt, dash: "dashed"),
  ))
  #place(top + left, dx: 9pt, dy: 30pt, line(length: 15pt, stroke: .6pt + palette.muted))
])

/// Open engineering annotation: a registration target and leader, not a panel.
#let hint(body) = html.aside(class: "hint", {
  html.div(class: "hint-rule", role: "presentation", spans(4))
  html.div(class: "hint-main", {
    html.div(class: "hint-mark", _target)
    html.div(class: "hint-body", body)
  })
  html.div(class: "hint-rule hint-rule-bottom", role: "presentation", spans(4))
})

/// A panel folded shut under its title, for an answer, a long listing or a
/// detail most readers skip: `#fold(title: [Show the answer])[...]`.
/// `open: true` starts it unfolded.
#let fold(body, title: [Details], open: false) = html.elem(
  "details",
  attrs: (class: "fold") + if open { (open: "") } else { (:) },
  {
    html.elem("summary", title)
    html.div(class: "fold-body", body)
  },
)

/// One question and its answer, the answer folded shut under the question:
/// `#qa[Is the cache cold?][Yes: the first read misses.]`.
/// Blocks on a page are tagged Q01, Q02, ... in order, and blocks that
/// follow each other read as one list.
/// - `open`: `true` starts the answer unfolded.
/// - `tag`: the tag before the question; `auto` numbers it.
#let _qa-count = counter("nasapunk-qa")
#let qa(question, answer, open: false, tag: auto) = {
  _qa-count.step()
  let pad(i) = if i < 10 { "0" + str(i) } else { str(i) }
  html.elem("details", attrs: (class: "qa") + if open { (open: "") } else { (:) }, {
    html.elem("summary", attrs: (class: "qa-q"), {
      html.span(class: "qa-tag", if tag == auto { context "Q" + pad(_qa-count.get().first()) } else { tag })
      html.span(class: "qa-text", question)
    })
    html.div(class: "qa-a", answer)
  })
}

// ============================================================================
// Images
// ============================================================================
// Typst's `image()` inlines the file as base64 in HTML export. These helpers
// emit an <img> the browser fetches and caches instead. Paths are
// site-absolute, e.g. "/assets/images/x.png": the file at that path in the
// site, published at the same URL by the site's [assets].
//
// A raster file goes through @tola/image: the build derives WebP copies at
// a few widths (never past the source's own) under /_tola/images/, and the
// <img> carries `srcset`, `sizes` and the pixel `width` / `height`, so the
// page reserves the space before the image loads. A PNG becomes lossless
// WebP, so screenshots stay crisp; a JPEG, WebP at quality 75. SVG and GIF
// (which may be animated) are linked as they are, through `asset-url`,
// which fails the build when no [assets] declaration publishes the file.
// Any other URL is used as given.

#let _widths = (480, 760, 1140, 1520)
#let _narrow = content-width + 2 * 16 // below this the column spans the window

/// The `sizes` value for an image that fills `share` of the column, or
/// `px` CSS pixels, or the column plus its bleed.
#let _sizes(share: 1, px: none, bleed: false) = {
  let wide = if px != none { "min(" + str(px) + "px, 100vw)" } else if bleed { str(content-width + 160) + "px" } else {
    str(calc.round(content-width * share)) + "px"
  }
  if px != none { wide } else {
    "(max-width: " + str(_narrow) + "px) " + str(calc.round(100 * share, digits: 2)) + "vw, " + wide
  }
}

/// `sizes` for `img`'s `width` ("60%", "320px") and `bleed`.
#let _img-sizes(width, bleed) = {
  if bleed { return _sizes(bleed: true) }
  if width == none { return _sizes() }
  if width.ends-with("%") { return _sizes(share: float(width.trim("%")) / 100) }
  if width.ends-with("px") { return _sizes(px: float(width.trim("px"))) }
  _sizes()
}

#let _img-tag(src, alt, sizes) = {
  let local = src.starts-with("/")
  let ext = lower(src.split(".").last())
  if local and ext not in ("svg", "gif") {
    // The theme is a package: a bare "/…" would name a file in it.
    let file = project-path(src.trim("/", at: start))
    let meta = image-metadata(file)
    let widths = _widths.filter(w => w < meta.width) + (calc.min(meta.width, _widths.last()),)
    responsive-img(file, alt: alt, widths: widths.dedup(), sizes: sizes, quality: if meta.is-lossy { 75 } else { none })
  } else {
    let url = if local { asset-url(src) } else { src }
    html.elem("img", attrs: (src: url, alt: alt, loading: "lazy", decoding: "async"))
  }
}

// Both are native figures of kind image, numbered with the page's other
// figures; `numbering: none` leaves one out. A label after one makes it a
// target for `@label`, e.g. `#img(...) <fig-telemetry>`. The class (and
// width) sit on a wrapper inside the <figure>; the stylesheet reaches the
// figure through `:has()`.
#let _figure(caption, numbering, body) = figure(
  kind: image,
  ..if caption != none { (caption: caption) },
  ..if numbering != auto { (numbering: numbering) },
  body,
)

/// Single image with optional caption.
/// - `width`: CSS width of the figure, e.g. "60%" or "320px"; none = full column.
/// - `bleed`: let the figure extend past the text column on wide screens.
/// - `numbering`: `none` leaves the figure unnumbered.
#let img(src, alt: "", caption: none, width: none, bleed: false, numbering: auto) = {
  let attrs = (class: if bleed { "img img-bleed" } else { "img" })
  if width != none { attrs.insert("style", "width: " + width) }
  _figure(caption, numbering, html.div(..attrs, _img-tag(src, alt, _img-sizes(width, bleed))))
}

/// Images side by side; each item is a src string or (src, caption).
#let gallery(columns: 2, caption: none, numbering: auto, ..items) = _figure(
  caption,
  numbering,
  html.div(class: "gallery", style: "--cols: " + str(columns), for item in items.pos() {
    let (src, sub) = if type(item) == array { item } else { (item, none) }
    html.div(class: "gallery-item", {
      _img-tag(src, if sub != none { sub } else { "" }, _sizes(share: 1 / columns))
      if sub != none { label(sub) }
    })
  }),
)

/// Blocks side by side, such as versions of the same code; stacked on narrow
/// screens: `#cols(labels: ([Before], [After]))[...][...]`.
/// - `labels`: one label per block, shown above it; `none` leaves them out.
/// - `columns`: blocks per row; `auto` puts every block in one row.
#let cols(labels: none, columns: auto, ..items) = {
  let bodies = items.pos()
  let labels = if labels == none or type(labels) == array { labels } else { (labels,) }
  if labels != none {
    assert(
      labels.len() == bodies.len(),
      message: "cols: " + str(labels.len()) + " labels for " + str(bodies.len()) + " blocks",
    )
  }
  let n = if columns == auto { bodies.len() } else { columns }
  html.div(class: "cols", style: "--cols: " + str(n), for (i, body) in bodies.enumerate() {
    html.div(class: "cols-item", {
      if labels != none and labels.at(i) != none { label(labels.at(i)) }
      body
    })
  })
}

// ============================================================================
// Terms
// ============================================================================

/// A term the reader may not know, explained where it is first used:
/// `#term("InfiniBand")[A network standard ...]`. The term links to its
/// definition under "Terms" after the text (`endnotes` in base.typ), which
/// assets/scripts/footnotes.js previews on hover. Later uses leave the
/// definition out, `#term("InfiniBand")`, and link to the same entry.
/// - `image`: a site-absolute picture shown above the definition.
/// - `credit`: its attribution, as licences such as CC BY ask.
#let term(name, image: none, alt: "", credit: none, ..definition) = {
  let slug = term-slug(name)
  let body = definition.pos().at(0, default: none)
  if body == none {
    assert(image == none, message: "term \"" + name + "\": an image needs a definition")
    context {
      let defined = doc-query(<nasapunk-term>).any(it => term-slug(it.value.name) == slug)
      assert(defined, message: "term \"" + name + "\" has no definition on this page")
      html.a(class: "term-ref", href: "#term-" + slug, name)
    }
  } else {
    if image != none { body = { html.div(class: "term-img", _img-tag(image, alt, _sizes(px: 336))); body } }
    [#metadata((name: name, body: body, credit: credit))<nasapunk-term>]
    html.a(class: "term-ref", id: "termref-" + slug, href: "#term-" + slug, name)
  }
}

// ============================================================================
// Symbols
// ============================================================================

/// What the symbols of the page's formulas mean, each a formula and its
/// meaning: `#symbols(($eta$, [Learning rate]), ($W_t$, [Weights at step
/// $t$]))`. Write it anywhere in the page; it shows nothing there. Every
/// formula of the page that uses one of the symbols then explains it on
/// hover (`mark-symbols` in templates/symbols.typ), and all are listed under
/// "Symbols" after the text (`endnotes` in base.typ).
#let symbols(..entries) = {
  let usage = "symbols: write each symbol as a pair, a formula and its meaning, such as `($eta$, [Learning rate])`"
  assert(entries.named().len() == 0, message: usage)
  for entry in entries.pos() {
    assert(type(entry) == array and entry.len() == 2, message: usage)
    let (formula, meaning) = entry
    assert(type(formula) == content and formula.func() == math.equation, message: usage)
    context [#metadata((key: latex-key(formula.body), formula: formula, meaning: meaning))<nasapunk-symbol>]
  }
}

// ============================================================================
// Cross-post links
// ============================================================================

#let _trim(s) = s.trim("/")

/// Find a published post by permalink ("/posts/tools/foo/") or by the last
/// segment of its permalink ("foo"), which survives moving the post to
/// another folder. A post the `recent-posts` option leaves out is found
/// too, marked `left-out: true`. Needs `context`: the post list
/// comes from `post-index` and `left-out-index`.
#let _find-post(target) = {
  let key = _trim(target)
  let posts = post-index.get() + left-out-index.get().map(p => p + (left-out: true))
  let hits = posts.filter(p => _trim(p.permalink) == key)
  if hits.len() == 0 { hits = posts.filter(p => _trim(p.permalink).split("/").last() == key) }
  assert(hits.len() > 0, message: "xref: no post at `" + target + "`")
  assert(hits.len() == 1, message: "xref: `" + target + "` names " + str(hits.len()) + " posts; use its permalink")
  hits.first()
}

/// Inline link to another post; the text defaults to the post title. A post
/// left out of this build shows as plain text.
#let xref(target, body: auto) = context {
  let p = _find-post(target)
  let text = if body == auto { p.title } else { body }
  if p.at("left-out", default: false) {
    html.span(class: "draft-link", title: left-out-note, text)
  } else {
    link(p.permalink, text)
  }
}

/// "See also" cards linking to other posts. The card of a post left out of
/// this build is not a link.
#let related(..targets, title: [See also]) = html.aside(class: "related", context {
  label(title, class: "accent")
  html.div(class: "related-grid", for t in targets.pos() {
    let p = _find-post(t)
    let card = {
      label(fmt-date(p.date))
      html.div(class: "related-title", p.title)
      if p.at("summary", default: none) != none { html.div(class: "related-summary", p.summary) }
    }
    if p.at("left-out", default: false) {
      html.div(class: "related-card draft-link", title: left-out-note, card)
    } else {
      cite-mark(p.permalink)
      html.a(class: "related-card", href: p.permalink, card)
    }
  })
})

// ============================================================================
// Demos
// ============================================================================

/// Typst source, then what it renders. `src` is a raw block (or a string);
/// the code block shows it as written and the panel under it is the same
/// text evaluated, so the two cannot drift apart. `#import` lines are shown
/// but not run (evaluated code cannot read files): pass the names they bring
/// in through `scope`, e.g. `#let demo = demo.with(scope: (callout: callout))`.
/// `fold: true` puts the output first and folds the source away under it,
/// for drawings whose code is too long to read before the picture.
#let demo(src, scope: (:), fold: false) = {
  let text = if type(src) == str { src } else { src.text }
  let code = text.split("\n").filter(l => not l.trim().starts-with("#import")).join("\n")
  let shown = raw(text, lang: "typst", block: true)
  let out = eval(code, mode: "markup", scope: scope)
  if fold {
    html.div(class: "demo demo-fold", {
      html.div(class: "demo-body", out)
      html.elem("details", attrs: (class: "demo-src"), {
        html.elem("summary", attrs: (data-pagefind-ignore: ""), [Typst source])
        shown
      })
    })
  } else {
    html.div(class: "demo", {
      shown
      html.div(class: "demo-out", {
        html.elem("div", attrs: (class: "demo-label", data-pagefind-ignore: ""), [Renders as])
        html.div(class: "demo-body", out)
      })
    })
  }
}
