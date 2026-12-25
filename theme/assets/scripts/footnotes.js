// Previews: hovering or focusing a note ref, a term (`term` in
// utils/ui.typ), a citation, a link to an arXiv paper (`paper-ref` in
// templates/base.typ), a reference to a figure or table, or a link to
// another post (`post-ref` there) shows what it leads to in a popover. So
// does a symbol in a formula (`symbols` in utils/ui.typ), which also opens
// on a click or a tap. Otherwise touch screens skip the popovers; the links
// still lead there.
// Idempotent: safe to run more than once on the same page.
(() => {
  const touch = matchMedia("(hover: none)").matches;
  // Links in a formula are SVG elements, which have no `hash`.
  const targetOf = (a) => {
    const id = a.getAttribute("href").split("#")[1];
    return id ? document.getElementById(decodeURIComponent(id)) : null;
  };
  // The figure a reference leads to: the anchor set before it, or itself.
  const figureOf = (a) => {
    const el = targetOf(a);
    const figure = el?.matches(".figure-anchor") ? el.nextElementSibling : el;
    return figure?.matches("figure") ? figure : null;
  };
  const kindOf = (a) =>
    a.matches(".fn-ref a") ? "note"
    : a.matches(".term-ref") ? "term"
    : a.matches(".paper-ref") ? "paper"
    : a.matches("[role='doc-biblioref']") ? "work"
    : a.matches(".post-ref > a") ? "post"
    : a.matches("[role='math'] a") ? "symbol"
    : figureOf(a) ? "figure"
    : null;

  const kinds = new Map();
  for (const a of document.querySelectorAll(".prose :is(a[href^='#'], .post-ref > a):not([data-bound]), .fn-ref a:not([data-bound])")) {
    // The Symbols list shows each symbol beside its meaning already.
    if (a.closest(".endsymbols dt")) continue;
    const kind = kindOf(a);
    if (kind && (!touch || kind === "symbol")) kinds.set(a, kind);
  }
  // In a formula, a symbol with a script links as a whole, over the links of
  // symbols in the script: smaller links go in front.
  for (const svg of new Set([...kinds].filter(([, kind]) => kind === "symbol").map(([a]) => a.closest("svg")))) {
    const area = (a) => { const r = a.querySelector("rect"); return r ? r.width.baseVal.value * r.height.baseVal.value : 0; };
    const links = [...svg.querySelectorAll("a[href^='#symbol-']")];
    if (new Set(links.map((a) => a.getAttribute("href"))).size < 2) continue;
    for (const a of links.sort((a, b) => area(b) - area(a))) a.parentNode.append(a);
  }
  const refs = [...kinds.keys()];
  if (!refs.length) return;

  let tip = document.querySelector(".fn-tip");
  if (!tip) {
    tip = Object.assign(document.createElement("div"), { className: "fn-tip", hidden: true });
    tip.setAttribute("role", "tooltip");
    document.body.append(tip);
  }
  let openTimer;
  let hideTimer;
  // An opened abstract or a clicked symbol pins the popover: it stays while the reader reads and
  // selects in it, until a click outside it, Escape, or a ref reached from
  // the keyboard. `pressed`: a press that began in the popover, such as a
  // selection being dragged, is under way.
  let pinned = false;
  let pressed = false;

  // What the popover is about, marked on the page while it is open: every
  // use of a symbol, or the figure referred to when it is in view anyway.
  let lit = [];
  const light = (els) => {
    for (const el of lit) el.classList.remove("is-lit");
    lit = [...els];
    for (const el of lit) el.classList.add("is-lit");
  };

  const make = (tag, className, text) => Object.assign(document.createElement(tag), { className, textContent: text });
  // A copy of `el` for the popover, without the ids and controls of the page.
  const copyOf = (el) => {
    const copy = el.cloneNode(true);
    for (const x of copy.querySelectorAll(".fn-back, .code-copy")) x.remove();
    for (const x of [copy, ...copy.querySelectorAll("[id], [data-zoom], .is-lit")]) {
      x.removeAttribute("id");
      x.classList.remove("is-lit");
      if (x.dataset.zoom) for (const name of ["data-zoom", "tabindex", "role", "aria-label"]) x.removeAttribute(name);
    }
    return copy;
  };

  // The popover's head and content for each kind of ref.
  const views = {
    note: (a, el) => [`Note ${a.textContent}`, ...copyOf(el).childNodes],
    // A term's entry is a <dt> and a <dd>: the popover shows the <dd>'s text.
    term: (a, el) => [`Term / ${a.textContent}`, ...copyOf(el.querySelector("dd")).childNodes],
    // A work leads with its number, "[2]", which moves to the head.
    work: (a, el) => {
      const body = copyOf(el);
      const number = body.querySelector(".prefix");
      number?.remove();
      return [`Reference ${number?.textContent ?? ""}`.trim(), ...body.childNodes];
    },
    // A paper's abstract is folded in the list and open in the popover.
    paper: (a, el) => {
      const body = copyOf(el);
      const abstract = body.querySelector(".paper-abstract");
      abstract?.replaceWith(make("p", "paper-abstract", abstract.querySelector("p").textContent));
      return [`Paper / arXiv ${el.id.replace("paper-", "")}`, ...body.childNodes];
    },
    post: (a) => {
      const { title, meta, summary } = a.parentElement.dataset;
      return ["Post", make("div", "paper-title", title), make("div", "paper-meta", meta), ...(summary ? [make("p", "post-summary-line", summary)] : [])];
    },
    // The figure's caption names it. In a .prose box, which styles it.
    figure: (a, el) => {
      const box = make("div", "prose", "");
      box.append(copyOf(el));
      return [null, box];
    },
    symbol: (a, el) => {
      const box = make("div", "symbol-line", "");
      const meaning = make("div", "", "");
      meaning.append(...copyOf(el.querySelector("dd")).childNodes);
      box.append(...copyOf(el.querySelector("dt")).childNodes, meaning);
      return ["Symbol", box];
    },
  };

  const show = (a, hover = false) => {
    if (pinned && hover) return;
    const kind = kinds.get(a);
    const el = kind === "post" ? a : kind === "figure" ? figureOf(a) : targetOf(a);
    if (!el) return;
    // The note already sits in the margin beside this line (below).
    if (a.sidenote?.offsetParent) return;
    clearTimeout(hideTimer);
    pinned = false;
    if (kind === "figure") {
      const r = el.getBoundingClientRect();
      if (r.height && r.top >= 0 && r.bottom <= innerHeight) {
        tip.hidden = true;
        light([el]);
        return;
      }
    }
    light(kind === "symbol" ? document.querySelectorAll(`.prose [role='math'] a[href="${a.getAttribute("href")}"]`) : []);
    const [head, ...body] = views[kind](a, el);
    tip.replaceChildren(...(head ? [make("div", "label accent", head)] : []), ...body);
    tip.className = `fn-tip fn-tip-${kind}`;
    tip.hidden = false;
    if (kind === "paper") expandable(a);
    // A figure is scaled to the larger room, under or over the ref.
    const r = a.getBoundingClientRect();
    tip.style.setProperty("--room", `${Math.max(r.top, innerHeight - r.bottom, 280) - 16}px`);
    place(a);
  };

  // A paper's abstract shows its first lines and ends in an ellipsis. The
  // abstract, or the button under it, opens it in full in a wider popover;
  // the button closes it again. Short abstracts get no button.
  const expandable = (a) => {
    const p = tip.querySelector("p.paper-abstract");
    if (!p || p.scrollHeight <= p.clientHeight + 1) return;
    const more = Object.assign(document.createElement("button"), { type: "button", className: "paper-more" });
    const set = (open) => {
      tip.classList.toggle("fn-tip-open", open);
      pinned = open;
      more.textContent = open ? "Less" : "Full abstract";
      more.setAttribute("aria-expanded", String(open));
      tip.scrollTop = 0;
      place(a);
    };
    more.addEventListener("click", () => set(!tip.classList.contains("fn-tip-open")));
    // A click opens it; a drag that selected some of it does not.
    p.addEventListener("click", () => tip.classList.contains("fn-tip-open") || !getSelection().isCollapsed || set(true));
    p.classList.add("is-clipped");
    p.after(more);
    set(false);
  };

  // Below the ref, within the text column (so a wide popover leaves the
  // table of contents beside it alone) and the viewport; above it if there
  // is no room; if neither has room (an opened abstract), as low in the
  // viewport as it fits, over the ref.
  const place = (a) => {
    const r = a.getBoundingClientRect();
    const w = tip.offsetWidth;
    const h = tip.offsetHeight;
    const col = a.closest(".prose")?.getBoundingClientRect();
    const right = col && col.width >= w ? Math.min(col.right, innerWidth - 16) : innerWidth - 16;
    const left = Math.max(Math.min(r.left - 16, right - w), 16);
    let top = r.bottom + 8 + h > innerHeight ? r.top - 8 - h : r.bottom + 8;
    if (top < 8) top = Math.max(8, innerHeight - h - 8);
    tip.style.left = `${left + scrollX}px`;
    tip.style.top = `${top + scrollY}px`;
  };
  // A short delay lets the pointer travel from the ref into the popover.
  // A pinned popover, or one a press is under way in, stays.
  const hide = () => {
    clearTimeout(openTimer);
    if (pinned || pressed) return;
    clearTimeout(hideTimer);
    hideTimer = setTimeout(() => pinned || close(), 120);
  };
  const close = () => {
    pinned = false;
    clearTimeout(openTimer);
    clearTimeout(hideTimer);
    tip.hidden = true;
    light([]);
  };

  // Sidenotes: on windows with a left margin (assets/styles/toc-float.css
  // shows the container), each footnote is also set beside the line that
  // cites it, moved down past the note or the section number above it.
  const body = document.querySelector(".post-body");
  const notes = refs.filter((a) => a.matches(".fn-ref a") && a.closest(".post-body"));
  if (body && notes.length) {
    const side = Object.assign(document.createElement("aside"), { className: "sidenotes" });
    side.setAttribute("aria-hidden", "true"); // the Notes section has them
    for (const a of notes) {
      const note = document.getElementById(decodeURIComponent(a.hash.slice(1)));
      if (!note) continue;
      const el = Object.assign(document.createElement("div"), { className: "sidenote" });
      const num = Object.assign(document.createElement("span"), { className: "sidenote-num" });
      num.textContent = a.textContent;
      const copy = note.cloneNode(true);
      copy.querySelector(".fn-back")?.remove();
      for (const n of copy.querySelectorAll("[id]")) n.removeAttribute("id");
      el.append(num, ...copy.childNodes);
      side.append(el);
      a.sidenote = el;
    }
    body.append(side);
    const place = () => {
      if (getComputedStyle(side).display === "none") return;
      const top = body.getBoundingClientRect().top;
      // Hanging section numbers share the margin: [top, bottom] of each.
      const taken = [...body.querySelectorAll(".prose > h2 > .heading-num")].map((n) => {
        const r = n.getBoundingClientRect();
        return [r.top - top - 8, r.bottom - top + 8];
      });
      let floor = 0;
      for (const a of notes) {
        const el = a.sidenote;
        if (!el) continue;
        // A ref inside a shut fold has no box: its note waits for the fold.
        el.hidden = !a.getClientRects().length;
        if (el.hidden) continue;
        let y = Math.max(a.getBoundingClientRect().top - top - 4, floor);
        for (const [t, b] of taken) if (y < b && y + el.offsetHeight > t) y = b;
        el.style.top = `${y}px`;
        floor = y + el.offsetHeight + 10;
      }
    };
    place();
    addEventListener("resize", place, { passive: true });
    addEventListener("load", place);
    document.addEventListener("toggle", place, true);
    document.fonts?.ready.then(place);
  }

  // Previews larger than a few lines wait until the pointer rests on the
  // ref, unless one is open already.
  const enter = (a) => {
    clearTimeout(openTimer);
    if (tip.hidden && ["figure", "post"].includes(kinds.get(a))) openTimer = setTimeout(show, 180, a, true);
    else show(a, true);
  };
  for (const [a, kind] of kinds) {
    a.dataset.bound = "1";
    if (kind === "symbol") {
      // Formulas hold many: the keyboard reaches them in the Symbols list.
      a.setAttribute("tabindex", "-1");
      // The popover says it all, so a click (the first of a double click,
      // which selects the formula) stays on the line.
      a.addEventListener("click", (e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey) return;
        e.preventDefault();
        show(a);
        pinned = true;
      });
      // Dragging over a formula selects it, not its links.
      a.addEventListener("dragstart", (e) => e.preventDefault());
      if (touch) continue;
    }
    a.addEventListener("mouseenter", () => enter(a));
    a.addEventListener("focus", () => kind === "symbol" || show(a));
    a.addEventListener("mouseleave", hide);
    a.addEventListener("blur", hide);
  }
  tip.addEventListener("mouseenter", () => clearTimeout(hideTimer));
  tip.addEventListener("mouseleave", hide);
  // Tabbing from a ref to the abstract's button keeps the popover open;
  // focus leaving the popover hides it, unless the pointer is still in it
  // (a press on its text takes the focus off its button).
  tip.addEventListener("focusin", () => clearTimeout(hideTimer));
  tip.addEventListener("focusout", (e) => tip.contains(e.relatedTarget) || tip.matches(":hover") || hide());
  // A selection dragged out of the popover keeps it until the press ends,
  // and stays within it: the popover is the last thing in <body>, so a
  // selection reaching past its edge would take in the page before it.
  tip.addEventListener("pointerdown", () => {
    pressed = true;
    clearTimeout(hideTimer);
    document.documentElement.classList.add("fn-tip-selecting");
  });
  const release = () => {
    if (!pressed) return;
    pressed = false;
    document.documentElement.classList.remove("fn-tip-selecting");
    if (!tip.matches(":hover")) hide();
  };
  document.addEventListener("pointerup", release);
  document.addEventListener("pointercancel", release);
  document.addEventListener("pointerdown", (e) => pinned && !tip.contains(e.target) && close());
  document.addEventListener("keydown", (e) => e.key === "Escape" && !tip.hidden && close());
})();
