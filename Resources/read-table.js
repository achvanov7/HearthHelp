// Run in an isolated WebKit world. Only read rendered HSGuru content.
(() => {
  const url = location.href;
  const title = document.title;
  const text = document.body?.innerText || "";
  const result = (state, data = {}) => JSON.stringify({url, title, state, ...data});
  if (/just a moment|security verification|verify you are human/i.test(title + text.slice(0, 300)))
    return result("verify");
  // The header and the first few cards can arrive before the last rows.
  // A partial table would make Auto broaden a card's position too early.
  if (document.readyState === "loading") return result("waiting");
  if (/do not have access to these filters/i.test(text)) return result("restricted");
  if (location.pathname === "/decks" && title.includes("Standard Decks")) {
    const decks = [];
    for (const item of document.querySelectorAll(".card")) {
      const code = item.innerText.match(/(?:^|\n)(AAE[A-Za-z0-9+/=]{12,})(?:\n|$)/)?.[1];
      const link = item.querySelector('a[href*="/deck/"]');
      const id = link?.pathname.match(/^\/deck\/(\d+)$/)?.[1];
      if (code && id && link.origin === location.origin) decks.push({code,id:Number(id)});
    }
    if (decks.length || document.readyState === "complete") return result("listing",{decks});
  }
  const table = document.querySelector("#card-stats-table-main-table");
  if (!table) return result("waiting");
  // LiveView renders a group of links for each dropdown. Identify the two
  // groups by the query parameter that changes, independent of CSS or order.
  const groups = new Map();
  for (const a of document.querySelectorAll('a[data-phx-link="patch"][href]')) {
    if (a.origin !== location.origin || a.pathname !== "/card-stats") continue;
    const group = groups.get(a.parentElement) || [];
    group.push({params:new URL(a.href).searchParams, label:a.textContent.trim(),
      active:a.hasAttribute("aria-selected") && a.getAttribute("aria-selected") !== "false"});
    groups.set(a.parentElement, group);
  }
  const requested = new URL(url).searchParams;
  function options(key) {
    for (const group of groups.values()) {
      const items = group.map(e => ({value:e.params.get(key), label:e.label}));
      if (items.length < 2 || new Set(items.map(i => i.value)).size !== items.length) continue;
      if (!items.every(i => i.value && /^[\w.-]{1,80}$/.test(i.value) && i.label && i.label.length <= 80)) continue;
      const selected = group.filter(e => e.active);
      if (selected.length !== 1 || selected[0].params.get(key) !== requested.get(key)) return false;
      return items;
    }
    return null;
  }
  const ranks = options("rank"), periods = options("period");
  if (ranks === false || periods === false) return result("invalid");
  const menu = ranks && periods ? {ranks, periods} : null;
  const headers = [...table.querySelectorAll("thead th")];
  const column = key => headers.findIndex(h => h.querySelector('[phx-value-sort_by="' + key + '"]'));
  const impact = column("mull_impact"), count = column("mull_count");
  if (impact < 0 || count < 0) return result("invalid");
  const rows = [];
  for (const tr of table.querySelectorAll("tbody tr")) {
    const link = tr.querySelector('a[href*="/card/"][aria-label]');
    if (!link) continue;
    const cardName = link.getAttribute("aria-label").replace(/^\s*\S*x\s+/i, "").trim();
    const raw = tr.cells[impact]?.textContent.trim().replace(/−/g,"-").replace(/%$/,"").trim() || "";
    const sample = tr.cells[count]?.textContent.replace(/[,\s]/g,"") || "";
    const dbfId = Number(link.pathname.split("/").pop()) || null;
    const mulliganImpact = /^[+-]?\d+(\.\d+)?$/.test(raw) ? Number(raw) : null;
    const mulliganCount = /^\d+$/.test(sample) ? Number(sample) : null;
    rows.push({cardName,dbfId,mulliganImpact,mulliganCount});
  }
  const intro = text.split(/MULLIGAN IMPACT/i)[0];
  const games = intro.match(/Games:\s*([0-9,]+)/i)?.[1];
  const updated = intro.match(/(?:\d+|an?|about an?) (?:seconds?|minutes?|hours?|days?) ago|just now/i)?.[0];
  const filters = intro.split(/[\n\t]/).map(s => s.trim()).filter(Boolean);
  return result("table",{filters,menu,games:games ? Number(games.replaceAll(",","")) : null,updated,rows});
})()
