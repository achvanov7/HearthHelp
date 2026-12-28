const assert = require("node:assert/strict");
const { readHand, rating, matchRows } = require("../Extension/hand.js");
const u = new URL("https://www.hsguru.com/card-stats?deck_id=1&format=2&opponent_class=DEMONHUNTER&show_counts=yes#hh=Card%20A%7CCard%20B%7CCard%20A");
const hand = readHand(u);
assert.deepEqual(hand.cards, ["Card A", "Card B", "Card A"]);
u.searchParams.set("format","1");
assert.equal(readHand(u), null);
assert.equal(rating("−1.2%", "1,230"), "Replace");
assert.equal(rating("3.1", "199"), "Low data");
assert.equal(rating("0.8", "820"), "Flexible");
assert.equal(rating("—", "900"), "No data");
const row = {
  cells: ["", "1,782", "+2.3%"].map(textContent=>({textContent})),
  querySelector: () => ({getAttribute: () => "↑x Card A"})
};
const table = {querySelectorAll: key => key === "thead th" ?
    ["card","mull_count","mull_impact"].map(name => ({querySelector: selector => selector.includes(name)})) : [row]};
assert.equal(matchRows(table,hand).get("Card A").call, "Keep");
const narrow = new URL("https://www.hsguru.com/card-stats?format=2&deck_id=1&opponent_class=MAGE&show_counts=yes#hh=A%20%26%20B%7CC%7CD&min=50");
assert.equal(readHand(narrow).minimum, 50);
assert.equal(readHand(narrow).cards[0], "A & B");
assert.equal(rating("2", "50", readHand(narrow).minimum), "Keep");
assert.equal(rating("2", "49", readHand(narrow).minimum), "Low data");
narrow.searchParams.delete("opponent_class");
assert.equal(readHand(narrow), null);
narrow.hash += "&all=1";
assert.equal(readHand(narrow).opponent, "ALL");
console.log("Extension checks passed");
