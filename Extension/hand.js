"use strict";

function readHand(url) {
  const q = url.searchParams;
  const suffix = url.hash.match(/&min=(\d{1,4})(&all=1)?$/);
  const minimum = suffix ? Number(suffix[1]) : 200;
  if (minimum < 1 || minimum > 1000) return null;
  const opponent = q.get("opponent_class");
  const all = !opponent && !!suffix?.[2];
  if (url.pathname !== "/card-stats" || q.get("format") !== "2" ||
      (!all && !/^[A-Z]{4,12}$/.test(opponent || "")) || q.get("show_counts") !== "yes" ||
      !(q.has("deck_id") || q.has("archetype")) || !url.hash.startsWith("#hh=")) return null;
  try {
    const cards = decodeURIComponent(url.hash.slice(4,suffix?.index)).split("|");
    if (![3, 4].includes(cards.length) || cards.some(c => !c || c.length > 120)) return null;
    return {cards, opponent: all ? "ALL" : opponent, minimum, label: q.get("archetype") || "Deck " + q.get("deck_id")};
  } catch { return null; }
}

const parseRows = typeof module !== "undefined" ? require("./rows.js") : readMulliganRows;

function rating({mulliganImpact, mulliganCount}, minimum) {
  if (mulliganImpact == null || mulliganCount == null || mulliganCount < minimum) return "Low data";
  if (mulliganImpact >= 1) return "Keep";
  if (mulliganImpact <= -1) return "Replace";
  return "Flexible";
}

function matchRows(table, hand) {
  const parsed = parseRows(table);
  if (!parsed) return null;
  const rows = new Map();
  for (const {tr, value, stat} of parsed) {
    if (!hand.cards.includes(stat.cardName)) continue;
    const previous = rows.get(stat.cardName);
    if (previous && (previous.mulliganCount ?? 0) >= (stat.mulliganCount ?? 0)) continue;
    rows.set(stat.cardName, {tr, value, ...stat, call:rating(stat,hand.minimum)});
  }
  return rows;
}

function install() {
  const host = document.createElement("aside");
  const root = host.attachShadow({mode:"closed"});
  const style = document.createElement("style");
  style.textContent = `
    :host{all:initial;position:fixed;right:18px;bottom:18px;z-index:2147483646}
    section{background:#111c2b;color:#fff;font:14px/1.4 system-ui;width:326px;padding:16px;
      box-shadow:0 8px 30px #0006;border:1px solid #35465b;border-radius:16px}
    header{font-size:15px;font-weight:650;color:#7ce7c5;margin-bottom:8px}
    button{float:right;cursor:pointer;color:white;background:transparent;border:0;font-size:18px}
    div{padding:8px 0;border-top:1px solid #324153}
    b{float:right;margin-left:8px;font-size:13px;color:#c1cbd9}
    small{display:block;color:#adbed0;font-size:12px}
    b[data-call="Keep"]{color:#7ce7c5} b[data-call="Replace"]{color:#ff9883}`;
  root.append(style);
  const panel = document.createElement("section");
  root.append(panel);
  const text = (tag, content) => {
    const element = document.createElement(tag);
    element.textContent = content;
    return element;
  };
  let marked = [];
  function clear() {
    host.remove();
    for (const [row, outline] of marked) row.style.outline = outline;
    marked = [];
  }
  function render() {
    clear();
    const hand = readHand(new URL(location.href));
    const table = document.querySelector("#card-stats-table-main-table");
    if (!hand || !table) return;
    const rows = matchRows(table, hand);
    if (!rows) return;
    const close = text("button", "×");
    close.title = "Dismiss HearthHelp";
    close.onclick = () => { observer.disconnect(); clear(); };
    panel.replaceChildren(close, text("header","HearthHelp · " + hand.label + " vs " + hand.opponent));
    hand.cards.forEach((name, i) => {
      const row = rows.get(name);
      const card = text("div", (i+1) + ". " + name);
      const badge = text("b", row?.call || "No data");
      badge.dataset.call = badge.textContent;
      card.prepend(badge);
      if (row) {
        const impact = row.mulliganImpact == null ? "" : row.value + " impact · ";
        card.append(text("small", impact + "n = " + (row.mulliganCount?.toLocaleString() ?? "—")));
        if (!marked.some(([tr]) => tr === row.tr)) {
          marked.push([row.tr, row.tr.style.outline]);
          row.tr.style.outline = "2px solid #7ce7c5";
        }
      }
      panel.append(card);
    });
    panel.append(text("small","This HSGuru table · Minimum " + hand.minimum + " observations"));
    document.body.append(host);
  }
  // Phoenix LiveView can replace the table after the first page load.
  let queued = false;
  const observer = new MutationObserver(records => {
    const table = "#card-stats-table-main-table";
    const changed = r => r.target.closest?.(table) ||
      [...r.addedNodes, ...r.removedNodes].some(n => n.matches?.(table) || n.querySelector?.(table));
    if (queued || !records.some(changed)) return;
    queued = true;
    setTimeout(() => { queued = false; render(); }, 50);
  });
  observer.observe(document.body, {subtree:true, childList:true});
  window.addEventListener("hashchange", render);
  render();
}

if (typeof module !== "undefined") module.exports = {readHand, matchRows};
else if (location.hash.startsWith("#hh=")) install();
