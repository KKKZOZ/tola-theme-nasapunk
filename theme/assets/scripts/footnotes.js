// Footnote, term and reference previews: hovering or focusing a note ref, a
// term (`term` in utils/ui.typ), a citation or a link to an arXiv paper
// (`paper-ref` in templates/base.typ) shows the note, definition, work or
// paper in a popover. Touch
// screens skip it; the link still leads down to the Notes or Terms section.
// Idempotent: safe to run more than once on the same page.
(() => {
  const refs = [...document.querySelectorAll(":is(.fn-ref a, a.term-ref, a.paper-ref, a[role='doc-biblioref']):not([data-bound])")];
  if (!refs.length || matchMedia("(hover: none)").matches) return;

  let tip = document.querySelector(".fn-tip");
  if (!tip) {
    tip = Object.assign(document.createElement("div"), { className: "fn-tip", hidden: true });
    tip.setAttribute("role", "tooltip");
    document.body.append(tip);
  }
  let hideTimer;
  // An opened abstract pins the popover: it stays while the reader reads and
  // selects in it, until a click outside it, Escape, or a ref reached from
  // the keyboard. `pressed`: a press that began in the popover, such as a
  // selection being dragged, is under way.
  let pinned = false;
  let pressed = false;

  const show = (a, hover = false) => {
    if (pinned && hover) return;
    const note = document.getElementById(decodeURIComponent(a.hash.slice(1)));
    if (!note) return;
    // The note already sits in the margin beside this line (below).
    if (a.sidenote?.offsetParent) return;
    clearTimeout(hideTimer);
    const head = Object.assign(document.createElement("div"), { className: "label accent" });
    const isTerm = a.classList.contains("term-ref");
    const isWork = a.getAttribute("role") === "doc-biblioref";
    const isPaper = a.classList.contains("paper-ref");
    // A term's entry is a <dt> and a <dd>: the popover shows the <dd>'s text.
    const body = (isTerm ? note.querySelector("dd") : note).cloneNode(true);
    body.removeAttribute("id");
    body.querySelector(".fn-back")?.remove();
    // A paper's abstract is folded in the list and open in the popover.
    const abstract = isPaper ? body.querySelector(".paper-abstract") : null;
    abstract?.replaceWith(Object.assign(abstract.querySelector("p"), { className: "paper-abstract" }));
    // A work leads with its number, "[2]", which moves to the head.
    const number = isWork ? body.querySelector(".prefix") : null;
    number?.remove();
    head.textContent = isTerm
      ? `Term / ${a.textContent}`
      : isPaper
        ? `Paper / arXiv ${decodeURIComponent(a.hash).replace("#paper-", "")}`
        : isWork
        ? `Reference ${number?.textContent ?? ""}`.trim()
        : `Note ${a.textContent}`;
    tip.replaceChildren(head, ...body.childNodes);
    tip.classList.toggle("fn-tip-paper", isPaper);
    tip.classList.remove("fn-tip-open");
    pinned = false;
    tip.hidden = false;
    if (isPaper) expandable(a);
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
    if (pinned || pressed) return;
    clearTimeout(hideTimer);
    hideTimer = setTimeout(() => pinned || (tip.hidden = true), 120);
  };
  const close = () => {
    pinned = false;
    clearTimeout(hideTimer);
    tip.hidden = true;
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

  for (const a of refs) {
    a.dataset.bound = "1";
    a.addEventListener("mouseenter", () => show(a, true));
    a.addEventListener("focus", () => show(a));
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
