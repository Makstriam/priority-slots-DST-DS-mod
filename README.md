# Priority Slots - Tidy Inventory

![Priority Slots - Tidy Inventory](images/title.jpg)

A mod for **Don't Starve Together** and single-player **Don't Starve**. Bind an item to a slot once, and it keeps coming back there: when you pick it up, craft it, swap tools or take your armor off.

![Picking items up with and without the mod](steam/pickup.gif)

[Watch the video](https://youtu.be/AZ9D-GRiOcQ)

## Install

| Game | Steam Workshop | Source |
|---|---|---|
| Don't Starve Together (client-only, works on any server) | [Subscribe](https://steamcommunity.com/sharedfiles/filedetails/?id=3864126821) | [`dst/priority_slots`](dst/priority_slots) |
| Don't Starve, Reign of Giants, Shipwrecked, Hamlet | [Subscribe](https://steamcommunity.com/sharedfiles/filedetails/?id=3866055203) | [`ds/priority_slots`](ds/priority_slots) |

To install by hand, copy the `priority_slots` folder of your game into the game's `mods` folder.

## Controls

| Keys | Action |
|---|---|
| Hold R + left click | Bind the item to the slot |
| Hold R + right click | Remove the last binding |
| Tap R | Take the previous item |
| X | Put everything into its own slots |

All keys can be changed in the mod settings.

## Features

- Several items can share one slot: take one, and the next one moves into its place.
- One item can have several slots.
- Backpack slots work too, and each type of backpack has its own bindings.
- Bindings are saved separately for each world.

## Code

Both versions have the same structure in `scripts/ps`:

| File | What it does |
|---|---|
| `router.lua` | Decides which slot an item should go to. Identical in both versions |
| `containers.lua` | Reads the inventory and the backpack |
| `mover.lua` | Moves items |
| `events.lua` | Reacts to pickups, equipping and other changes |
| `hands.lua` | Remembers the previous item |
| `store.lua` | Saves bindings |
| `ui_*.lua` | Slot frames, mouse and keys, settings screen |

## Credits

Made by Makstriam. Inspired by the Save Equipment Slots mod.

This is a fan-made mod. Don't Starve and its artwork belong to Klei Entertainment.
