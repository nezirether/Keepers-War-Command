# Competitor study: Grudgekeeper in-game screenshots (v1.15.0, WoW Forever)

Source: five screenshots supplied by the owner in the session on 2026-12-05 (Leaderboard, Kill order letter, Kill orders dashboard, Shame, Grudges/Versus). **They are third-party art and are deliberately not committed to this public repository.** Everything below is my own observation of those images. Grudgekeeper is MIT-licensed per its page, but screenshots/art were not license-reviewed; KWC will use original assets only. ElvUI and Details! screenshots are still outstanding.

## 1. What the screenshots show (observed)

| Aspect | Observation |
|---|---|
| Window | One two-page "open ledger": left list pane, right detail pane, central spine. Dark bronze frame with ornate corner pieces, black title bar with centred title, header icons: letters (mail icon with red unread badge), settings gear, shrink, close |
| Navigation | Buttons hang **below** the frame: Kill orders, Leaderboard, Death list, Grudges, News, You (left group) and Shame, Kudos (right group). Active tab has a gold glow outline |
| Surface | Aged-parchment fill across both panes, dark-brown text, deep-red display headings (small caps, "LEADERBOARD", "SHAME"), maroon buttons with gold lettering and dark outline |
| Leaderboard | Columns `# · NAME · K · D · A · POINTS`; guild rank/title as a second line under the name; round class portraits with a small class badge; ranks 1-3 get gold/silver/bronze medal emblems, later ranks plain numerals; selected row warm-tan highlight; `THIS WEEK / ALL TIME` underline toggle + "resets in 2 days" |
| Leaderboard detail | Large ringed portrait + wax-seal emblem; "#1 THIS WEEK"; name; guild title; four stat blocks separated by thin rules (POINTS, KILLS, DEATHS, PLACE); progress bar "38 points to <next title>"; HIGHLIGHTS (kill streak, orders fulfilled); NEMESIS row with "9× killed them"; LATELY feed with small icons and "+3" points / gold amounts |
| Kill order | A torn-edge parchment **letter** dialog: portrait, "KILL ORDER", target name, big level number, "85g bounty — from 4 guildies", quoted reason, "Has killed X 9 times", "Last seen in Felwood, 12 min ago", the pot ("Brannoc 50g, Tobias 20g, Elowen 10g and 1 more"), `Add to the pot` button, wax seal "Posted by …", pager "1 of 1", `Close` |
| Kill-order dashboard | List left (portrait, name, level/race/class, "by X · 3 backers · seen in F…", gold amount; unpaid-style rows show "54m ago"), tabs ALL / BOUNTIES / MINE, `Post a kill order`; detail right: WANTED + "YOUR NEMESIS", 4 stats (bounty from N guildies, kills, deaths, last seen), THE ORDER (posted by, why, runs out in 6 days), THE POT (amount + contributor each, "posted it", "You"), buttons `Your share`, `Add to Death list`, `Forget grudge`; decorative blood splatter |
| Grudges / Versus | Sub-tabs KILLED ME / KILLED US / VERSUS; Versus = two big heraldic banners (Alliance blue, Horde red), "VS", kills, TOP KILLER, "<guild> leads by 1", colour-barred LATEST FIGHTS list |
| Shame | Same list/detail pattern; votes (+3), reason quotes, `Add a note`, `More…` |
| Voice | Flavour copy everywhere ("— the Grudgekeeper") |

## 2. Assessment

**Strengths worth matching (as patterns):** one consistent list/detail grammar across every page; narrative objects (order letters, wax seals, banners) make the bounty feel like a game artefact; per-player detail is rich yet scannable (4-stat strip → highlights → recent feed); progress toward the next title gives the leaderboard a goal; a visible mailbox/unread badge replaces popups; the pot ledger shows *who* pledged *how much*.

**Weaknesses to beat (my judgement):**
1. Contrast: tan/gold text on parchment (guild-rank sub-lines, "resets in 2 days", column headers) is low-contrast and small. KWC tables stay on dark panels; parchment is reserved for narrative objects (posters, letters).
2. Large empty parchment on list panes with few rows; weak use of space.
3. Everything is parchment, so nothing is visually dominant; hierarchy rests on small red headings.
4. Hanging bottom tab strip does not scale beyond ~8 pages and is unusual to navigate; KWC keeps the left rail with flagship ★ items.
5. No visible sortable columns, filters or search on the leaderboard.
6. Bounty "poster" is a modal letter; there is no board overview of many wanted targets at once.
7. Scoring is points-based (level-weighted + revenge); KWC's flagship metric stays **lifetime World HK, BGs excluded**, from each member's own game statistics (no inferred points).

## 3. Design changes applied to KWC concepts as a result

| Change | Where |
|---|---|
| **Pot ledger** on bounties: list of contributors with amounts, "Add to the pot" action; still labelled *honor system* and no automatic split. A *suggested* share calculator is optional and clearly marked as a suggestion | concept 03, spec §4 |
| Detail pane stat strip (4 blocks) + **progress to next title** + **Lately** feed + **Nemesis ×N** | concept 02, spec §4 |
| Ringed class portrait + seal in dossier/poster header (class icon, no 3D model) | specs |
| Rank medals/emblems for ranks 1-3 in addition to the tier row colours | spec §4 |
| **Letters**: header mail icon with unread badge as the home for non-urgent news; urgent alerts keep the existing open-world gate | concept 06, spec §4 |
| **Order letter** modal for a single bounty (torn-edge parchment, wax seal "Posted by") reachable from a poster; the board remains the overview | spec §4 |
| Weekly/All-time toggle with "resets in N days" **only if** a weekly window is implemented from KWC's own weekly data (the current `PvP.lua` keeps week keys); otherwise omit | spec §4 |
| Backlog (not in 3.0 parity scope): enemy-guild **Versus** banners, Shame/Kudos lists, Death list. Recorded as post-3.0 ideas; not promised | spec §10 |

Not adopted: bottom hanging tabs, points scoring, blood/horror styling.

## 4. Remaining research gaps
ElvUI and Details! screenshots, Tripwire/WarlordsPvP/Akk visuals (page text only), Wago/WowUp listings. Supply images and I will extend this file.
