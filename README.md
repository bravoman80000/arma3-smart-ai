# Smart AI

Scripted close-quarters AI for Arma 3, controlled from Zeus. Smart AI don't use the game's indoor pathfinding. They scan the area into their own walk network: floors, stairs, doors, openings, ledges they can climb and low walls they can vault. Then they move along it with scripted steps, open doors, check corners, stack up behind their leader, clear rooms and hunt.

It's built for tunnels, bunkers and buildings with poor or missing AI paths, and for **a handful of smart groups per area**. Scanning and pathfinding cost host CPU.

**Server and Zeus only.** Players don't need it. Load it on the host or dedicated server and on the Zeus's PC. Needs **CBA**. The Zeus controls need **Zeus Enhanced (ZEN)**. Optional: **Advanced Vault System** on the server for proper climbing animations.

## Install

Download `sai-latest.zip` from the Latest build release, unzip it, and load the `@smart_ai` folder as a local mod.

## How it works

There's no special faction. **Any AI group can be made smart from Zeus**, and turned back to normal AI the same way.

1. **Scan.** A vertical line is cast down every grid column of the area (0.75 m apart by default). Each surface facing up with enough headroom above it becomes a floor point. That includes ground, every storey, rooftops, and tunnels under the terrain. Points next to walls are nudged off them, and wall tops and thin ledges are left out. Neighbouring points are linked where a man can walk, pass a door, climb up, drop down or vault over. Anything that can't be reached from the ground, from people in the area or from the scan centre (rooftops, the outsides of walls) is dropped.
2. **Dissolve.** The dense points are then melted down into a **light network of room spots**: patches of floor about 6 m across that can be crossed in a straight line from their middle. Each doorway, gap, climb, drop and vault between two spots becomes one link. That's 30 to 50 times fewer points than the raw scan, so planning is fast and the network view stays readable. The dense points are thrown away.
3. **Pooled.** Each area's network lives once on the server and **every smart group whose route lies inside it uses it**. **Only Zeus scans** (or you **bake** networks in the editor, below). A smart group sent somewhere with no network just moves there with the game's normal pathfinding. A Zeus scan that overlaps other networks, baked or scanned, is joined to them into one network, with links across the seams. Each scan covers whatever is there at that moment, including objects Zeus placed. If you change things a lot, use **Forget walk network here** and scan it again.
4. **Route.** A* from spot to spot through the links, then the route is pulled tight: wherever a straight line is clear and has floor all the way, corners are cut, so men walk straight across rooms and only turn where the way bends.
5. **Long trips.** Trips longer than about 70 m are walked by the game's own pathfinding (after Smart AI first takes the group out of the structure it's in). Near the destination, a small area is scanned and Smart AI takes over for the last stretch.
6. **Move.** Smart AI plans the route, and the game's own walking carries each straight stretch of it in a line (it looks natural). Smart AI steers by itself only at doors, climbs, drops and vaults, and on any stretch where the game snags on a door frame or furniture. The setting *Game walks open stretches* can limit the game's walking to open floor, open ground, or nothing. They still stop at doors to open them and look through, and pause at sharp corners.
7. **Normal AI outside.** A smart group holding out in the open is just normal Arma AI (and LAMBS, if loaded): it takes cover, moves and fights on its own. So is a group chasing an enemy who is also outside. Smart AI takes over again for your orders, when the enemy is inside a structure, or when the group goes inside.

Doors: any door whose parts or animations are named "door" plus a number is found and opened by Smart AI. That covers vanilla, CUP and most mods. Standalone door props (smaller than 8 m) that have a door, hatch or gate animation, or an "Open" action, count as doors too, which covers most modded sliding doors. For doors it still doesn't recognise, mark them by hand: in Eden, place **Modules > Smart AI > Door** and sync it to one of the doors; in Zeus, right-click a door > **Smart AI > Mark as door (whole type)**. Either way every prop of that type counts as a door. Rebake (or forget and rescan) afterwards. While an area is scanned, rays look straight through door props (nothing is hidden), so the floor behind a closed door is found too. Locked doors (locked by Zeus or the mission) are treated as walls when planning, and so are door props that turn out to have nothing that opens them (sealed or locked props); props named "locked" or "sealed" are never taken for doors. When the AI reach a door they open it with its door animation, its config "Open" action, or an "Open" action a script added to it. Doors named some other way can be linked by hand (below).

8. **Fight.** A few times a second each man checks for enemies. Anyone in plain sight within 25 m is noticed at once, even behind him. Known enemies further out are engaged in sight. He stops, fights, and carries on when the enemy is down or gone.

## Using it in Zeus

Select AI units or groups, right-click a spot and open **Smart AI**. The menu is grouped: **Make smart**, **Make smart in radius...**, **Orders** (move, run, clear, patrol, hunt, hold, leash), **Back to normal AI**, **Walk network** (scan, link, forget, show/hide) and **This prop** (mark as door, breachable). You can also **right-click the AI themselves**, pick an order, and then left-click the spot (a line shows where it'll go, and right-click cancels). Orders go to the surface under your cursor, so you can point at a floor inside a composition, a tunnel or a rooftop. A normal Zeus waypoint can only land on the terrain, so inside compositions use **Move here**. A waypoint over a composition is taken to mean the leader's own floor.

- **Make smart.** The group holds and waits for orders.
- **Move here / Run here.** Normal Zeus waypoints also work on a smart group ("Full" speed means run).
- **Clear this building.** Right-click on a building. The group goes to the nearest unseen spot by actual route, so it finishes one room before the next. It looks around, and repeats until it has seen every spot it can reach on every floor, then reports "area clear". On compositions, which aren't one building, it asks for a radius.
- **Clear area...** does the same with a radius you choose.
- **Patrol area...** The group keeps sweeping a random set of the rooms inside a radius, room by room, and reacts to contact.
- **Hunt nearest enemy.** The group chases the nearest enemy, re-routing as the target moves. A Zeus hunt order always knows where the enemy is.
- **Hold** keeps the group in place even under fire.
- **Leash here... / Remove leash.** The group won't chase or search beyond the radius. Your own orders can still send it anywhere. There's no leash by default.

**Reacting by itself.** A smart group that isn't under a Hold order is alert. That covers after Make smart, after a move, and while patrolling. When it knows about an enemy it can't see, such as someone shooting at or near it, it goes to where it *thinks* the enemy is (not where he really is). If nobody's there, it searches around that spot room by room, then goes back to its patrol or holds, back inside its leash if it has one. Turn this off with *React to contact* in the settings. **Defending.** A group doesn't always charge off. If it only has a rough idea where the enemy is (it heard gunfire, or someone else called it out), if two or more friends died within 50 m in the last 90 s, or if it's being shot by someone it can't see, it **takes up positions facing the threat**: corners and walls with a long view toward it, crouched, each man watching that way. It holds for 90 s after the last loss nearby, then goes back to what it was doing. When it only **heard** the enemy, it sends one or two men (two if the group has 4 or more) to search around where the noise came from while the rest cover that way; the investigators rejoin their group afterwards. A group of 1 or 2 goes to look itself. Settings under Combat. A smart man who is shot at or hit **calls it out**: every friendly group within 80 m (smart or not) learns where the shooter is, so the area reacts together (*Call out contacts* setting, 0 = off).

**How the squad moves.** The leader picks the route and the others follow without conga-lining. Each man aims for his own slot next to where the leader will be in about two seconds: a wide wedge in the open, a tight wedge indoors, single file in corridors. Where a wall is in the way the slot is pulled in toward the leader, so the squad squeezes through chokepoints by itself. Men who get ahead of their place wait, men who fall behind run. Where a man can't walk straight to his slot (doorways, tunnels, climbs) he follows the leader's exact footsteps. (After the Company of Heroes squad formation article in AI Game Programming Wisdom 4.) When the leader stops (door, corner, holding, looking around a room), each man moves to his own spot in sight of the leader, spread as far apart as the room allows. That puts them in the corners, and each covers outward. Each man fights by himself when he sees an enemy. Body to body with an enemy, he's handed to the game's own AI for a few seconds and hops back to get room to shoot, so a melee mod such as IMS or IMS 2 can make him bash or bayonet (IMS's AI bayonet setting must be on). Friendly men who walk into each other step aside.

- **Back to normal AI.**
- **Scan area here...** scans an area with a radius you choose, and a **spot size**: smaller spots make a tighter network for narrow walkways and thin corridors. Walk Network logics in Eden have their own *Spot size* too (0 = the setting).
- **Forget walk network here.**
- **Link from here to... (manual path).** Right-click one side of an opening the scan missed, such as an odd modded door or a hatch, then left-click the other side. The AI can then use it, and open whatever door is in the way.
- **Show / hide walk network** draws the light network around your camera (one line per link between room spots). Green is walk, yellow is door, cyan is climb, blue is drop and pink is vault. Use it to see what the AI think is walkable.

Modules under **Smart AI**: Make Smart, Make Smart (radius), Scan Area, Show / Hide Walk Network. The right-click menu also has **Make smart in radius...**: every AI group with a man inside the radius (optionally only one side) becomes smart.

- **Mark breachable / Unmark breachable** on props (see Breaching below).

## Breaching squads: stack up and clear

Right-click a group > **Smart AI > Make breaching squad**. It becomes smart (if it wasn't) and, with ACE, each man gets two M84 flashbangs (not thrown yet; coming next). From then on, whenever its route while **clearing, hunting or patrolling** goes through a door:

1. **Stack.** About 5 m out the squad stops and each man runs to a slot on the wall beside the door, on the near side: split left and right when there's wall on both sides, otherwise one line. The point man is closest to the door; the leader is behind the entry team.
2. **Go.** The entry team (up to four men, never the leader) goes through one by one, 0.7 s apart. The point man opens the door if it's shut. A door that won't open (locked, sealed, broken) ends the entry and the squad finds another way.
3. **Points of domination.** The first man goes to the corner along the entry wall on one side, the second to the other corner, the third deeper into the middle, the fourth just inside the door. Corners are picked from the room's own floor, so odd shapes work.
4. **Room clear.** Each man covers the room facing away from the door. After a moment with no contact the room is called clear (it counts as searched for a Clear order), the leader and the rest fold in, and the squad carries on.
5. **Losses.** The rest of the squad holds the hallway, facing back the way it came. For each man lost inside, one of them goes in to take his place.

Anyone who sees an enemy fights at once. Each door is entered at most once every two minutes. Settings: *Stack up and clear at doors*, *Give breaching gear* (under Breaching squads). **Stop being a breaching squad** turns it off.

## Getting in: bunkers, sandbags and breaching

- **Structures the normal AI can't get into.** Smart AI route through the walk network from the ground in, so they find the way in through doors, gaps, ladders of boxes and climbable walls by themselves. If there is truly no way to the target, they go to the closest spot they can reach, preferring one with a line of sight.
- **New obstacles (trenches, sandbags).** A group that gets stuck marks that stretch as blocked and plans another way. It never throws away a network.
- **Breaching.** When there's still no way through, the obstacle in front of the group is blown. The man carrying a demo or satchel charge (or the leader, if *Anyone can breach* is on) moves up and plants it, and the group falls back at least 25 m along the way it came (or simply runs away from it if there's no way back). Only walls in the way on the group's own level are breached. By default only props marked breachable are blown; with *Breach marked props only* off, unmarked small props are fair game too (sandbags, barricades, fences, crates), never big structure pieces. With ACE it's a real ACE charge on a timer (15 s by default), so players can disarm it. Then a link through the breach is added to the network and the group carries on. Props that can't be destroyed are removed only if they're marked breachable.
- **Marking props.** Zeus: right-click a prop > **Smart AI > This prop > Mark breachable** (or Unmark). Eden: place **Modules > Smart AI > Breachable** and sync it to the props. With *Breach marked props only* on (the default), the AI blow nothing else. Any object with `this setVariable ["sai_main_noBreach", true]` is never blown.

## Guiding (any AI, navigation only)

On by default (*Guide all AI through walk networks*). Every AI unit nobody made smart keeps its own AI: vanilla or LAMBS still decide spotting, cover, suppression, fighting and where to go. Smart AI only helps it get there. When a man is inside a walk network, or heading into one, and can't walk straight to where his own AI sends him, Smart AI plans the real way through and gives him its next straight stretch as his move point. It opens doors on the way, and does climbs, vaults, drops, ladders and jumps for men the server (or a headless client) runs. Followers are guided back to their leader and then put back in formation. Zeus waypoints and LAMBS moves stay as they are: the guide reads where the unit is already going.

- At most 30 men are guided at once per machine (*Most men guided at once*). Webknight units don't count.
- Garrisoned men (pathing switched off) are left alone, and so is any group with `group setVariable ["sai_main_noGuide", true]`.
- This replaces the old *Auto smart AI* setting.

**AI in players' squads** (*Guide AI in players' squads*) are guided to where the player sent them, or back to him. The move point is sent with a plain game command, so players don't need the mod. The player's own commands still rule. For AI that run on another player's machine, the server can't read their exact orders: they're only helped back to the player when they've been stuck far behind for a few seconds, and they skip climbs and ladders.

## Baking networks in the editor

For your own structures and compositions you can bake the network in Eden so nothing is scanned during the mission:

1. Place **Systems > Modules > Smart AI > Walk Network (baked)** in the middle of the structure. Put it inside the composition if you save one.
2. Open its attributes and set the **Radius** (up to 150 m), the **Height above** and the **Depth below** so they cover the whole structure. In Eden a ring shows the area: a bright ring at the logic's height, and dim rings at the top and bottom of what gets scanned. Yellow means not baked yet, green means baked.
3. **Tools > Bake Smart AI walk networks.** Every Walk Network logic in the mission is baked; you don't need to select them. A note at the top shows the stage and percent every few seconds. The *Editor bake speed* setting picks Fast (the editor stutters while baking) or Background (smooth, so you can keep working elsewhere, but slower). Afterwards the baked network is drawn within about 80 m of the camera (green walk, yellow door, cyan climb, blue drop, pink vault, white ladder, orange jump) so you can check it. **Tools > Show / hide Smart AI walk networks** turns that drawing off and on. It also shows networks baked earlier when you reopen the mission.
4. Save the mission (or the composition, logics included).

Changed just one part? Select its Walk Network logic(s) and use **Tools > Bake selected Smart AI walk networks**: only those are baked again, the rest keep their bake.

**Big structures: use several logics.** Place a Walk Network logic on each part with circles that overlap a bit (40 to 60 m each bakes quickly). At mission start, overlapping baked networks are joined into one, and spots on either side of the seams are linked wherever a man can walk across.

**Scan spacing** (attribute, 0 = the setting) sets how far apart the sample points are for that logic only, so only the part that needs the detail pays for it. The Zeus scan dialog has the same slider.

**Parkour area** (attribute, and a checkbox in the Zeus scan dialog) is for tightrope builds: 0.35 m spacing and 1 m spots, narrow ledges, pipes and wall tops kept as walkable, **jump** links across gaps of 1 to 2.2 m (same level or up to 1.2 m down), and men there always move scripted, in single file, a few metres apart. A man who falls is put back where he last stood, unless *Parkour: falls count* is on. Fine scans are slow: keep parkour logics small. Jumps are drawn orange.

**Ladders** are found by themselves: any building or prop whose config lists ladders, including a standalone ladder you place to link two parts of a composition. The floor at the foot of each ladder is linked to the floor at its top (drawn white). Men climb with the ladder animation, one at a time, while the rest wait. Ladder links aren't stored in the bake: they're found again from the ladders when the mission starts, so a ladder whose ends fall in two different Walk Network logics is linked once they're joined. Modded ladders built as plain scenery (no ladder config) need a manual link.

When the mission starts, Zeus chat says how many baked networks loaded. A group coming from outside walks (with the game's own pathfinding) to the baked structure's nearest way in from open ground, then follows the baked network inside. The network moves and turns with the logic, so a baked composition placed anywhere in Eden brings its network along. Bake again after changing the structure. A baked network is used before any scan.

### Letting players join without the mod

Smart AI only runs on the server (the host when you host from your game), and Zeus needs it for the menus. Players don't. But a mission lists the mod of every object placed in it, so a **Walk Network, Door or Breachable module** placed in Eden makes every joining player need Smart AI. Before saving the mission you play, use **Tools > Smart AI: let players join without the mod**. It swaps those modules for plain Game Logics and init lines that carry the same data, which players without the mod can load. To edit or rebake, use **Tools > Smart AI: convert back to modules** first, then convert again before saving. Missions without any Smart AI modules never need it on players' machines.

## Climbing and Advanced Vault System

With **Advanced Vault System** (Webknight) loaded **on the server**, smart AI climb and vault with its animations. Smart AI faces the unit at the obstacle and calls AVS's own climb, the same one the player's V key uses, so AVS picks the right climb or vault for what's in front. If AVS can't do it, or doesn't land the unit where the route needs, Smart AI does that step itself. Drops never use AVS, because AVS might turn them into a running jump. You can turn AVS off in the settings.

Units run by Webknight's own scripted AI (Covenant, Zombies & Creatures) are never made smart by default (*Leave Webknight AI alone*), since the two would fight over the unit. Instead they are **guided** (*Guide Webknight AI*): their own AI keeps fighting, dodging and meleeing, but when their enemy is out of sight and either of them is in a walk network, Smart AI gives them the real way there as their move point (the next stretch they can walk straight) and opens doors for them. Their AI only uses the game's pathfinding toward the enemy, which gets lost inside compositions.

Safety nets for scripted walking: a man who would walk into a wall stops and turns instead, and a man who falls more than 2.5 m below where he last stood (through a floor, off a ledge he shouldn't) is put back.

Without AVS, climbs, drops and vaults play the vanilla vault animation and carry the unit along an arc to the landing spot.

Another mod can take the move over instead by setting a handler:

```sqf
sai_main_climbHandler = {
    params ["_unit", "_fromASL", "_toASL", "_type"]; // type 2 climb, 3 drop, 4 vault
    // start your own climb, return its duration in seconds, or -1 to let Smart AI do it
};
```

## Skeletons (OPTRE and other non-human units)

The scripted walk uses the normal human animations. Each unit's skeleton is read from config (`moves`):

- **Human:** scripted walk. Climbs use AVS if it's loaded, otherwise Smart AI's own.
- **OPTRE Spartans (`CfgMovesMaleSevenFoot`) and Space Marines:** the game's own straight-line walking. They climb and vault with AVS when AVS **and its matching expansion** (Spartans Expansion / Space Marine Expansion) are loaded on the server. Without the expansion, their group paths around climbs instead.
- **Anything else** (Elites, IMS, creatures...): the game's own walking, and the group never climbs, drops or vaults. It paths around instead.

A skeleton can be taught its own walk animations later (see `addons/main/functions/fnc_skeleton.sqf`):

```sqf
sai_main_skeletons set ["CfgMovesSomething", createHashMapFromArray [
    ["WALK", "anim"], ["RUN", "anim"], ["STOP", "anim"], ["VAULT", "anim"], ["climb", true]
]];
```

## Settings

Everything is in **Addon Options > Smart AI**. *Zeus chat messages* sets how chatty Smart AI is in Zeus chat (off, important only by default, or every group's reactions), and *Debug log* copies every message into the RPT. Other settings: scan spacing, radius, height and depth, headroom, step height, climb and drop limits, vaulting, scan time per frame, movement method (scripted animation or engine direct), **game walks open stretches** (any open floor, open ground only, or never), **normal AI outside**, **guiding** (all AI, players' squads, Webknight AI, and how many men at once), **breaching** (marked props only, anyone can breach, charge timer), pace, turn rate, corner check time, opening doors, stack spacing, awareness and engage ranges, hunting, Zeus labels and network draw range.

## Scripting

```sqf
[group this, "SMART"] call sai_main_fnc_order;
[group this, "MOVE", [getPosASL target, "RUN"]] call sai_main_fnc_order;
[group this, "CLEAR", [getPosASL house, 15]] call sai_main_fnc_order;
[group this, "HUNT"] call sai_main_fnc_order;
[group this, "NORMAL"] call sai_main_fnc_order;
[getPosASL player, 40] call sai_main_fnc_scanArea;
```

Run these where the group is local (the server, or the headless client that runs it). From any machine, `[[group], "MOVE", [...]] call sai_main_fnc_sendOrder` sends the order to the right one.

## Other mods

Smart units opt out of LAMBS Danger so it doesn't move them around.

## Limits

- Headless clients: smart groups and guided AI run wherever they're local. Each headless client gets a copy of every walk network from the server (baked ones at start, Zeus scans when they finish). A group handed to another machine keeps its last Zeus order there. The guiding cap counts per machine, and contact sharing between groups only reaches groups on the same machine.
- Built for a few smart groups per area, not whole armies.
- Not yet tested in game. Things to check first: whether the scripted walk looks right, door detection on your map's buildings, and climbs.
