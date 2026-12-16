<!-- DRAFT for the public release. Not the live README yet. -->

# Smart AI

**AI that can actually fight inside buildings, bunkers and tunnels.**

Arma's own AI gets lost indoors, especially in modded buildings and Eden compositions with no AI paths. Smart AI fixes that for the groups you choose. It maps the floors itself, then walks its men through doors, up stairs, over low walls and around corners, and has them clear rooms and hunt players down.

- **Zeus-driven.** Right-click any AI group and pick an order. No scripting.
- **Server-side.** Players don't need the mod.
- **Works on anything.** Vanilla, CUP, OPTRE, your own compositions. If a man can stand on it, the AI can map it.

<!-- TODO: GIF here: a squad stacking on a door and clearing a room -->

## What you need

| | |
|---|---|
| **Required** | [CBA_A3](https://steamcommunity.com/sharedfiles/filedetails/?id=450814997) |
| **For the Zeus menus** | [Zeus Enhanced (ZEN)](https://steamcommunity.com/sharedfiles/filedetails/?id=1779063631) |
| **Optional** | ACE (real breaching charges, flashbangs), Advanced Vault System (proper climbing animations), LAMBS Danger (works alongside) |

Load Smart AI on the **server** (or on your own game if you host) and on the **Zeus's** game. Players don't need it, unless the mission was saved with Smart AI modules in it (see [Letting players join without the mod](#letting-players-join-without-the-mod)).

## 5-minute setup

### As Zeus, in any mission

1. Start the mission with Smart AI, CBA and ZEN loaded, and open Zeus.
2. Place an AI squad next to a building.
3. Right-click the building > **Smart AI > Walk network > Scan area here...** and pick a radius that covers it (35 m is fine for a house). Wait for "Area scanned" in Zeus chat. A big structure takes a few seconds.
4. Select the squad, right-click the building > **Smart AI > Make smart**.
5. Right-click the building again > **Smart AI > Orders > Clear this building**.

Watch them open doors and work room by room. (For a door stack and one-by-one entry, use **Make breaching squad** instead of Make smart.) Use **Walk network > Show / hide walk network** to see what they think is walkable.

To hand a group back to normal Arma AI: right-click > **Smart AI > Back to normal AI**.

### As a mission maker, in Eden

For your own compositions, map the building ahead of time ("bake" it) so nothing is scanned during the mission:

1. **Systems > Modules > Smart AI > Walk Network (baked)**. Place it in the middle of the structure.
2. In its attributes, set the **Radius**, **Height above** and **Depth below** so the rings cover the whole structure.
3. **Tools > Bake Smart AI walk networks.** Wait for 100%. The baked network is drawn so you can check it.
4. Save the mission.

That's it. In the mission, any smart group inside that area uses the baked network straight away.

## How it works, in plain words

### The walk network

Think of it as a map of the floor that the AI draws for themselves.

Smart AI drops a grid of invisible lines straight down through the area, about 75 cm apart. Every place a line lands on a floor with enough headroom above it becomes a "standing point": ground, each storey, rooftops, tunnel floors. Points that can't be reached from the ground are thrown away (the tops of walls, the outsides of roofs).

Then it groups those points into **spots**, patches of floor a few metres across that a man can cross in a straight line. Spots are joined by **links**, and each link says how to get across:

| Colour in the network view | Link | What the AI do |
|---|---|---|
| Green | Walk | Just walk |
| Yellow | Door | Stop, open the door, look through |
| Cyan | Climb | Climb up (with AVS animations if loaded) |
| Blue | Drop | Drop down a ledge |
| Pink | Vault | Vault a low wall |

To get somewhere, the AI find the shortest chain of links, then straighten it so they walk directly across rooms instead of zig-zagging from spot to spot.

One network is shared by every smart group in that area, so scanning once is enough.

### Scanning vs baking

| | Scan (Zeus) | Bake (Eden) |
|---|---|---|
| When | During the mission | Before, in the editor |
| Cost | A few seconds of server time per area | None in the mission |
| Sees Zeus-placed objects | Yes, whatever is there at scan time | Only what was in the editor |
| Best for | Any map, improvised scenarios | Your own compositions, used again and again |

A baked network moves and turns with its logic, so a baked composition can be placed anywhere. For big structures use several Walk Network logics with overlapping circles (40 to 60 m each). They are joined into one network when the mission starts.

### Forget walk network

The network is a snapshot. If you move walls, add sandbags or delete a building after scanning, the AI still believe the old map.

Right-click the area > **Smart AI > Walk network > Forget walk network here**, then scan again. Smart groups re-plan on the new network. For small changes you usually don't need it: a group that gets stuck marks that link as blocked and finds another way by itself.

### Doors

Smart AI finds vanilla, CUP and most modded doors by themselves. For a door it misses, mark it once and every door of that type counts:

- **Zeus:** right-click the door > **Smart AI > This prop > Mark as door (whole type)**
- **Eden:** place **Modules > Smart AI > Door** and sync it to one of the doors

Then forget and rescan (or rebake). Locked doors are treated as walls.

## Orders

| Order | What the group does |
|---|---|
| Make smart | Holds and waits, but reacts to contact |
| Move here / Run here | Goes there by the walk network. Normal Zeus waypoints work too |
| Clear this building / Clear area | Visits every spot until it has seen it all, then reports "area clear" |
| Patrol area | Keeps sweeping random rooms in a radius |
| Hunt nearest enemy | Chases the nearest enemy, re-routing as he moves |
| Hold | Stays put, even under fire |
| Leash / Remove leash | Won't chase or search outside a radius |
| Make breaching squad | Stacks up at doors and clears rooms one man at a time |
| Back to normal AI | Hands the group back to the game |

Left alone, a smart group reacts by itself: it investigates noises, takes up positions facing a threat when friends die nearby, and calls contacts out to nearby friendly groups.

## Settings

Everything is under **Options > Addon Options > Smart AI**. The ones most people change:

- **Zeus chat messages**: how chatty Smart AI is
- **Close awareness** and **Engage range**: how quickly the AI spot and shoot
- **Call out contacts**: how far a contact report spreads (0 = off)
- **Breaching**: whether the AI may blow obstacles, and only marked props or anything small

## Letting players join without the mod

A mission saved with any Smart AI module (Walk Network, Door, Breachable) makes players download Smart AI. Before saving the mission you play, use **Tools > Smart AI: let players join without the mod**. To edit or rebake later, use **Tools > Smart AI: convert back to modules** first.

## Works with

- **LAMBS Danger**: smart units opt out of LAMBS so the two don't fight over them; normal groups keep it.
- **ACE**: real breaching charges players can disarm; flashbangs for breaching squads.
- **Advanced Vault System**: climbing and vaulting animations (must be on the server).
- **Webknight's AI** (Covenant, Zombies & Creatures): left alone by default, but guided through doors and walk networks toward their enemy.
- **IMS / IMS 2**: in melee range, smart units are briefly handed to the game so the melee mod can take over.

## Limits

- Smart groups must be run by the server, not a headless client.
- Built for a handful of smart groups per area, not whole armies. Scans and route planning cost server CPU.
- Some modded doors only open through a script action that may not exist on a dedicated server.

## For scripters

Run on the server:

```sqf
[group this, "SMART"] call sai_main_fnc_order;
[group this, "MOVE", [getPosASL target, "RUN"]] call sai_main_fnc_order;
[group this, "CLEAR", [getPosASL house, 15]] call sai_main_fnc_order;
[group this, "HUNT"] call sai_main_fnc_order;
[group this, "NORMAL"] call sai_main_fnc_order;
[getPosASL player, 40] call sai_main_fnc_scanArea;
```

From a client: `[[group], "MOVE", [...]] call sai_main_fnc_sendOrder`.

Hooks for other mods: `sai_main_climbHandler` (do your own climbs) and `sai_main_skeletons` (walk animations for non-human skeletons). Object variables: `sai_main_noBreach` (never blow this), group variable `sai_main_noAuto` (never auto-smart this group).

Everything else is internal and may change between versions. The full reference is in [docs/REFERENCE.md](REFERENCE.md). <!-- TODO: move today's README there -->

## License and credits

<!-- TODO: pick a license (APL-SA or MIT). CBA headers in include/ keep their GPL license. -->

Made by <!-- TODO: author name --> for our unit's Zeus nights. Squad movement follows the Company of Heroes squad formation article in *AI Game Programming Wisdom 4*. Climbing uses Webknight's Advanced Vault System when it is loaded.
