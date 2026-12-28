"""Compact HearthstoneJSON metadata for translating log IDs and Core reprints."""
import json
import sys

with open(sys.argv[1]) as source:
    cards = json.load(source)
excluded = {'BATTLEGROUNDS', 'LETTUCE', 'HERO_SKINS', 'TAVERN_BRAWL'}
types = {'SPELL', 'MINION', 'WEAPON', 'LOCATION'}
by_id = {
    c['id']: [c['name'], c['dbfId']] for c in cards
    if c.get('collectible') or (c.get('set') not in excluded and c.get('type') in types)
}
with open('Resources/cards.json', 'w') as output:
    json.dump(by_id, output, ensure_ascii=False, sort_keys=True, separators=(',', ':'))
