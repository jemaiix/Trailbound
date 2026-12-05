# Trailbound

**Quality-of-life tools for World of Warcraft: Forever. Made by Jemai.**

Trailbound brings everyday helpers into one addon: manage junk, check your alts' gold and inventory, plan training and crafts, track your progress, and arrange the displays you use. A shared brown-and-gold interface keeps the options and addon windows consistent.

Open **`/tb`** or **`/trailbound`** to choose the features you want. The settings are grouped by what you are doing, with a search field to help you find individual options.

## Features

### Bags, vendors and characters

- Account gold totals and saved views of your characters' bags and banks.
- Junk lists, vendor selling and manual removal of items from the junk list.
- Bag movement from the header and a reagent drawer flush under the combined backpack. Both can be switched off under **Bags, banks & vendors**.
- Remembered full-name mail recipients.

### Quests, training and professions

- Configurable quest acceptance, turn-in and vendor helpers.
- Class spell and profession recipe catalogues, including level or skill requirements and trainer costs when recorded.
- Compact crafting profit estimates inside supported profession windows: material costs, vendor returns and estimated auction proceeds after fees.
- Material searches with the quantities needed for a craft.
- Gathering reminders, minimap node icons and additional highlights where the client exposes the required information.

### Combat and recovery

- Customizable weapon and wand swing timers with smooth progress.
- Mana recovery and food/drink timers, with an on-screen reminder when Well Fed has under two minutes left.
- Buff and class reminders, plus timed notices for supported important buffs received from other players.
- Configurable action rings with character-specific bindings and macros you can place on action bars.

### Experience, travel and interface

- A compact experience display with rested XP and completed-quest XP estimates.
- A movable level-times window showing recorded milestones in total `/played` time.
- Flight-path timing that learns routes as you fly them.
- Edit mode for arranging Trailbound displays, plus movement for supported game windows.
- Chat appearance options, shorter channel labels, class/race icons and copyable URLs.
- Saved addon profiles, minimap options and other interface conveniences.

## Installation

Trailbound targets **WoW: Forever**, interface **16001**. Compatibility with other WoW editions is not established.

1. Download a Trailbound release ZIP and extract it.
2. Place the `Trailbound` folder inside your game's `Interface/AddOns` directory.
3. Confirm the layout is `Interface/AddOns/Trailbound/Trailbound.toc` rather than an extra nested folder.
4. Restart the game if this is a new installation, enable Trailbound in the addon list, and open `/tb`.

For an existing installation, replace the addon files and use `/rl` or `/reload`.

**Upgrading from ForeverAssist:** keep the small, metadata-only `ForeverAssist` folder enabled while migrating old characters. It imports their existing saved data; it does not run the old addon. Log into each old character and log out normally before removing that migration folder. Do not run the old full ForeverAssist addon alongside Trailbound.

## Useful commands

| Command | Opens or performs |
| --- | --- |
| `/tb` or `/trailbound` | Main options |
| `/tb edit` | Toggle display edit mode |
| `/tb rings` | Action ring editor |
| `/tb levels` | Toggle the level-times window |
| `/tb gold` | Gold report |
| `/tb bags` | Saved account inventory |
| `/tb bank` | Bank window |
| `/tb professions` | Profession catalogue |
| `/tb junk` | Junk manager |
| `/tb profiles` | Addon profiles |
| `/tb version` | Installed version information |

The `/rl` shortcut reloads the interface when that command has not already been claimed by another addon or the client.

## Prices and saved information

Auctionator and TradeSkillMaster are **optional** price sources. Trailbound can also use prices it remembers from auction-house observations and vendor reagent costs learned at merchants. Unknown prices remain unknown; profit figures are estimates, not guaranteed sale results.

Account inventory and gold displays use saved character records. Log into each character to update its information; offline bags and banks are snapshots rather than live views. Visit trainers to record prices and requirements. Level history starts with milestones Trailbound can actually observe, and flight estimates improve after completed trips.

Your settings, character records and remembered prices are saved by WoW under **`WTF`**, separately from the addon files. The release ZIP does **not** include the author's character saves or personal settings. Back up your `WTF` folder before manually changing saved data.

## Beta status and feedback

Trailbound is being developed against the Forever beta. Client updates and other addons can affect individual features.

When reporting a problem, include your Trailbound version (`/tb version`), the steps to reproduce it, any Lua error text, and a screenshot when the issue is visual. Mention other addons that modify the same window.

## 1.8.61 additions
- Lockboxes: right-click to pick in bags and trade; tooltips show the required Lockpicking skill.
- Mage scrolls: right-click an untranslated "Scroll: ..." in your bags to decipher it with Comprehend Scroll.
- Mage mana gem reminder (click to conjure) and a leveling Well Fed reminder (hidden at 60).
- Junk manager opens when bags are full while looting, with a delete-lowest-value-and-loot button.
- Warning at 3 free bag slots; five-second rule only for spells that cost mana.
- Node icons: far cheaper scanning, placed where the client reports each node.
- Chat defaults, click-through swing timer, external buff notices off by default.
- Optional Trailbound bag window (off by default, Bags settings): search, sort and the reagent bag inside one window.

## 1.8.68 additions
- Flight times: reference times for most routes, exact learned times still win; estimates on the flight map tooltips.
- Completed-quest XP in the XP tooltip is sorted highest first.
- Profession catalogue no longer opens at class trainers; level times window shows days and is click-through unless Shift or edit mode.

## 1.8.71
- Item tooltips list bag and bank counts for this character and every other character on the account.
- Auto-accept stops retrying quests the game refuses (e.g. full quest log).

## 1.8.72
- A round minimap is no longer touched unless it was made square first.
- The client's own reagent bag window is closed on Shift+B; only the addon's reagent drawer is used.
- Rogue poison reminder (click to apply from your bags).
- Automatic repair at vendors (Bags, banks & vendors): own gold, optionally guild funds; Shift skips it.
- Hunter ammo reminder when fewer than 200 arrows or bullets are left.
- Item tooltips also count items waiting in each character's mailbox (saved when the mailbox is opened).
- Adds a sort button to the combined bag on characters where the client's cleanup button is missing.

## 1.8.76
- Vendors: shift-click an item and choose any quantity; it is bought as several stacks.
- Mail: Ctrl+right-click an item in your bags with the Send tab open attaches every stack of it.
- Junk manager shows the combined value of everything listed; level times hide at level 60.
- Auction house: Search mats also searches the crafted item. Train all shows the total cost on hover.
- Camp item tooltips show the buff they give. Lockbox tooltips no longer repeat the skill requirement.

## 1.8.77
- Fix: bags could refuse to open in combat. The addon no longer calls the client's own bag anchoring code (which can taint it); the reagent drawer lift and bag reset now move the bag's own anchor instead.
- The fallback sort button now sits next to the bag's search bar.
- Fallback sort button: fixed spot inside the frame, right of the search bar.

## 1.8.80
- Sleeping bag reminder stops at level 60.
- Gossip auto-select ignores guards and information NPCs (only vendors, banks and trainers with few options).
- Fallback sort button: no tooltip, created at login and shown as soon as the bag opens.

## 1.8.81
- Hunter ammo reminder: ammo type read from the weapon class and type name (guns use bullets), with a fallback to the equipped ammo. `/tb ammo` shows what it detects.
- Bank window gets the same fallback sort button when the client's cleanup button is missing.

## 1.8.83
- Other characters' bags, banks and tooltips show first and second name; realms show as PvP / PvE / RP / RP-PvP.
- Junk manager: delete works in combat; selling sends items in batches (much faster).
- Level times window handles Shift/drag in combat; sort buttons are rechecked when combat ends.

## 1.8.84
- Fix: shift-click vendor quantity prompt errored on clients without GetMerchantItemInfo (now uses C_MerchantFrame.GetItemInfo).

## 1.8.85
- Banker auto-open restored: bankers are matched by option text; the old icon match was actually the flight master icon (it also caused guard/flight master auto-picks).

## 1.8.86
- Square minimap: the stray round blob-ring circle is switched off while the map is square (restored when it is not).

## 1.8.87
- Flight masters auto-open the flight map again (own option, `/tb taxi`).
- The reagent drawer is sized to the equipped reagent bag.

## 1.8.88
- Innkeepers no longer auto-open their vendor window (other vendors still do).
- Settings now explain that holding Shift while talking to an NPC overrides the auto-open options.

## 1.8.89
- Space-bar fishing (Fishing page in settings, `/tb fish`): with a fishing pole equipped, Space applies a lure from the bags if needed, casts, and reels in; other weapons leave Space alone.

## 1.8.90
- Fishing: louder sound mix while a fishing pole is equipped (restored afterwards).
- Options search finds individual settings and notes with synonyms and typo tolerance, shows results, and highlights the setting it jumps to.

## 1.8.92
- Fix: gathering scanner no longer runs in instances/battlegrounds and can no longer error every tick (protected speed value, restricted nameplate tables).
- Profession recipe list shows only the better of vendor profit or AH net per recipe (tagged V or AH).

## 1.8.92
- Arenas and battlegrounds: Tab targets enemy players only (zone-based, normal Tab in PvE). `/tb pvptab` toggles.
- Optional automatic spirit release in battlegrounds (`/tb release`; Shift skips; never with a Soulstone).
- Character window: item levels on equipped items, average item level, enchants shown / "No enchant" flagged at max level.
- Druid: Thorns reminder is hidden while a warlock's Fire Shield is on you.

## 1.8.93
- Battlegrounds/arenas: the node scanner's nameplate events and sparkles do nothing inside instances; the reminder ticker and gameplay ticker pause for 30s after repeated errors instead of spamming.

## 1.8.94
- Battlegrounds/arenas: the minimap compaction, square-map and blob-ring code no longer touches Blizzard's minimap layout inside PvP instances (suspected source of the tainted "iterate a table" error loop).

## 1.8.95
- Battlegrounds/arenas: chat message hooks and the sender filter are removed inside PvP instances (fixes "string conversion on a secret string"); restored on leaving.
- Options window: navigation no longer overlaps (heading and entries re-spaced, taller window), window is drawn above other panels.
- Character names: first + second name detected from more sources; `/tb names` prints what the client reports. Alts need one login to save their full name.
- Reagent drawer is built when bags open in combat; only the bag lift waits for combat to end.

## 1.8.96
- Settings that need a UI reload (square minimap, minimap spacing/mail icon, minimap addon icons, stance bar, draggable bags) now pop up a "Reload UI" prompt when changed.

## 1.8.97
- Buff reminders read "does not stack with ..." from the buffs already on you (camp buffs such as Enchanted Lute vs Mark of the Wild, Mana Well vs Blessing of Wisdom, Fish Bowl vs Blessing of Kings, Fire Shield vs Thorns) and stop nagging for the covered buff; Paladin blessing suggestions respect them too.
- Character window: neck enchants are checked; the average item level now sits on its own frame above the 3D model so it is visible.

## 1.8.98
- Character window: average item level moved next to "Level 60 Priest" in a frame above everything else; weapon-slot enchant text sits under the weapon slots instead of overlapping. `/tb ilvl` prints diagnostics.

## 1.8.99
- Rogue poison reminder: right-click it (or `/tb poisons`) to list every poison in your bags and apply any to main hand or off hand.
- Saved-character labels now read "Name (60 Priest) - Server" with class colour; server name read from more sources (`/tb names` prints them).
- Profession windows: new "All crafts" button opens a list of every craft sorted by profit (vendor and AH net), priced from TSM market values when TSM is loaded.

## 1.9.0
- Saved bank view: free slots are shown (this tab and whole bank, plus a count on each tab button), every slot is drawn as a bordered slot with quality-coloured borders, and the grid sits in an inset panel like the real bank.

## 1.9.1
- Saved bank view: header shows only whole-bank free slots; free slots now show a visible empty-slot icon on a lighter slot.

## 1.9.2
- Saved bank view: new "All tabs" view (default) shows every bank tab in one grid; individual tabs still available.

## 1.9.3
- Battlegrounds: the buff tracker looped over aura-change event payloads that the client marks as inaccessible to tainted code (every aura update in a battleground raised "attempted to iterate a table that cannot be accessed while tainted"). All such loops now use a proper accessibility check (canaccesstable) and are protected.

## 1.9.4
- Reverted the battleground workarounds that did not help: the square minimap, minimap layout and chat hooks work normally inside battlegrounds/arenas again.

## 1.9.50

- Faster profession window (and other windows) with TradeSkillMaster loaded: the TSM window search no longer re-reads every large window's contents several times per second (windows judged not to be TSM are skipped for five seconds), and a Blizzard window now stays hidden for at most 0.3 s while waiting for a TSM window, instead of 0.8 s.

## 1.9.49

- TSM window hiding reworked: only the matching Blizzard window is faded (a TSM mail window no longer hides the profession window; the kind is read from the TSM window's tab labels), and a Blizzard window is hidden the moment it opens instead of flashing for a moment first (it is released after under a second if no TSM window appears).

## 1.9.48

- TSM window hiding: every frame is now checked on its own with error protection. A single frame the game restricts (secret name or size) used to abort the whole search, which stopped the feature and the `/tb tsmdebug` output. `/tb tsmdebug` now also prints the last error and how many frames it scanned.

## 1.9.47

- TSM window detection fixed: the "WoW UI" text is a label inside the button, so the search now reads labels as well as button text and looks deeper. The Blizzard window is kept faded on every tick (in case the game resets it), and the feature no longer depends on the addon name being detected.

## 1.9.46

- TSM windows are now also recognised by the "WoW UI" button in their title bar (their frames are not reliably named), so the Blizzard profession/auction/mail window fades while a TSM window is open. `/tb tsmdebug` reports what it found.

## 1.9.45

- While a TradeSkillMaster window (auction, crafting or mailing) is open, the matching Blizzard window is made invisible (not closed, since TSM needs it underneath), so you do not see two of them. Anything Trailbound adds inside those windows fades with them. TSM windows are recognised by their frame names; `/tb tsmdebug` lists what it sees and `/tb tsmhide` turns the feature off.

## 1.9.44

- Pinned slot windows now show the item's cooldown (spiral and countdown, e.g. a trinket on cooldown), and the swap pop-up shows cooldowns on the items from your bags too.

## 1.9.43

- Character window: the swap pop-up for the main hand, off hand and ranged slots now opens upward instead of to the side.

## 1.9.42

- The swap pop-up direction setting now only applies to pinned windows. The character window's own slots always open the pop-up toward the middle, as before.

## 1.9.41

- Right-click a pinned slot window for a small menu with its own size slider and pop-up side (Same as settings / Automatic / Right / Left / Up / Down). The settings page values are now the defaults for windows that have no setting of their own. The settings page also explains pinning and these options.

## 1.9.40

- Pinned slot windows: new "Pinned window size" slider (PvP & character settings).
- Swap pop-up direction: a button in the same settings page cycles Automatic / Right / Left / Up / Down. Automatic opens toward the middle of the character window, and for pinned windows toward whichever side of the screen has more room.

## 1.9.39

- Gear swap pop-up only lists armor your character can wear (cloth/leather/mail/plate by class and level, shields and class relics too). Weapons are not filtered by proficiency.
- The pop-up now starts with an empty "Unequip" slot that moves the equipped item into your bags (also queued during combat).
- Alt+right-click an equipped item slot in the character window to pin it as its own small window. Drag to move; pinned windows snap together edge to edge; hover one for the same swap pop-up; Alt+right-click it to close. Positions are remembered.
- Trade and mail: after right-clicking an item into a trade or mail attachment, right-click the same spot again to add the next copy of that item from your bags, once per click. `/tb multisend` turns this off.

## 1.9.38

- Fixed the gear swap pop-up not appearing: the client has no global `GetItemInfo`, so the bag scan errored on every hover. It now uses `C_Item.GetItemInfo`.

## 1.9.37

- Gear swap pop-up: more robust item detection (falls back to other item info calls), the slot hooks are re-applied whenever the character window updates, and a new `/tb flyoutdebug` command reports what it sees (slot buttons hooked, hovers seen, candidates per slot, last error).

## 1.9.36

- Gear swap pop-up now also works on shirt and tabard slots.
- In combat you can still pick an item in the pop-up: the slot shows "Queued" and the item is equipped automatically when combat ends (several slots can be queued at once; if the item left your bags, you get a message instead).

## 1.9.35

- Gear swap pop-up on the character window (C): hover an equipped item and a small panel opens beside it with the matching items from your bags (sorted by item level, with the level shown on each icon, full tooltip on hover). Click one to equip it in that slot. Not in combat. Turn it off under PvP & character.

## 1.9.34

- Search in the saved bank window: type an item name (or item ID) in the new search box. Matching items get a yellow glow and the rest dim; tabs that hold a match are marked. A line at the bottom lists every saved character that has the item, with how many are in their bags and bank.
- The saved window can now show another character's bags as well: use the "Showing: Bank / Bags" button next to the character picker.

## 1.9.33

- Fixed left-click and drag on items in the reagent drawer: the click handler ran on both mouse press and release (added in 1.9.18 for the secure right-click), so a left click picked the item up and immediately put it back. It now acts only on release.

## 1.9.32

- Salt Shaker reminder made more robust: it now also understands cooldown data returned as a table. `/tb crafts` shows why a Salt Shaker / Mooncloth / Arcanite reminder is or is not showing (item in bags, cooldown, profession skill, capital city).

## 1.9.31

- Object sparkles redone: a ring of lights chases around the herb / ore, sparks orbit the other way, stars twinkle on the ring and a pulse radiates outwards. It now sits around the object instead of below it, with a Sparkle height slider in Professions > Herbs and mining nodes if it needs nudging for your camera. Quest objects get the effect too (blue instead of gold).

## 1.9.30

- Leveling path window redone: smaller (three rows of icons), each icon is cut out cleanly and drawn by the addon with its own frame and level number instead of one big screenshot. Tooltips show the level, which point of the talent it is and whether it is taken, current or coming up. Icons already taken are dimmed and the current talent has a green outline. A Hide / Show button in the title bar collapses the window to a slim bar (remembered).

## 1.9.29

- Buff reminders: the Lodestone camp buff now covers Blessing of Might for paladins (camp buffs are variants of class buffs and do not stack with them). Camp-buff tooltips are also read more widely (stack / replace / override / variant wording). `/tb buffdebug` lists your buffs and the stacking text the addon read from each.

## 1.9.28

- Leveling path: the outline was one talent too far ahead. It now marks the talent for your latest spent point (level + Talented ranks), or the next talent to take when you have unspent points.

## 1.9.27

- Characters that share a first name but have different second names are now kept apart: saved bags, bank, gold, item tooltips (account items), the Forget character button and the Mooncloth/Arcanite recipe memory no longer match characters by first name alone. Saved records only count as the same character when the full name matches (or the game GUID, which is used whenever available).

## 1.9.26

- Leveling path: tries to read the Talented rank automatically from the Legacy system (Y window) so no command is needed. `/tb pathdebug` lists the Legacy functions the client exposes and which one gave the rank. `/tb talented N` remains only as a last-resort fallback.

## 1.9.25

- Leveling path: understands the legacy talent "Talented" (up to 5 ranks, talent points start at level 5 instead of 10). The outline marks the next talent after the points you really have (level - 9 + Talented ranks, minus unspent points when the client reports them). Talented is detected from the talent trees when possible; otherwise set it with `/tb talented 0-5`. `/tb pathdebug` shows what the client reports.

## 1.9.24

- Leveling path: reads the talent points you have actually spent in the talent trees. The green outline now marks the next talent to take after your spent points (not just your level), the panel shows the points spent, and the build matching your most-used tree is preselected when you have not chosen one. If the client cannot report points it falls back to your level.

## 1.9.23

- Leveling path: pictures now assigned as you specified (Rogue Combat, Druid Feral, Hunter Beast Mastery, Mage Arcane / Frost AoE / Frost, Paladin Retribution, Priest Shadow 10-39 and 40-60, Shaman Enhancement, Warrior Protection, Warlock Affliction / Demonology).

## 1.9.22

- The leveling path panel now also opens for classes that have no picture yet (currently Shaman) and says so, instead of staying hidden.

## 1.9.21

- Fixed the Mooncloth / Arcanite Bar reminder showing for characters without the profession: it now also requires Tailoring (230+) or Alchemy (275+) on the character.
- Leveling path: also recognises the combined spells window, and `/tb pathdebug` reports why the panel is not showing. Classes without a picture (currently Shaman) show no panel.

## 1.9.20

- New: while you are below the maximum level, opening the talent window (N) shows a suggested leveling path beside it, with the talent to take at your current level outlined. Classes with several builds get a build selector; the priest path has a 10-39 picture and a second one for the respec at 40. The pictures live in Media/Paths and the class/build mapping is the PATHS table at the top of TrailboundPaths.lua. Switch it off with the new PvP & character option or `/tb path`.

## 1.9.19

- Vendor junk sale: added `/tb sellcheck` (run at an open vendor) that shows why items are skipped, and the sale now reports it when the game blocks the sell call instead of silently doing nothing.

## 1.9.18

- Reagent drawer: right-click (sell at a vendor, use, post) now works. The slot buttons only listened for mouse-up, but the game acts on mouse-down by default, so the click was never delivered. They now listen to both and use the secure item action for the slot.

## 1.9.17

- Capital-city cooldown reminder now also covers the Leatherworking Salt Shaker (shown when the shaker is in your bags and off cooldown).

## 1.9.16

- New reminder: in a capital city, a Mooncloth (tailoring) or Transmute: Arcanite Bar (alchemy) icon appears when that cooldown is ready and the character knows the recipe. Recipes are remembered when the profession window is opened. Switch it off in Reminders: "Capital city: Mooncloth / Arcanite Bar cooldown ready".

## 1.9.15

- Reagent drawer: fixed "tried to call the protected function SetFrameLevel()" when opening bags in combat. The drawer holds secure buttons since 1.9.11, which makes it a protected frame, so it is no longer moved, re-levelled or hidden during combat (its contents still update).

## 1.9.14

- Fixed a Lua syntax error in the chat options text introduced in 1.9.13.

## 1.9.13

- Saved characters: the server is now taken only from values that name a server type (PvP, PvE, RP, Hardcore, Normal) and remembered account-wide, so two-word character names no longer show their second name as the server.
- Clickable URLs in chat are back, added through the game's chat-filter list so no chat window function is replaced (the filter is off inside battlegrounds/arenas). Class/race icons and short channel names stay removed: they cannot be added without replacing the chat window's AddMessage, which caused the battleground errors.

## 1.9.12

- Battlegrounds: Trailbound no longer replaces any chat window's AddMessage function or adds a chat sender filter. Writing to that Blizzard chat field marks it as addon-tainted for the whole session (restoring it does not undo this), so when the game printed "N players have joined the battle" its chat code ran tainted and then failed on the restricted roster, over and over. This is the most likely cause of the battleground error flood and repeated chat lines.
- Removed the chat class/race icons, short channel names and automatic clickable URLs (they depended on that replacement). Font size, no-fade, line spacing, Ctrl-click link copy and /copychat remain.

## 1.9.11

- Reagent drawer: right-click now uses a secure button, so reagent-bag items can be used, sold and posted at the auction house (the previous addon-side call was blocked by the game, causing "action blocked" errors). Buttons are no longer repositioned in combat.

## 1.9.10

- Removed the "Hide stance / shapeshift bar" option. Hiding that Blizzard frame caused a flood of Lua errors in battlegrounds. If you had it on, the bar returns to normal after the reload.
- Reverted the 1.9.6-1.9.9 battleground workarounds (they did not address the cause).

## 1.9.5
- Buff reminders now update in combat: a reminder fades as soon as you cast its spell (or the buff shows up), instead of waiting until combat ends. The full re-layout still happens out of combat.
