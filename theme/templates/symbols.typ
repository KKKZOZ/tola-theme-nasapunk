// Symbols a page explains (`symbols` in utils/ui.typ): every formula of the
// page links the symbols it uses to their entries under "Symbols" after the
// text, which assets/scripts/footnotes.js previews on hover.
// Import: #import "/templates/symbols.typ": mark-symbols
//
// A symbol is found by the LaTeX its parts convert to (templates/latex.typ),
// so `$eta_"max"$` is also found in `$eta_"max"^2$`, and a formula written
// with `mi` matches one written in Typst when both convert to the same LaTeX.
// The longest match wins: with `$d$` and `$d_h$` both explained, `$d_h$`
// links to its own entry, and an unexplained `$d_k$` to that of `$d$`.
// Accents and font styles make another symbol: `$hat(y)$` is not `$y$`.

#import "/templates/latex.typ": latex-key

#let _sequence = [].func()
#let _styled = math.bold[x].func()

// The fields that hold parts of a formula, by element, in the order its
// constructor takes them; `..` marks one it takes as separate arguments. An
// element not listed is left as it is.
#let _parts = (
  // What `mi` returns holds an equation in an equation.
  (math.equation, ("body",), ()),
  (math.attach, ("base",), ("t", "b", "tl", "bl", "tr", "br")),
  (math.frac, ("num", "denom"), ()),
  (math.root, ("index", "radicand"), ()),
  (math.lr, ("body",), ()),
  (math.mid, ("body",), ()),
  (math.binom, ("upper", "..lower"), ()),
  (math.mat, ("..rows",), ()),
  (math.vec, ("..children",), ()),
  (math.cases, ("..children",), ()),
  (math.overline, ("body",), ()),
  (math.underline, ("body",), ()),
  (math.cancel, ("body",), ()),
  (math.overbrace, ("body", "annotation"), ()),
  (math.underbrace, ("body", "annotation"), ()),
  (math.overbracket, ("body", "annotation"), ()),
  (math.underbracket, ("body", "annotation"), ()),
  (math.limits, ("body",), ()),
  (math.scripts, ("body",), ()),
)

/// `node` with its symbols linked, or `none` when it has none, so an
/// untouched formula is laid out exactly as written. `links` maps the LaTeX
/// of a symbol to its address.
#let _mark(node, links) = {
  let mark(it) = _mark(it, links)
  if type(node) == array {
    let marked = node.map(mark)
    return if marked.all(it => it == none) { none } else { marked.zip(node).map(((new, old)) => if new == none { old } else { new }) }
  }
  if type(node) != content { return none }
  let f = node.func()
  let find(it) = links.at(latex-key(it), default: none)

  if f == _sequence {
    let marked = mark(node.children)
    return if marked != none { marked.join() }
  }
  if f == math.attach {
    // The symbol as it stands, else with its index alone (W_t in W_t^T),
    // else its base (W).
    let scripts = node.fields()
    let _ = scripts.remove("base")
    let (dest, own) = (find(node), scripts.keys())
    if dest == none and "b" in scripts { (dest, own) = (find(math.attach(node.base, b: node.b)), ("b",)) }
    if dest == none { (dest, own) = (find(node.base), ()) }
    if dest != none {
      // Linked as a whole, which leaves the spacing between its parts as it
      // was. Symbols in the other scripts, as in W^k, keep their own links;
      // footnotes.js brings them to the front.
      for (key, value) in scripts {
        let new = if key not in own { mark(value) }
        if new != none { scripts.insert(key, new) }
      }
      return link(dest, math.attach(node.base, ..scripts))
    }
  } else if f in (_styled, math.accent, math.op) or (node.has("text") and type(node.text) == str) {
    // A bold or hatted letter is a symbol of its own, not the plain one.
    let dest = find(node)
    return if dest != none { link(dest, node) }
  }

  let shape = _parts.find(it => it.first() == f)
  if shape == none { return none }
  let (_, positional, named) = shape
  let fields = node.fields()
  let changed = false
  for key in positional.map(k => k.trim("..", at: start)) + named {
    if key not in fields { continue }
    let new = mark(fields.at(key))
    if new != none { fields.insert(key, new); changed = true }
  }
  if not changed { return none }
  let args = ()
  for key in positional {
    if key.starts-with("..") { args += fields.remove(key.slice(2)) }
    else if key in fields { args.push(fields.remove(key)) }
    // A square root has no index, which `root` takes first.
    else if f == math.root { args.push(none) }
  }
  f(..args, ..fields)
}

/// The body of a formula with its symbols linked, or `none` when it uses
/// none of them. `entries` are the page's symbols in order, each with a
/// `key` (`latex-key`); the n-th links to "#symbol-n". Needs `context`.
#let mark-symbols(body, entries) = _mark(body, entries.enumerate().map(((i, e)) => (e.key, "#symbol-" + str(i + 1))).to-dict())
