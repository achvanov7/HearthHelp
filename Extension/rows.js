"use strict";

// Shared by the Chrome content script and the app's isolated WebKit reader.
// Keep DOM references separate from the values sent to Swift.
function readMulliganRows(table) {
  const headers = Array.from(table.querySelectorAll("thead th"));
  const column = key => headers.findIndex(h => h.querySelector('[phx-value-sort_by="' + key + '"]'));
  const impact = column("mull_impact"), count = column("mull_count");
  if (impact < 0 || count < 0) return null;
  const rows = [];
  for (const tr of table.querySelectorAll("tbody tr")) {
    const link = tr.querySelector('a[href*="/card/"][aria-label]');
    if (!link) continue;
    const cardName = link.getAttribute("aria-label").replace(/^\s*\S*x\s+/i, "").trim();
    const dbfId = Number(link.pathname?.split("/").pop()) || null;
    const value = tr.cells[impact]?.textContent.trim() || "";
    const raw = value.replace(/−/g, "-").replace(/%$/, "").trim();
    const sample = tr.cells[count]?.textContent.replace(/[,\s]/g, "") || "";
    const mulliganImpact = /^[+-]?\d+(\.\d+)?$/.test(raw) && Number.isFinite(+raw) ? +raw : null;
    const mulliganCount = /^\d+$/.test(sample) && Number.isSafeInteger(+sample) ? +sample : null;
    rows.push({tr, value, stat:{cardName, dbfId, mulliganImpact, mulliganCount}});
  }
  return rows;
}

if (typeof module !== "undefined") module.exports = readMulliganRows;
