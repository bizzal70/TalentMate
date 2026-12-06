# TalentMate

Talent build advice for World of Warcraft: Forever. One addon, one repository: `bizzal70/TalentMate`.

## Workflow

Same as the other addons (see RangeShade's CLAUDE.md): no local `.git`, `python tests/run.py` against `tests/wow_stub.lua`, a `v*` tag releases via `.github/workflows/release.yml`.

## Data

- `data/<CLASS>.json`: the research, one file per class: builds (51 points, level 10-60, talent, tree, a reason per point in our own words), sources, and the class's talents per tree as "Name/max".
- `python tools/make_builds.py` writes `Builds.lua` from them and refuses a build that isn't 51 points at levels 10-60, goes over a talent's max rank, or names a talent not in the class's list. Never edit Builds.lua by hand.
- **Two builds per tree (1.2.0):** `kind = "wowhead"` (id `<class>-<spec>-wowhead`, from Wowhead's Forever leveling guides, shown first) and `kind = "players"` (the earlier talentsforever/Method builds). make_builds.py sorts them by tree, Wowhead first, and refuses a tree without both. The picker shows one kind at a time (`ns.PickList`, `ns.db.pickKind`). The user chose "Wowhead first" on 2026-12-06 and wants to watch comments for complaints.
- **Your builds (1.4.0, Mine.lua):** copies of inspected players' talents in `ns.db.mine[class]` (max 3), `kind = "mine"`, merged into `ns.BuildsFor`; order rebuilt by `ns.OrderPoints` (rows from posY spacing, 5 points per row, full prerequisite ranks; preference = the class's other builds for that tree). Inspect read via `PlayerSpellsFrame.TalentsFrame:GetConfigID()/GetTalentTreeID()` and `ns.ReadTree(configID, treeID)`; same class = same treeID. Copy button is our own frame anchored below the game's window (never parented to it). Not yet tried in game as of 2026-12-06.
- **Wowhead link import (1.5.0, Mine.lua `ns.ImportLink`):** `.../forever/talent-calc/<class>/<version><rank digits, '-' between trees>_t<n>/<order>`. Order: digit = tree (game order), lowercase letter = one rank of talent N, uppercase = every rank; alphabet `abcdefghjkmnpqrstuvwxyz` (no i/l/o); N = place in the tree by row then column, i.e. the game tree's own posY/posX order, so no Wowhead data ships. Worked out 2026-12-06 and checked on 4 links (research folder wh_link.py). tests/test_import.lua decodes the real Elemental link.
- Wowhead research, snapshots and audit scripts (legal_audit.py: every build learnable in order against Wowhead's talent data) live outside the repo in Documents/CLAUDE/Projects/TalentMate Research/. Guides need a real browser; never eval Wowhead's data feed, JSON.parse it.
- **Forever only.** Sources: Wowhead's Forever pages only (never its Classic/other-version pages), talentsforever.com (leveling orders, popularity, and its talent export read from client build 1.60.1.70755) and Method's wow-forever guides. Never Classic data (the user: they are different games).
- First research 2026-11-30. Where a source's order stopped (Warrior and Rogue at 39, Mage Frost at 39) the rest is derived from the most-taken talents; those builds say `order = "derived"` and explain in `notes`.

## How it works

- `Talents.lua` reads the character's talents from the trait system (C_Traits: config, tree, nodes, entry, definition name; the tree's groups are the three trees), else GetTalentInfo. Unverified in game (2026-11-30): `/tmate scan` shows what it read.
- `Plan.lua`: step N of a build is done when the character has as many ranks in that talent as the build has given it by step N; the first step not done is the next point. Names matched ignoring case and punctuation, else a unique near spelling.
- The game's talent window is watched (polled), never hooked or anchored to (gamepad mode blocks addons that touch Blizzard frames).

## The window (1.0)

`Tree.lua` reads and changes the trait config; `House.lua` is the shell, `HouseTree.lua` the trees, `HousePlan.lua` the build. The game's PlayerSpellsFrame waits see-through and is closed when it opens on your own talents out of combat; spellbook, inspecting and combat stay the game's. Never HideUIPanel it: since 1.1.1 B (TalentMateHouseBack) and the X are SecureActionButtons (type=click, clickbutton=PlayerSpellsFrame.CloseButton), the same thing the game's own gamepad Back does (Blizzard_PlayerSpellsFrame.lua: `self.CloseButton:Click()`), so the close is the player's, not tainted. 1.1.0 (leave the game's window alone, own key only) was rejected by the user. Points are staged, then committed by Learn. The test recorder (Debug.lua, tools/state.py) is on the branch `test-recorder`; `tests/run.py` fails when any of it is here. A `v*` tag uploads to CurseForge.
