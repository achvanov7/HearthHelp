const assert = require("node:assert/strict");
const { readHand, matchRows } = require("../Extension/hand.js");
const u = new URL("https://www.hsguru.com/card-stats?deck_id=1&format=2&opponent_class=DEMONHUNTER&show_counts=yes#hh=Card%20A%7CCard%20B%7CCard%20A");
const hand = readHand(u);
assert.deepEqual(hand.cards, ["Card A", "Card B", "Card A"]);
u.searchParams.set("format","1");
assert.equal(readHand(u), null);
for (const test of require("./rows.json")) {
  const rows = test.rows.map(({mulliganImpact, mulliganCount}) => {
    const impact = mulliganImpact == null ? "—" : String(mulliganImpact).replace("-", "−") + "%";
    const count = mulliganCount?.toLocaleString("en-US") ?? "—";
    return {
      cells:["",count,impact].map(textContent => ({textContent})),
      querySelector: () => ({getAttribute: () => "↑x Card A", pathname:"/card/42"})
    };
  });
  const table = {querySelectorAll: key => key === "thead th" ?
    ["card","mull_count","mull_impact"].map(name => ({querySelector: selector => selector.includes(name)})) : rows};
  const match = matchRows(table,{...hand,minimum:test.minimum}).get("Card A");
  assert.equal(match?.call ?? "No data", test.call, test.name);
  assert.equal(match?.mulliganCount ?? undefined, test.samples, test.name);
}
const narrow = new URL("https://www.hsguru.com/card-stats?format=2&deck_id=1&opponent_class=MAGE&show_counts=yes#hh=A%20%26%20B%7CC%7CD&min=50");
assert.equal(readHand(narrow).minimum, 50);
assert.equal(readHand(narrow).cards[0], "A & B");
narrow.searchParams.delete("opponent_class");
assert.equal(readHand(narrow), null);
narrow.hash += "&all=1";
assert.equal(readHand(narrow).opponent, "ALL");
console.log("Extension checks passed");
