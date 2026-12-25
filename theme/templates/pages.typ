// Pages built from the post list rather than written as sources: home,
// archive, tags, series, papers, search and the 404 page. `render-site` (lib.typ) emits each one.
// Import: #import "/templates/pages.typ" as pages

#import "@tola/address:0.0.0": output-url
#import "@tola/site:0.0.0": site
#import "/config.typ": posts-per-page
#import "/templates/base.typ": post-ref
#import "/templates/data.typ": series-parts, series-tone
#import "/templates/layout.typ" as layout
#import "/templates/page.typ": page
#import "/templates/papers.typ": arxiv-paper, paper-abstract, paper-key, paper-line, paper-slug
#import "/templates/post.typ": doc-number, pad, part-title
#import "/templates/util.typ": theme-asset

/// The home page's n-th page (from 1): index.html, then page/n/index.html.
#let home-output(n) = if n == 1 { "index.html" } else { "page/" + str(n) + "/index.html" }

/// Previous / next links and "Page n / count" under a home page's list.
#let pager(n, count) = if count > 1 {
  html.nav(class: "pager", aria-label: "Pages", {
    if n > 1 { html.a(class: "label prev", href: output-url(home-output(n - 1)), "← Previous") }
    layout.label("Page " + str(n) + " / " + str(count), class: "pager-count")
    if n < count { html.a(class: "label next", href: output-url(home-output(n + 1)), "Next →") }
  })
}

/// Four-cell summary under a listing's title, styled as the post's document
/// control block: (label, value) pairs.
#let index-stats(cells, class: "index-stats") = html.elem("dl", attrs: (class: "doc-control " + class), for (key, value) in cells {
  html.div(class: "doc-cell", {
    html.elem("dt", attrs: (class: "label"), key)
    html.elem("dd", value)
  })
})

/// Tallest bar, in segments, of the home page's activity strip.
#let activity-steps = 4

/// Mission status under the home page's hero: the latest document, the
/// count, the latest date, and posts per month over the twelve months up to
/// the latest post (so the strip does not go stale between builds).
#let home-status(posts) = if posts.len() > 0 {
  let latest = posts.at(0)
  let month-index(p) = { let d = layout.fmt-date(p.date); int(d.slice(0, 4)) * 12 + int(d.slice(5, 7)) - 1 }
  let last = month-index(latest)
  let counts = range(last - 11, last + 1).map(m => posts.filter(p => month-index(p) == m).len())
  let peak = calc.max(1, ..counts)
  index-stats(class: "home-status", (
    ("Latest doc", html.a(href: latest.permalink, doc-number(posts, latest.output))),
    ("Entries", pad(posts.len(), 3)),
    ("Latest entry", layout.fmt-date(latest.date)),
    ("Activity / 12 mo", html.span(class: "spark", role: "img", aria-label: str(counts.sum()) + " posts in the last 12 months", for n in counts {
      let steps = if n == 0 { 0 } else { calc.max(1, calc.round(n / peak * activity-steps)) }
      html.span(style: "--steps: " + str(steps))
    })),
  ))
}

/// The series a post belongs to and its place there, "AI Infra 5/7", for the
/// home page's list. As in the post itself, a series of one part is not named.
#let series-note(posts, p) = if p.series != none {
  let parts = series-parts(posts, p.series)
  if parts.len() < 2 { return }
  let n = parts.position(q => q.output == p.output) + 1
  " "
  html.span(class: "entry-series", style: series-tone(posts, p.series), p.series + " " + str(n) + "/" + str(parts.len()))
}

/// The home page and its following pages, `posts-per-page` posts each
/// (an option), by `weight`.
/// The sort is stable, so equal weights stay newest first; other listings
/// and the feed keep date order. The hero is on the first page only.
#let home(posts) = {
  let listed = posts.sorted(key: p => p.weight)
  let count = calc.max(1, calc.ceil(listed.len() / posts-per-page))
  for n in range(1, count + 1) {
    let first = (n - 1) * posts-per-page
    page(home-output(n), if n > 1 { "Page " + str(n) }, posts: posts, {
      if n == 1 { layout.hero(subtitle: site.description); home-status(posts) }
      html.div(class: "section-label", layout.label(class: "accent")[Recent posts])
      layout.post-list(listed.slice(first, calc.min(listed.len(), first + posts-per-page)), start: listed.len() - first, note: p => series-note(posts, p))
      pager(n, count)
    })
  }
}

/// Segments in the tallest bar of the archive's density chart.
#let density-steps = 8

/// The archive as a flight log: a summary, a posts-per-month density chart
/// (one row per year), then the years, numbered in mission time from the
/// first post's year (T+00). Pointing at a month of the chart reads out its
/// posts under the chart, and a click lands on them in the year's list.
#let archive(posts) = page("archive/index.html", "Archive", posts: posts, {
  let years = layout.posts-by-year(posts)
  let month-of(p) = int(layout.fmt-date(p.date).slice(5, 7))
  let by-month = years.map(((year, items)) => range(1, 13).map(m => items.filter(p => month-of(p) == m)))
  let counts = by-month.map(months => months.map(ps => ps.len()))
  let peak = calc.max(1, ..counts.flatten())
  let month-id(year, m) = "m" + year + "-" + pad(m, 2)
  let posts-word(n) = str(n) + if n == 1 { " post" } else { " posts" }
  let first-year = int(years.at(-1, default: ("0", ())).at(0))
  let mission-time(year) = "T+" + pad(int(year) - first-year, 2)
  layout.page-head("Archive", sub: "All posts")
  index-stats((
    ("Entries", str(posts.len())),
    ("Span", if years.len() > 0 { years.at(-1).at(0) + "–" + years.at(0).at(0) } else { "—" }),
    ("First entry", if posts.len() > 0 { layout.fmt-date(posts.at(-1).date) } else { "—" }),
    ("Latest entry", if posts.len() > 0 { layout.fmt-date(posts.at(0).date) } else { "—" }),
  ))
  html.div(class: "section-label", id: "log", layout.label(class: "accent")[Density / posts per month])
  html.div(class: "density has-readout", {
    for ((year, items), months) in years.zip(by-month) {
      html.div(class: "density-row", {
        html.a(class: "density-year", href: "#y" + year, year)
        html.span(class: "density-bars", for (m, ps) in months.enumerate() {
          let n = ps.len()
          let steps = if n == 0 { 0 } else { calc.max(1, calc.round(n / peak * density-steps)) }
          let style = "--steps: " + str(steps)
          if n == 0 {
            html.span(class: "density-bar", style: style)
          } else {
            let label = year + "-" + pad(m + 1, 2) + " / " + posts-word(n)
            html.a(class: "density-bar", style: style, href: "#" + month-id(year, m + 1), aria-label: label, {
              html.span(class: "readout", { html.span(class: "accent", label); " " + ps.map(p => p.title).join(" / ") })
            })
          }
        })
        html.span(class: "density-count", str(items.len()))
      })
    }
    html.div(class: "density-row density-axis", role: "presentation", {
      html.span()
      html.span(class: "density-bars", for m in "JFMAMJJASOND".clusters() { html.span(m) })
      html.span()
    })
    html.div(class: "readout-idle", "Point at a month to read its log")
  })
  for (year, items) in years {
    html.section(class: "index-section", {
      layout.index-heading(year, items.len(), id: "y" + year, code: mission-time(year), back: "#log")
      // The newest post of each month anchors the chart's link to it.
      let first-of-month(p, i) = if i == 0 or month-of(items.at(i - 1)) != month-of(p) { month-id(year, month-of(p)) }
      layout.index-rows(items, date-format: d => layout.fmt-date(d).slice(5), code: p => doc-number(posts, p.output), id: first-of-month)
    })
  }
})

/// The most tags with a single post the tag directory lists in the open;
/// more than that fold away under the others.
#let max-single-tags = 9

/// Tags as a telemetry channel index: a traffic summary, a directory with a
/// level meter per tag (scaled to the busiest one; a long tail of tags with
/// one post is folded, `max-single-tags`), then one section per tag, its
/// posts listed with their document numbers. Pointing at a channel dims the
/// others and reads it out under the directory.
#let tags(posts) = page("tags/index.html", "Tags", posts: posts, {
  let groups = layout.posts-by-tag(posts)
  let channel(i) = "CH-" + pad(i + 1, 2)
  let peak = groups.at(0, default: (none, ())).at(1).len()
  layout.page-head("Tags", sub: "Channel index")
  index-stats((
    ("Channels", str(groups.len())),
    ("Links", str(groups.map(((t, ps)) => ps.len()).sum(default: 0))),
    ("Posts", str(posts.len())),
    ("Peak", if peak > 0 { groups.at(0).at(0) } else { "—" }),
  ))
  html.div(class: "section-label", id: "channels", layout.label(class: "accent")[Directory / by traffic])
  html.div(class: "channel-board has-readout", {
    let grid(entries) = html.ol(class: "channel-grid", for (i, (tag, items)) in entries {
      let level = str(calc.round(items.len() / peak * 100, digits: 1)) + "%"
      let n = items.len()
      html.li(html.a(class: "channel", href: layout.tag-href(tag), style: "--level: " + level, {
        html.span(class: "channel-code", channel(i))
        html.span(class: "channel-name", tag)
        html.span(class: "channel-count", str(n))
        html.span(class: "readout", {
          html.span(class: "accent", channel(i) + " / " + tag + " / " + str(n) + if n == 1 { " post" } else { " posts" })
          " Latest: " + items.at(0).title
        })
      }))
    })
    // `groups` runs by post count, so the tags with one post come last.
    let entries = groups.enumerate()
    let shared = entries.filter(((i, (tag, items))) => items.len() > 1)
    let single = entries.slice(shared.len())
    if shared.len() > 0 and single.len() > max-single-tags {
      grid(shared)
      html.elem("details", attrs: (class: "channel-fold"), {
        html.elem("summary", attrs: (class: "label accent"), {
          [Single-post channels]
          html.span(class: "channel-fold-count", str(single.len()))
        })
        grid(single)
      })
    } else { grid(entries) }
    html.div(class: "readout-idle", "Point at a channel to read it")
  })
  for (i, (tag, items)) in groups.enumerate() {
    html.section(class: "index-section", {
      layout.index-heading(tag, items.len(), id: layout.tag-slug(tag), code: channel(i), back: "#channels")
      layout.index-rows(items, code: p => doc-number(posts, p.output))
    })
  }
})

/// Series as a mission manifest: a summary, a directory with one card per
/// program, then one section per series, its parts in order (data.typ
/// `series-parts`). The program flown most recently comes first. A card's
/// track has one segment per part: pointing at one reads out the part on the
/// card's last line, and a click opens it. Card and section carry the
/// series' colour (data.typ `series-tone`).
#let series(posts) = page("series/index.html", "Series", posts: posts, {
  let programs = posts
    .map(p => p.series)
    .filter(s => s != none)
    .dedup()
    .map(name => {
      let parts = series-parts(posts, name)
      (name: name, parts: parts, dates: parts.map(p => p.date).sorted())
    })
    .sorted(key: s => s.dates.last())
    .rev()
  let code(i) = "PRG-" + pad(i + 1, 2)
  let staged = programs.map(s => s.parts.len()).sum(default: 0)
  let longest = programs.sorted(key: s => s.parts.len()).at(-1, default: none)
  let month(d) = layout.fmt-date(d).slice(0, 7)
  layout.page-head("Series", sub: "Mission programs")
  index-stats((
    ("Programs", str(programs.len())),
    ("Stages", str(staged)),
    ("Coverage", str(staged) + " / " + str(posts.len()) + " posts"),
    ("Longest", if longest != none { longest.name } else { "—" }),
  ))
  html.div(class: "section-label", id: "programs", layout.label(class: "accent")[Directory / by last flight])
  if programs.len() == 0 {
    html.p(class: "index-empty", "No series yet: posts that share a series name are listed here.")
  }
  html.ol(class: "program-grid", for (i, s) in programs.enumerate() {
    let n = s.parts.len()
    // Children are blocks or all inline: Typst wraps a lone inline element
    // beside a block in <p>.
    html.li(html.div(class: "program has-readout", style: series-tone(posts, s.name), {
      html.div(class: "program-head", {
        html.span(class: "program-code", code(i))
        html.span(class: "program-count", str(n) + if n == 1 { " stage" } else { " stages" })
      })
      html.div(class: "program-name", html.a(href: "#" + layout.tag-slug(s.name), s.name))
      html.div(class: "program-track", for (j, p) in s.parts.enumerate() {
        let stage = "Stage " + pad(j + 1, 2)
        html.a(href: p.permalink, aria-label: stage + ": " + part-title(p), {
          html.span(class: "readout", { html.span(class: "accent", stage); " " + part-title(p) })
        })
      })
      html.div(class: "program-foot readout-idle", {
        html.span({
          let (first, last) = (month(s.dates.first()), month(s.dates.last()))
          if first == last { first } else { first + " → " + last }
        })
        html.a(href: s.parts.first().permalink, "Start →")
      })
    }))
  })
  for (i, s) in programs.enumerate() {
    html.section(class: "index-section is-series", style: series-tone(posts, s.name), {
      layout.index-heading(s.name, s.parts.len(), id: layout.tag-slug(s.name), code: code(i), back: "#programs")
      html.ol(class: "index-list has-code", for (j, p) in s.parts.enumerate() {
        html.li(html.a(href: p.permalink, {
          layout.label("Stage " + pad(j + 1, 2))
          html.div(class: "index-title", part-title(p))
          layout.label(layout.fmt-date(p.date), class: "index-code")
        }))
      })
    })
  }
})

/// The papers the posts are about (`paper` in tola-meta) or link to on arXiv
/// (the `arxiv` option), by the year they came out, newest first, each with
/// the posts that are notes on it and those that cite it. Named "Reading":
/// "Papers" in the header of a personal site means the author's own.
#let papers(posts) = page("reading/index.html", "Reading", posts: posts, {
  layout.page-head("Reading", sub: "Papers read and cited")
  context {
    let entries = (:)
    let blank(paper) = (paper: paper, notes: (), cited: ())
    for p in posts.filter(p => p.paper != none) {
      let key = paper-key(p.paper)
      let entry = entries.at(key, default: blank(p.paper))
      entry.notes.push(p)
      entries.insert(key, entry)
    }
    // The site is one Bundle: a bare `query` sees every page.
    for (id, from) in query(<nasapunk-paper>).map(m => (m.value.id, m.value.from)).dedup() {
      let p = posts.find(p => p.output == from)
      if p == none { continue }
      let entry = entries.at(id, default: blank(arxiv-paper(id)))
      if not entry.notes.any(n => n.output == from) { entry.cited.push(p) }
      entries.insert(id, entry)
    }
    let all = entries.pairs().map(((key, e)) => (key: key, ..e))
    let years = all.map(e => e.paper.year).filter(y => y != none).sorted()
    index-stats((
      ("Papers", str(all.len())),
      ("With notes", str(all.filter(e => e.notes.len() > 0).len())),
      ("Cited", str(all.filter(e => e.cited.len() > 0).len())),
      ("Published", if years.len() > 0 { str(years.first()) + "–" + str(years.last()) } else { "—" }),
    ))
    if all.len() == 0 {
      html.p(class: "index-empty", "No papers yet: the papers posts are about or cite are listed here.")
    }
    // The post's number, which previews the post; its title for screen
    // readers and touch screens.
    let doc-links(name, ps) = if ps.len() > 0 {
      html.div(class: "paper-posts", {
        html.span(class: "label", name)
        for p in ps { " "; post-ref(posts, p, html.a(href: p.permalink, aria-label: p.title, doc-number(posts, p.output))) }
      })
    }
    for year in years.dedup().rev() + if all.any(e => e.paper.year == none) { (none,) } {
      let items = all.filter(e => e.paper.year == year).sorted(key: e => lower(e.paper.title)).sorted(key: e => e.paper.date, by: (a, b) => a >= b)
      html.section(class: "index-section", {
        layout.index-heading(if year != none { str(year) } else { "Undated" }, items.len(), id: if year != none { "y" + str(year) } else { "undated" })
        html.ol(class: "paper-list", for e in items {
          html.li(id: "paper-" + paper-slug(e.key), class: if e.notes.len() > 0 { "has-notes" } else { "" }, {
            html.div(class: "paper-title", if e.paper.url != none { html.a(href: e.paper.url, e.paper.title) } else { e.paper.title })
            html.div(class: "paper-meta", paper-line(e.paper))
            doc-links("Notes", e.notes)
            doc-links("Cited in", e.cited)
            paper-abstract(e.paper)
          })
        })
      })
    }
  }
})

#let search() = page("search/index.html", "Search", {
  layout.page-head("Search", sub: "Query / archive")
  // Wired up by assets/scripts/search.js against the Pagefind index, which
  // the `search` build hook writes to /pagefind/.
  html.div(class: "search", {
    html.elem("label", attrs: (class: "search-bar", "for": "search-input"), {
      html.span(class: "search-prompt", aria-hidden: true, "Query")
      html.elem("input", attrs: (
        id: "search-input",
        type: "search",
        placeholder: "keywords, 关键词 …",
        autocomplete: "off",
        spellcheck: "false",
        aria-label: "Search posts",
      ))
    })
    html.div(id: "search-status", class: "label search-status", aria-live: "polite", "Standing by")
    html.ol(id: "search-results", class: "search-results")
  })
  html.elem("script", attrs: (type: "module", src: theme-asset("scripts/search.js")))
})

/// The "Loss of signal" page, served for addresses the site does not publish.
#let not-found() = page("404.html", "Signal Lost", {
  html.section(class: "lost", {
    html.div({
      layout.label("Error 404 / LOS", class: "accent")
      html.h1(class: "post-title", "Loss of signal")
      html.p(class: "lost-text", "This page is not on any known trajectory. It may have moved, or never launched.")
      html.div(class: "lost-telemetry", {
        layout.label({ "Requested "; html.span(id: "lost-path", "—") })
        layout.label("Status: no carrier")
      })
      html.a(class: "lost-home label", href: output-url("index.html"), "← Signal lost · Return to base")
    })
    html.div(class: "lost-mark", role: "presentation", layout.lost-signal-mark())
  })
  // Echo the requested path; the page itself is static.
  html.script("document.getElementById('lost-path').textContent = location.pathname;")
})
