# TalentMate

## 0.2.0

- **One build for each talent tree:** pick the tree you want (for a Paladin: Holy, Protection or Retribution), listed in the game's tree order. All nine classes have a build for all three trees, from Forever community guides.
- **Respecs start over:** reset your talents and TalentMate notices, starts your build over from its first point for the points your level gives, says so in chat, and opens with every point to spend in order ("Talents reset: starting Frost leveling over at level 32, with 23 points to spend"). Switching between dual-spec talent sets isn't taken for a respec.
- **A slicker window:** each talent's own icon (large on the next-point card, small on every line), rank pips like the game's (gold for ranks you have, green for the one to take), a green edge on the card while a point is waiting, a bar for how far through the build you are, and points per tree against the build's ("Frost 18/46"). The tree picker shows each tree's icon.
- **A pop-up when a point arrives** (or after a respec): the talent's icon, what to take and why, at the top of the screen. Click it for TalentMate; it fades by itself. Off with `/tmate toast`.
- **Several points at once:** whenever more than one point is waiting, the window lists all of them in the build's order, a talent's ranks in a row on one line ("Improved Frostbolt to 5/5"), in two columns when the list is long.

## 0.1.0

- **First version.** Pick a talent build for the class you're playing, and TalentMate says which talent to take with each new point, and why.
- **Builds from World of Warcraft: Forever community guides:** two leveling builds per class (the most popular), one point per level from 10 to 60, each with a short reason. Each build names its sources and when they were checked. Forever only: nothing comes from Classic.
- **Follows what you've actually spent:** the next point is the first one of the build you haven't taken, whatever you did before. Points spent outside the build are pointed out, never undone, and the advice carries on from where you are.
- **Opens beside your talent window** (and closes with it), says the next talent in chat when you level up, and the minimap button shows how many points are waiting.
- Checks each build against your own talent tree, and says if a talent isn't there by that name (`/tmate check`); `/tmate scan` shows what the game reports.
