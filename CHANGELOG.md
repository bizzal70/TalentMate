# TalentMate

## 1.12.5

- **Fixed: a long tree name ran into its points** at the top of the talent window (a shaman's Elemental Combat). When space is short, the trees show just the number.
- **Fixed: the points of each tree, under the progress bar, could run out of the window.** They now take two lines when they don't fit on one.

## 1.12.4

- **Fixed: "Show Wowhead's guides" could cover the last build's text** when you pick a build, with bigger text on a handheld. When space is short, the builds now show shorter text. Where a build comes from is still shown once you pick it.

## 1.12.3

- **Fixed: the controller's yellow arrow could float outside the window** when a list was scrolled with the mouse wheel or the scroll bar. The cursor now moves along to the nearest line you can see.

## 1.12.2

- **Easier to find in the game's addon list:** it now sits under one heading with the other addons, Bizzal's Forever Toolkit.

## 1.12.1

- **Fixed: with a controller connected, the chat box could lose the keyboard while you were typing,** and your next keys opened windows instead. The check that frees a stuck controller now waits until you are done typing.

## 1.12.0

- **New: How to use.** One short page with pictures: picking a build, finding your next talent, placing it and pressing Learn, and what happens when you level up. New players see it once, the first time they open TalentMate. Everyone can open it with **How to use** at the top of the window, or `/tmate how`.
- New file: needs a full restart of the game (not just /reload).

## 1.11.0

- **With a controller, nothing covers the talent trees any more.** What a talent does, why it's locked and what your build wants with it now show in a strip along the bottom of the window, as you move: your build on the left, what it does now in the middle, the next rank on the right. No button to press. A text too long for the strip has **X Details**.
- **Points you've placed but not saved yet say so:** a "+1" (or more) above the talent. Before, only the blue color told you.
- American spelling throughout.

## 1.10.2

- **Works with Bizzal's Forever Toolkit 0.10.0:** TalentMate tells the Toolkit's new "What should I do next?" list which talent comes next in your build.

## 1.10.1

- **Nothing is kept of deleted characters.** The backup of a deleted character's build choice is erased by itself. Your own builds stay.
- New file: needs a full restart of the game (not just /reload).

## 1.10.0

- **With a controller, tooltips no longer cover the window.** With room beside the window, the tooltip sits there. With no room, as on a handheld, the list stays clear and the line of button hints says **X Details**: X shows the tooltip under or over the row you're on, and keeps showing it as you move. X again puts it away. Here it starts shown, as a talent's text is what you came to read. X keeps its usual job when there is nothing to show.
- **The game's "Equipped" tooltip no longer lies on top of the window** unless you hold Shift or asked for details with X.

## 1.9.0

- **With a controller, the hints at the bottom of the window say what each button does right now,** and change as you move. The pictures match your controller: Cross and Circle on PlayStation, A and B on Xbox, Nintendo's own letters.
- The Copy to TalentMate button shows your controller's own picture for Y.
- New file: needs a full restart of the game (not just /reload).

## 1.8.6

- **Text no longer runs together with bigger fonts (seen on a handheld):**
  - A build's top line ("43% of levelers · Most popular · Recommended for you") wraps inside its card. It used to run off the window.
  - A locked row says what it needs once, over its first talent ("10 more"). The others keep their padlock. It used to read "10 more10 more10 more".
  - When "Keep my build" and "Show Wowhead's guides" don't fit side by side, Keep my build goes above. They used to overlap.

## 1.8.5

- Holding B a moment longer no longer counts as two presses: it went back a step, then closed the window.

## 1.8.4

- A talent's tooltip keeps the talent's name and your build's notes. The game rewrote the tooltip a moment after it opened, leaving it starting at "Passive".

## 1.8.3

- The minimap button's tooltip goes away when you press the button, so it no longer covers the window it opens (seen with a controller).

## 1.8.2

- The window's accent, the plan card and the minimap tooltip use the exact gold-brown the other addons use (they were a shade off).
- Under the hood: README's "More from this author" list now has all seventeen (it had eleven).
- Under the hood: when something inside the addon goes wrong, the error log keeps every answer the code was giving back (a function returning a gap, like 1, nil, 3, lost the 3).

## 1.8.1

- **Lighter in the background, smoother on a handheld:** TalentMate used to look at the game's talent window from three separate places, all the time. Now one look does it for all three, and only once the game has loaded that window (the first time you open your spellbook or talents in a session). Until then it looks at nothing. While the game's window is shut it looks twice a second instead of ten times; opening it is still caught at once, so it never flashes up.
- Edit Mode is now only checked while TalentMate's window is open (that's the only time it matters).

## 1.8.0

- **The small window works with a controller.** Opened with /tmate or the minimap button, the D-pad moves over its buttons and B closes it. When it opens by itself beside the game's talent window, the cursor stays in the game's window, where you spend the points.
- **The small window opens where you last dragged it.**
- **Copy to TalentMate with a controller:** while you look at the talents of a player of your class, Y presses it (the button then says "Y: Copy to TalentMate"). Its tooltip says so, and that /tmate copy does the same.
- **The big window stays where you put it when you change Size.** Its place is now kept the same on screen whatever its size. A place saved before is kept.
- **Clearer words:** the hint at the bottom says what Y presses now ("Y: Learn", "Y: Place the next point"), and after a talent reset chat says "your build's order is in /tmate".
- **Long messages at the bottom of the window are no longer cut off:** the button hints step aside while one shows.

## 1.7.1

- **Change build no longer drops your build.** In the small window and with **/tmate build**, it now opens the builds list and you keep following your build until you press **Choose** on another, the same as the big window. **Keep my build** (or B in the big window) goes back to it.
- **The backup of your build choice now belongs to one character only.** It was kept by name and realm, so a new character with the name of a deleted one could get its build. It is now kept by the character itself. Your existing backup moves over once, and only if it is for your class.

## 1.7.0

- **Talents in your build that you can't take yet look locked.** They are grayed, carry a padlock, and say above them what they need: "17 more" (points in that tree), "Lv 25", or "locked" (the talent before it first). Before, they looked as bright as the ones you can take now.
- Their tooltip starts that line with "Locked:".
- What you can take now is unchanged: a green border, and "Next" over the build's next point.

## 1.6.1

- **The controller cursor does less in the background:** it only looks the window over while a controller is in use, and once a second (not four times) while it stays on one button.
- **The controller recorder only notes things while a controller is in use.**

## 1.6.0

- **"Recommended for you" is back in the build picker**, in both Wowhead's guides and the players' picks, with the reason in plain words. TalentMate picks it in this order:
  1. The tree your points are already in ("your 3 points are in Retribution").
  2. With no points yet, the weapon you use, when a build is made for it ("you're using a shield", "a two-handed weapon").
  3. Otherwise, the tree most players of your class level with.

## 1.5.1

- **Spellbook and talents in a fight:** opened during a fight, the game's spellbook or talent window could stay invisible until the fight ended. It now always shows; after the fight TalentMate takes over the talents again as usual.
- **Smoother play:** TalentMate checks the game's talent window ten times a second instead of every frame (still at once when it opens or closes), and a burst of talent or spell changes is looked at once instead of once each.
- Errors from other addons cost less: TalentMate no longer reads the whole error trace for errors that aren't its own, and not again for the same error repeating.

## 1.5.0

- **Import a Wowhead talent calculator link.** Type **/tmate import** and paste a link from Wowhead's WoW Forever talent calculator. It becomes a build of your own, under Your builds.
- Links that carry a point order (most do) are followed in exactly that order, the same as the "Talent Order" Wowhead shows for the link. A link with only the talents gets an order worked out by TalentMate that the game allows.
- Only WoW Forever calculator links, for your own class. TalentMate checks every talent against your own talent tree and says plainly if the link names one your tree doesn't have.

## 1.4.0

- **Copy another player's talents.** Inspect a player of your class, open their talents, and press **Copy to TalentMate** (just below the game's window), or type **/tmate copy**. TalentMate keeps them as a build of your own and you can follow it like any other.
- The game shows only where their points ended up, not the order they took them in, so TalentMate works one out: the same order as its other builds for that tree where they take the same talents, and always one the game allows (enough points in the tree, every rank of a talent above an arrow first). Reasons come from TalentMate's other builds.
- **Your builds** is a third list in the builds list, after Wowhead's guides and the players' picks; the swap button goes round all three. Up to three per class (a fourth replaces the oldest, and it says so). **/tmate mine** lists them, **/tmate forget <number>** removes one.

## 1.3.0

- **Edit Mode:** while the game's Edit Mode is open, the place and learn buttons gray out and say "Close Edit Mode first." Changing talents then can upset the game's own windows.
- **The game's own "can talents be edited" check** is now asked too, and its reason shown beside the grayed buttons (in a fight, Edit Mode, or whatever the game says).
- **A backup of your build choice.** Each character's chosen builds are also kept in TalentMate's account-wide saved data. If a character's own saved data comes back empty (lost in a sync, or a game version that skipped loading it), TalentMate puts the build back at login and says so. A build you put down on purpose stays put down.

## 1.2.0

- **Wowhead's builds, first.** Every talent tree now has two builds: the one from Wowhead's WoW Forever leveling guide, shown first, and the players' pick TalentMate had before (from talentsforever.com and Method). The builds list shows Wowhead's three; a button swaps to the players' picks and back.
- Each Wowhead build follows its guide's own order, level by level. Where a guide gives only the final talents (Elemental and Restoration Shaman, Restoration Druid), the order is the one in the guide's own talent calculator link; where it stops early (Holy Paladin at 40, Balance at 53), the build says how the rest was filled. Every point has its own reason, and every build was checked to be learnable in that order.
- **Already following a build?** Nothing changes: you keep it. "Change build" shows the new list.
- Only Wowhead's Forever pages are used, never its Classic or other-version pages.

## 1.1.1

- **Your talents key opens TalentMate again**, as in 1.0.9 (1.1.0 left the game's window up instead).
- **B and the X close it properly.** They now press the game's own close button, just as the game's B does in its talent window, so the game's window closes too. No more two presses of the talents key to open it again, and nothing left open, unseen, to come up in a fight.
- The key binding from 1.1.0 stays: Key Bindings, AddOns, TalentMate.

## 1.1.0

- **The game's talent window is left alone.** Your talents key (or the controller menu's talents) now opens the game's own window, as it is. TalentMate no longer hides it behind its own, which is what caused the two presses to open talents again after closing TalentMate with B, and the stuck window in fights.
- **Open TalentMate on its own**: /tmate, the minimap button, the pop-up when a talent point arrives, or a key you choose in Key Bindings (AddOns, TalentMate).
- The "Game's window" button is gone: the game's window is now always just your talents key.

## 1.0.9

- **The game's own talent window no longer pops up in a fight.** TalentMate keeps the game's window open but unseen behind its own, and when a fight started it tried to bring it back. The game doesn't allow that in a fight, so the window could come up half-done and couldn't be closed until the fight ended. Now TalentMate leaves the game's window alone in fights and sorts it out once the fight is over.

## 1.0.8

- **No controller notes in chat, ever.** The test switch (/padlog) is gone, so the controller lines can't fill your chat any more, even if you had turned them on while testing. The record is still kept quietly in the saved data. Chat only speaks up if the controller really is stuck, to say how to free it.

## 1.0.7

- **No controller notes in chat.** The controller record is still kept quietly in the saved data, so a stuck controller can be tracked down. Type **/padlog on** to see the notes in chat as well, and **/padlog off** to hide them again.

## 1.0.6

- **Controller record, for testing:** while you test, the chat shows what the controller is doing: each button layer the game turns on or off and which code asked for it, the ring menu opening and closing, and this window taking the controller and letting it go. Every line is also kept in the saved data, and anything left stuck is saved with the lines before it. Type **/padlog off** to stop the chat lines (they are still kept) and **/padlog on** to see them again. TalentMate, MailMate, AuctionMate and BagMate all keep the record, and only one of them writes to chat.

## 1.0.5

- **TalentMate stands in for the game's talent window again**, the way MailMate, AuctionMate and BagMate do for theirs: the game's window is kept unseen, and the controller is handed to TalentMate with the game's own call. The game's window is never closed by TalentMate, which is what left the controller stuck. The talents key, or Talents in the ring menu, opens and closes TalentMate. If you close TalentMate with B, the next press of the talents key does nothing you can see (it closes the game's unseen window), and the one after opens TalentMate again.
- **Game's window** shows the game's own talent window at once, until you close it.

## 1.0.4

- **The controller no longer gets stuck after opening your talents.** TalentMate used to close the game's own talent window and take its place; an addon closing one of the game's windows can leave the controller with no X prompt and dead buttons until the screen is tapped. Now TalentMate opens over the game's window and closes when it closes, and never touches the game's window itself. Press B once to close TalentMate, and again to close the game's window.

## 1.0.3

- **Closed in a fight:** the game is told the window has gone as soon as the fight is over, which frees the controller's buttons and the yellow pointer (before, the screen had to be tapped).

## 1.0.2

- If the game still counts the window as open after it closed (which held the controller's buttons), it is let go of a moment later.

## 1.0.1

- **Y places the next point** (then Learn once they are all placed, then Use this set), and passes over a grayed-out button. Before, Y went to Learn even when there was nothing to learn, and the game took the press and closed the window.
- **The game's yellow pointer no longer stays on screen** after the window closes, holding the stick and D-pad until the screen was tapped.

## 1.0.0

- **A talent window of its own,** in place of the game's: the three trees, your build, the next point and why, and learning, in one window, for mouse, touch or controller.
- **Place points** one at a time or all in your build's order, or pick any talent yourself. Nothing is final until you press Learn; close the window before that and the points are put back.
- **The whole build to level 60,** one row per talent with the levels you get it at, and its talents marked on the trees.
- With dual specialization, a build for each set.
- **Y presses the green button** (Learn, or Use this set) from anywhere in the window. With a controller, the button Y will press shows a Y.
- The spellbook and other players' talents stay the game's. `/tmate window` brings the game's talent window back.
- **The D-pad goes where you look:** Up and Down keep to the same column, Left and Right to the same row, back the way you came returns you, and lists scroll row by row.

## 0.2.4

- **On CurseForge:** the first upload.

## 0.2.3

- **Opens with your talents only:** Forever's spells window also holds the spellbook and professions, and TalentMate popped up with those too. It now opens only when the talents themselves are showing (and stays shut if it can't tell). `/tmate frames` shows which part of that window the game reports, to check.

## 0.2.2

- The next-point card's line fits on a handheld's larger text ("Rank 2 of 2 · Protection tree"; it ran past the edge on the Legion Go).
- Sources show the site names only: "From Talents Forever and Method, checked 30 Nov 2026".

## 0.2.1

- **Builds checked again:** the 11 builds whose community order stopped partway were researched a second time across more Forever guides (Method, Warcraft Tavern, talentsforever's builds). Fixed: all three Warrior builds' later levels; Rogue Combat now ends with Cold Blood; Hunter Marksmanship keeps its pet (no Lone Wolf while leveling); Mage Fire now reaches Combustion; Priest Holy ends with Holy Binding; Druid Balance gets Moonkin Form at 40 (Moonfury is gone from Forever). Two talent descriptions were corrected (Enrage, Improved Shield Wall).
- **Tidier picker:** each tree shows how many of your class's levelers take it, the most popular is marked, and sources read "From Talents Forever and Method, checked 30 Nov 2026".
- The points per tree moved to their own line under the progress bar (they overlapped the title), and reasons no longer repeat the rank ("(1/2)").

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
