# TalentMate

Talent build advice for World of Warcraft: Forever. One addon, one repository: `bizzal70/TalentMate`.

## Workflow

Same as the other addons (see RangeShade's CLAUDE.md): no local `.git`, `python tests/run.py` against `tests/wow_stub.lua`, a `v*` tag releases via `.github/workflows/release.yml`.

## Data

- `data/<CLASS>.json`: the research, one file per class: builds (51 points, level 10-60, talent, tree, a reason per point in our own words), sources, and the class's talents per tree as "Name/max".
- `python tools/make_builds.py` writes `Builds.lua` from them and refuses a build that isn't 51 points at levels 10-60, goes over a talent's max rank, or names a talent not in the class's list. Never edit Builds.lua by hand.
- **Forever only.** Sources: talentsforever.com (leveling orders, popularity, and its talent export read from client build 1.60.1.70755) and Method's wow-forever guides. Never Classic data (the user: they are different games).
- First research 2026-11-30. Where a source's order stopped (Warrior and Rogue at 39, Mage Frost at 39) the rest is derived from the most-taken talents; those builds say `order = "derived"` and explain in `notes`.

## How it works

- `Talents.lua` reads the character's talents from the trait system (C_Traits: config, tree, nodes, entry, definition name; the tree's groups are the three trees), else GetTalentInfo. Unverified in game (2026-11-30): `/tmate scan` shows what it read.
- `Plan.lua`: step N of a build is done when the character has as many ranks in that talent as the build has given it by step N; the first step not done is the next point. Names matched ignoring case and punctuation, else a unique near spelling.
- The game's talent window is watched (polled), never hooked or anchored to (gamepad mode blocks addons that touch Blizzard frames).

## The window (1.0)

`Tree.lua` reads and changes the trait config; `House.lua` is the shell, `HouseTree.lua` the trees, `HousePlan.lua` the build. Since 1.1.0 the game's PlayerSpellsFrame is never touched (no hiding, scaling or closing): the stand-in approach left the game's window open unseen after B, needed two presses, and in 1.0.8 came up mid-fight. TalentMate's window opens on its own (/tmate, minimap, toast, Bindings.xml key). Points are staged, then committed by Learn. The test recorder (Debug.lua, tools/state.py) is on the branch `test-recorder`; `tests/run.py` fails when any of it is here. A `v*` tag uploads to CurseForge.
