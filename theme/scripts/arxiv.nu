# The `arxiv` build hook (tola-module.toml): finds every arXiv paper the
# site's Typst sources link to or are about (`paper` in tola-meta) and keeps their metadata in data/arxiv.json,
# which the theme reads to preview and list them (templates/papers.typ). Papers already in the file are not
# fetched again, so a run makes a request only when a post links to a new
# paper; papers no source links to any more are dropped. The file changes
# only when its contents do, so an unchanged run does not trigger a rebuild.
#
# A failed request is a warning, not an error: the papers already in the
# file still show, and a link to a missing one stays a plain link.

use tola [diagnostic get-context]

const API = "https://export.arxiv.org/api/query"
# The arXiv API asks clients for no more than one request every 3 seconds.
const BATCH = 100
const PAUSE = 3sec

# New-style ids (2407.21787) and old-style ones (hep-th/9901001), without
# their version suffix. Kept in step with `arxiv-pattern` in
# papers.typ.
const ID = '(?<id>\d{4}\.\d{4,5}|[a-z-]+(?:\.[A-Z]{2})?/\d{7})'

def warn [message: string, ...notes: string] {
  diagnostic make $message --severity warning --code arxiv --notes $notes
}

# The ids in one source: links, in any of the URL forms arXiv serves, and
# tola-meta's `paper: "2407.21787"` or `paper: (arxiv: "2407.21787", ...)`.
def ids-in [file: path]: nothing -> list<string> {
  let text = open --raw $file
  [
    ('arxiv\.org/(?:abs|pdf|html)/' + $ID)
    ('\b(?:paper|arxiv):\s*"(?:(?i:arxiv):\s*)?' + $ID + '(?:v\d+)?"')
  ]
  | each {|pattern| $text | parse --regex $pattern | get id }
  | flatten
}

# One Atom element's text, with runs of white space (arXiv wraps titles and
# abstracts at 80 columns) folded to single spaces.
def text-of [entry: record, tag: string]: nothing -> string {
  $entry.content
  | where tag == $tag
  | get -o 0.content.0.content
  | default ""
  | str replace --all --regex '\s+' ' '
  | str trim
}

# One feed entry as the record data/arxiv.json keeps.
def paper [entry: record]: nothing -> record {
  let id = text-of $entry id | parse --regex ('arxiv\.org/abs/' + $ID) | get -o 0.id
  {
    id: $id
    title: (text-of $entry title)
    authors: ($entry.content | where tag == author | each {|a| text-of $a name })
    published: (text-of $entry published | str substring 0..9)
    abstract: (text-of $entry summary)
  }
}

# Metadata for `ids` from the arXiv API: (papers, warnings).
def fetch [ids: list<string>] {
  let chunks = $ids | chunks $BATCH | enumerate
  $chunks | reduce --fold {papers: [], warnings: []} {|chunk, acc|
    if $chunk.index > 0 { sleep $PAUSE }
    let list = $chunk.item | str join ","
    let url = $"($API)?id_list=($list)&max_results=($chunk.item | length)"
    let result = try {
      let feed = http get --raw $url | from xml
      {papers: ($feed.content | where tag == entry | each {|e| paper $e } | where id != null and title != "Error"), warnings: []}
    } catch {|err|
      {papers: [], warnings: [(warn "Could not reach the arXiv API; links to these papers stay plain links." $url $err.msg)]}
    }
    {papers: ($acc.papers ++ $result.papers), warnings: ($acc.warnings ++ $result.warnings)}
  }
}

def main [] {
  let context = get-context
  let file = $context.site.root | path join "data" "arxiv.json"
  let cached = if ($file | path exists) { open $file } else { {} }

  let linked = glob ($context.site.contentRoot | path join "**" "*.typ")
    | each {|f| ids-in $f }
    | flatten
    | uniq
    | sort
  let missing = $linked | where {|id| $id not-in $cached }

  let fetched = if ($missing | is-empty) {
    {papers: [], warnings: []}
  } else if $context.inputScope != "online" {
    {papers: [], warnings: [(warn $"Offline: ($missing | length) arXiv papers are not in data/arxiv.json; links to them stay plain links." ...$missing)]}
  } else {
    fetch $missing
  }

  let found = $fetched.papers | reduce --fold {} {|p, acc| $acc | insert $p.id ($p | reject id) }
  let unknown = $missing | where {|id| $id not-in $found }
  let warnings = if ($unknown | is-empty) or ($fetched.warnings | is-not-empty) {
    $fetched.warnings
  } else {
    [(warn $"arXiv has no paper with these ids; links to them stay plain links." ...$unknown)]
  }

  # Only the papers some source still links to, by id, so diffs stay small.
  let papers = $linked
    | where {|id| $id in $cached or $id in $found }
    | reduce --fold {} {|id, acc| $acc | insert $id ($cached | get -o $id | default ($found | get -o $id)) }
  let text = ($papers | to json --indent 2) + "\n"
  let old = if ($file | path exists) { open --raw $file } else { "" }
  if $text != $old {
    mkdir ($file | path dirname)
    $text | save --force --raw $file
  }

  $warnings | diagnostic submit
}
