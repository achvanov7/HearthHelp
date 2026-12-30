# HearthHelp

HearthHelp is a local macOS menu bar app that shows mulligan suggestions for ranked Standard Hearthstone games. It reads the game's existing text logs. You make every selection in the game.

![Three sample recommendations above a starting hand](HearthHelp-Labels.png)

## Play

1. Open **HearthHelp.app** before queuing. Use the menu bar icon with three fanned cards to show the panel. Drag the HearthHelp title, icon, or six-dot handle to move the window. The window remembers its position. Click **Connect** and wait for **HSGuru connected**. A WebKit window opens a public Quest Priest versus Mage table to check access. Complete any browser check there. It closes automatically on success. **Try an example** then runs a full sample mulligan. Click **Back** for settings.
2. Set **Rank** and **Period** before queuing. Choose **Above cards** (the default) or **Side panel**, then **Hide until game**. You can keep HSTracker running.
3. During a ranked Standard mulligan, each opening card gets a label with the action, impact, card name, starting position and sample count. The Coin is excluded. Click the game as usual. Confirming hides the labels. A 65-second timeout also clears them if logging stops.
4. For exact deck or archetype sources, HSGuru links or connection errors, choose **Show HearthHelp** from the menu bar during the mulligan. **Side panel** shows those details automatically instead of card labels.

### HSGuru filters

Open the menu bar panel before a match and choose **Rank** and **Period**. HearthHelp remembers both. The defaults are **All ranks** and **Past Week**. To see only games at the top of Legend, select **Top 1k**. The **Min. samples** menu sets the number of mulligan observations required **per card**. Use a preset or adjust by one with the minus and plus buttons, from 1 to 1,000. Each rank remembers its own minimum. Top 1k starts at 50 and the other ranks start at 200. Lower values give more recommendations, but the impact estimates can change substantially with a few more games.

**Starting position** defaults to Auto, including on upgrade from 1.3. Your saved rank and period carry over.

| Setting | How HearthHelp chooses data |
| --- | --- |
| Auto | Start with your position. For cards still short of the minimum or missing an impact, try both positions together. |
| My position | Only use Going First for a three-card hand or On Coin for a four-card hand. |
| Both | Use HSGuru’s combined table immediately. |

Auto checks the exact deck and then the archetype against the opposing class for your position. It repeats that order for both positions only if needed. Each card keeps its first qualifying result. Counts from overlapping tables are never added. Available recommendations appear while the remaining cards are checked. If multiple tables contribute, the side panel shows the source and position for each card. **HSGuru sources** opens the corresponding tables and lists their matchup game counts. A card absent from every table has no source. If no offered card appears, **Checked tables** lists the tables HearthHelp inspected.

If a later table fails to load, the overlay keeps available recommendations and shows the problem. Open **Show HearthHelp** from the menu bar. Choose **Connect** for browser verification or **Retry** for a failed request. These actions reuse the current hand’s settings. Confirming the mulligan cancels outstanding requests.

**Connect** refreshes the two menus from HSGuru’s Standard Card Stats page. They also refresh when a stats table loads. The available numbered patches and named balance changes can vary. A specific patch stays selected until you change it. **Latest patch** follows the highest numbered patch HSGuru offers. It uses the latest menu from this session for up to 15 minutes and checks again if needed. A more recent named balance change must be selected separately.

Check the side panel to see the actual rank, period and starting position used. Narrow filters may produce **Low data** even if the matchup has many games. Try a longer period or a broader rank if that happens. HearthHelp keeps the selected rank, period, minimum and position rules across lookups. Auto never widens the rank or period. A saved filter that is no longer available should be changed in the settings.

### Placement

Above-card labels are a transparent, click-through macOS overlay. They follow the game window while it is in the foreground. They disappear when you switch apps. HearthHelp uses window bounds, display scale and the configured resolution to estimate card centers. It takes no screenshots and never injects code or sends input to Hearthstone. If it cannot determine the active game’s bounds, it falls back to the side panel.

The bottom line of each card label shows where its stats came from. A blue **Deck** badge means your exact list. A purple **Archetype** badge means related lists pooled together. **First**, **Coin** and **Both** show the starting position used for that card. The number is its mulligan sample count. Different cards in the same hand can use different sources and positions. **Low data** keeps the badge for the matching row. **No data** has no badge.

In small windows, **Deck** and **Archetype** can shorten to **D** and **A**, and **n=76** can shorten to **76**. Labels drop the icon and may move the impact below the action to keep text at least 11 pt. Long names can be shortened to fit. Open the side panel to check the full name and sample count.

In **Adjust card labels**, select three or four cards and click **Preview**. Bring Hearthstone forward to see sample labels for 15 seconds. Adjust height, spacing and size if necessary. Height increases move the labels up. The settings apply to both layouts and persist until changed or reset. A real game clears the preview. If an exclusive full-screen mode hides the overlay, use windowed mode. If the label and card disagree, check the card name before choosing.

HearthHelp watches new entries in the most recent session under `/Applications/Hearthstone/Logs`. It requires file logging in the Decks and Power sections of `~/Library/Preferences/Blizzard/Hearthstone/log.config` and verbose Power logging. These were enabled on the development Mac. The app leaves that configuration alone. Start it before a match, since it skips old Power.log entries on launch. Both live monitoring and replay use the deck selected at the recorded game start, even if multiple games arrive in one batch.

## Read the panel

The number in pp is [HSGuru's mulligan impact](https://www.hsguru.com/stats/explanation) in percentage points. The sample next to each card shows how many observations support its rating. The number of games at the top covers the entire matchup.

| Label | HearthHelp rule |
| --- | --- |
| Keep | Impact of +1.0 pp or higher |
| Replace | Impact of −1.0 pp or lower |
| Flexible | Impact between those cutoffs |
| Low data | Fewer observations than the selected minimum or no usable impact |
| No data | Card absent from the matched table |

Within one table, both the app and the extension take the matching row with the most mulligan observations. Ties keep the first row.

These are heuristics. Mulligan impact includes cards obtained after replacing cards. It does not measure the effect of keeping a specific combination. Consider synergies, duplicate copies, quests, and whether you have The Coin.

**Exact deck** means a public list matched your canonical deck code. The app checks the first page of HSGuru’s most-played Standard lists in that archetype, requesting a game count floor of 200 or your chosen minimum, whichever is lower. The card-level minimum applies independently. A custom or uncommon build may be absent. **Archetype** pools related lists. Only your offered cards are rated.

If no card qualifies against the opposing class, the optional **Use all opponents** setting permits separate archetype lookups across classes. This is independent of the position fallback. It is off on a new install and retained on upgrade.

HSGuru updates its own aggregates periodically. The panel shows the relative age HSGuru reports for the primary table when available. A new request does not mean every game up to the present is included. Browser verification can expire. If prompted, choose **Connect** again. The app leaves the game in focus during automatic lookups and does not solve browser challenges. Changes to HSGuru’s site, access restrictions, slow connections and small samples can leave some or all cards unrated.

## Optional Chrome extension

The Mac overlay works on its own. The extension highlights the offered cards and reads the visible HSGuru table when you follow a **Deck**, **Archetype** or **HSGuru sources** link. Each link preserves the displayed table’s filters and your minimum. The extension rates only the table you open. If different sources were used, other cards can have different ratings on that table. Reload the unpacked extension in Chrome after upgrading.

1. In Chrome, open `chrome://extensions`, enable Developer mode, select **Load unpacked**, then choose the **Extension** folder next to this file.
2. Use the Deck or Archetype link in the Mac panel. If your default browser is different, copy the resulting URL including its fragment into Chrome.
3. Complete any browser checks on HSGuru yourself. The extension only runs on matching HSGuru card-stats pages that include a HearthHelp hand fragment and separate count columns. If the site returns no table, changes its markup, or restricts the filters, the highlights may be unavailable.

The optional extension makes no network calls. It reads the names in the URL fragment and the current page's stats. The fragment includes your chosen minimum and can be read by scripts on that page and can appear in browser history and copied links. The panel and extension use English card names.

## Data and privacy

- [HSGuru’s documented deck-info API](https://github.com/borisbabic/d0nkey.top#api) receives the deck code and returns its canonical code and archetype.
- The app matches public codes on [HSGuru’s deck listings](https://www.hsguru.com/decks) locally. A built-in WebKit view reads the public [Card Stats](https://www.hsguru.com/card-stats) pages by deck ID or archetype and opponent class. It checks the URL, Standard format, period, rank, class and table columns before accepting results. HSGuru controls browser access and page contents, including third-party scripts. No Koloda requests are made.
- Game logs, player names, account identifiers and local deck names stay on the Mac. Deck identities and public list mappings are cached in memory for up to one hour. Matchup tables are requested at each mulligan. WebKit manages its usual website data. The optional all-opponent setting and panel position persist.
- [HearthstoneJSON](https://hearthstonejson.com/) supplies the bundled English card names and IDs. To refresh the catalog, download [cards.json](https://api.hearthstonejson.com/v1/latest/enUS/cards.json), run `python3 Scripts/cards.py /path/to/cards.json` and rebuild.

## Build and verify

Use macOS 14 or newer with Swift and the macOS SDK. The supplied app was built and ad-hoc signed locally for Apple silicon. Quit it before rebuilding. Run the following from this folder.

| Command | Purpose |
| --- | --- |
| `make icons` | Regenerate the panel, menu bar and Finder icons from the vector drawing in Scripts/Icons.swift |
| `make build` | Build and locally sign HearthHelp.app |
| `make release-zip` | Build and verify the Mac ZIP in `.build/release/` |
| `make release` | Build, verify and publish the Mac ZIP to GitHub using `gh` |
| `make test` | Check lookup recovery, log batches and shared Swift and Node rating examples offline |
| `make replay` | Replay local logs offline and compare Standard ranked mulligans with hand positions |
| `make overlay` | Check the transparent panel, render both layouts offscreen and inspect game bounds when visible |
| `make web` | Render an offline table fixture and replace the table row in WebKit |
| `make live` | Compare all ranks and Top 1k on public Harold Warlock lists against Priest, including the latest patch |

The live test depends on upstream coverage. The replay check expects local sessions with recorded ranked Standard mulligans. No test queues a game or performs an in-game action.

To publish a release, commit the version in `Resources/Info.plist`, push the matching tag (for example, `v1.4.5`), and run `make release` from a clean checkout of that commit with `gh` signed in. GitHub generates the release notes by default. To supply notes, run `make release RELEASE_NOTES=/path/to/notes.md` with a file outside the checkout or under `.build/`.
