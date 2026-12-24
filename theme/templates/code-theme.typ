// The theme's own syntax colours, by day and by night: the "nasapunk" value
// of the `code-theme` and `code-dark-theme` options, and their default.
// Built from the colours in templates/colors.typ rather than kept as a
// .tmTheme file, so a site's `colors` option recolours its code too.
// Import: #import "/templates/code-theme.typ": code-look

#import "@tola/code:0.0.0": code-themes
#import "/templates/colors.typ": colors

/// (colour name, font style, TextMate scopes). Text that no rule matches,
/// names and punctuation, keeps the ink of the page. The colours that meet
/// most often (keywords, calls, strings, comments) are the ones furthest
/// apart; each has a contrast of at least 4.5 on a code block, day and night.
#let _rules = (
  ("muted", none, "comment, punctuation.definition.comment"),
  ("emphasis", none, "keyword, storage, keyword.operator.word, keyword.operator.logical.python, variable.language, entity.name.function.preprocessor"),
  // Operators and arrows stay in ink, or a line of C++ turns orange.
  ("ink", none, "keyword.operator, punctuation"),
  ("blue", none, "entity.name.function, support.function, variable.function, variable.annotation, meta.annotation"),
  // Keys and tag names: what a data file is read by.
  ("blue", none, "entity.name.tag, entity.name.table, entity.other.attribute-name, meta.tag.table, support.type.property-name, meta.mapping.key string, meta.structure.dictionary.key string, meta.object-literal.key"),
  ("warning", none, "string, punctuation.definition.string"),
  ("success", none, "constant, support.constant, entity.name.type, entity.name.class, entity.name.struct, entity.name.enum, entity.other.inherited-class, support.type, support.class, storage.type.numeric"),
  ("success", none, "constant.character.escape, string.regexp, constant.other.placeholder"),
  // Markup: Typst, Markdown, LaTeX.
  ("blue", "bold", "markup.heading, entity.name.section"),
  ("ink", "bold", "markup.bold"),
  ("ink", "italic", "markup.italic"),
  ("success", none, "markup.raw, punctuation.definition.math"),
  ("blue", "underline", "markup.underline.link"),
  ("emphasis", none, "markup.list, punctuation.definition.list"),
  ("blue", none, "entity.name.label, markup.other.reference"),
  // Diffs.
  ("success", none, "markup.inserted, markup.inserted punctuation"),
  ("danger", none, "markup.deleted, markup.deleted punctuation"),
  ("warning", none, "markup.changed, markup.changed punctuation"),
  ("danger", none, "invalid"),
)

/// The rules as a TextMate theme file; `at` picks the day (0) or night (1)
/// value of each colour.
#let _tm-theme(at) = {
  let hex(name) = {
    let value = colors.at(name)
    (if type(value) == array { value.at(at) } else { value }).to-hex()
  }
  let entry(key, value) = "<key>" + key + "</key><string>" + value + "</string>"
  let settings = _rules.map(((color, style, scopes)) => {
    "<dict>" + entry("scope", scopes) + "<key>settings</key><dict>" + entry("foreground", hex(color)) + if style != none { entry("fontStyle", style) } + "</dict></dict>"
  })
  bytes(
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict>" + entry("name", "NASApunk") + "<key>settings</key><array><dict><key>settings</key><dict>" + entry("foreground", hex("ink")) + "</dict></dict>" + settings.join() + "</array></dict></plist>",
  )
}

#let _own = (day: _tm-theme(0), night: _tm-theme(1))

/// The syntax theme an option's value names, for `time` "day" or "night":
/// "nasapunk", "auto" (Typst's own colours, by day only) or a name from
/// @tola/code's `code-themes`.
#let code-look(name, time) = {
  if name == "nasapunk" { return _own.at(time) }
  if name == "auto" and time == "day" { return auto }
  assert(name in code-themes, message: "no code theme \"" + name + "\": use \"nasapunk\" or a name from `tola help \"@tola/code\" code-themes`")
  code-themes.at(name)
}
