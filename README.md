# TrueNavMesh

Walk networks (a navmesh) for Arma 3 interiors: compositions, tunnels, bunkers and buildings with poor or missing AI paths. It doesn't make the AI smarter, and that's the point. **Fighting them should feel like fighting the game's own AI (or LAMBS, if loaded)**; they can just find their way through interiors the game's pathfinding can't handle, open doors, climb (with Advanced Vault System if loaded), use ladders and jump gaps.

**Server and Zeus only.** Players don't need it. Load it on the host or dedicated server (and headless clients) and on the Zeus's PC. Needs **CBA**. The Zeus controls need **Zeus Enhanced (ZEN)**. Optional: **Advanced Vault System** on the server for proper climbing animations.

## Install

Download `sai-latest.zip` from the Latest build release, unzip it, and load the `@truenavmesh` folder as a local mod (it replaces the old `@smart_ai` folder; missions made with it still load).

## How it works

1. **Walk networks.** You bake them in Eden (below) or scan them from Zeus. A scan casts a vertical line down every grid column of the area (0.75 m apart by default). Each surface facing up with enough headroom becomes a floor point: ground, every storey, rooftops, tunnels under the terrain. Neighbouring points are linked where a man can walk, pass a door, climb, drop, vault, take a ladder or (in parkour areas) jump. Anything nobody can reach is dropped. The points are then melted into a light network of **room spots** linked through doorways, gaps and climbs, so planning is fast. Overlapping networks join into one. The AI never scan by themselves.
2. **Guiding.** Every AI keeps its own AI: vanilla or LAMBS decide spotting, cover, suppression, fighting, and where to go (Zeus waypoints, LAMBS moves). When a man is inside a walk network, or heading into one, and can't walk straight there, TrueNavMesh plans the real way through (A*, then pulled tight) and hands him its next straight stretch as his move point, opening doors on the way. See *Guiding* below.
3. **Orders (optional).** From Zeus you can also give a group a TrueNavMesh order (move, run, hold, or the Extras). While carrying it out, the group is walked along the network itself (the game's walking on straight stretches, scripted steps at doors, climbs, ladders and tight spots), in a loose wedge that squeezes to single file in corridors. Its men still spot, aim and fire with their own AI: when one has a target in sight he stops and fights. When the order is done, the group is normal AI again.

Doors: any door whose parts or animations are named "door" plus a number is found and opened by TrueNavMesh. That covers vanilla, CUP and most mods. Standalone door props (smaller than 8 m) that have a door, hatch or gate animation, or an "Open" action, count as doors too, which covers most modded sliding doors. For doors it still doesn't recognise, mark them by hand: in Eden, place **Modules > TrueNavMesh > Door** and sync it to one of the doors; in Zeus, right-click a door > **TrueNavMesh > Mark as door (whole type)**. Either way every prop of that type counts as a door. Rebake (or forget and rescan) afterwards. While an area is scanned, rays look straight through door props (nothing is hidden), so the floor behind a closed door is found too. Locked doors (locked by Zeus or the mission) are treated as walls when planning, and so are door props that turn out to have nothing that opens them (sealed or locked props); props named "locked" or "sealed" are never taken for doors. When the AI reach a door they open it with its door animation, its config "Open" action, or an "Open" action a script added to it. Doors named some other way can be linked by hand (below).

## Guiding (any AI, navigation only)

On by default (*Guide all AI through walk networks*). Every AI unit keeps its own AI: vanilla or LAMBS still decide spotting, cover, suppression, fighting and where to go. TrueNavMesh only helps it get there. When a man is inside a walk network, or heading into one, and can't walk straight to where his own AI sends him, TrueNavMesh plans the real way through and gives him its next straight stretch as his move point. It opens doors on the way, and does climbs, vaults, drops, ladders and jumps for men the server (or a headless client) runs. Followers are guided back to their leader and then put back in formation. Zeus waypoints and LAMBS moves stay as they are: the guide reads where the unit is already going.

- At most 30 men are guided at once per machine (*Most men guided at once*). Webknight units don't count.
- Garrisoned men (pathing switched off) are left alone, and so is any group with `group setVariable ["sai_main_noGuide", true]`.

**AI in players' squads** (*Guide AI in players' squads*) are guided to where the player sent them, or back to him. The move point is sent with a plain game command, so players don't need the mod. The player's own commands still rule. For AI that run on another player's machine, the server can't read their exact orders: they're only helped back to the player when they've been stuck far behind for a few seconds, and they skip climbs and ladders.

## Using it in Zeus

Select AI units or groups, right-click a spot and open **TrueNavMesh**. You can also right-click the AI themselves, pick an order, then left-click the spot (right-click cancels). Orders go to the surface under your cursor, so you can point at a floor inside a composition, a tunnel or a rooftop.

- **Orders: Move here / Run here.** The group walks the network there, then goes back to its own AI.
- **Orders: Hold (stay put).** Stays in place (fighting from there) until you give another order.
- **Orders: Don't guide this group / Guide this group again.** Leaves a group entirely to its own AI.
- **Release (back to its own AI)** cancels a TrueNavMesh order.
- **Extras:** clear this building, clear area, patrol area, hunt nearest enemy, make / stop breaching squad (below).
- **Walk network:** scan area here (radius, spot size, scan spacing, parkour), link from here to... (manual path), forget walk network here, show / hide walk network (green walk, yellow door, cyan climb, blue drop, pink vault, white ladder, orange jump).
- **This prop:** mark as door (whole type), mark / unmark breachable.

Normal Zeus waypoints work as usual: the group's own AI follows them and is guided indoors. A new waypoint cancels a TrueNavMesh order. Waypoints sit on the terrain; over a composition the guide aims for the man's own floor.

Modules under **TrueNavMesh**: Guiding on / off (group), Scan Area, Show / Hide Walk Network.

## Extras

Tactics on top of the navigation, only when you order them:

- **Clear this building / Clear area...** The group goes to the nearest unseen spot by route, looks around, and repeats until it has seen every spot it can reach, then reports "area clear".
- **Patrol area...** The group keeps sweeping a random set of rooms inside a radius.
- **Hunt nearest enemy.** The group chases the nearest enemy, re-routing as he moves. Out in the open it's normal AI until he goes inside.

### Breaching squads: stack up and clear

Right-click a group > **TrueNavMesh > Extras > Make breaching squad**. With ACE, each man gets two M84 flashbangs (not thrown yet; coming next). From then on, whenever its route while **clearing, hunting or patrolling** goes through a door:

1. **Stack.** About 5 m out the squad stops and each man runs to a slot on the wall beside the door, on the near side: split left and right when there's wall on both sides, otherwise one line. The point man is closest to the door; the leader is behind the entry team.
2. **Go.** The entry team (up to four men, never the leader) goes through one by one, 0.7 s apart. The point man opens the door if it's shut. A door that won't open (locked, sealed, broken) ends the entry and the squad finds another way.
3. **Points of domination.** The first man goes to the corner along the entry wall on one side, the second to the other corner, the third deeper into the middle, the fourth just inside the door. Corners are picked from the room's own floor, so odd shapes work.
4. **Room clear.** Each man covers the room facing away from the door. After a moment with no contact the room is called clear (it counts as searched for a Clear order), the leader and the rest fold in, and the squad carries on.
5. **Losses.** The rest of the squad holds the hallway, facing back the way it came. For each man lost inside, one of them goes in to take his place.

Anyone who sees an enemy fights at once. Each door is entered at most once every two minutes. Settings: *Stack up and clear at doors*, *Give breaching gear* (under Breaching squads). **Stop being a breaching squad** turns it off.

### Getting in: bunkers, sandbags and breaching

- **Structures the normal AI can't get into.** TrueNavMesh route through the walk network from the ground in, so they find the way in through doors, gaps, ladders of boxes and climbable walls by themselves. If there is truly no way to the target, they go to the closest spot they can reach, preferring one with a line of sight.
- **New obstacles (trenches, sandbags).** A group that gets stuck marks that stretch as blocked and plans another way. It never throws away a network.
- **Breaching.** When there's still no way through, the obstacle in front of the group is blown. The man carrying a demo or satchel charge (or the leader, if *Anyone can breach* is on) moves up and plants it, and the group falls back at least 25 m along the way it came (or simply runs away from it if there's no way back). Only walls in the way on the group's own level are breached. By default only props marked breachable are blown; with *Breach marked props only* off, unmarked small props are fair game too (sandbags, barricades, fences, crates), never big structure pieces. With ACE it's a real ACE charge on a timer (15 s by default), so players can disarm it. Then a link through the breach is added to the network and the group carries on. Props that can't be destroyed are removed only if they're marked breachable.
- **Marking props.** Zeus: right-click a prop > **TrueNavMesh > This prop > Mark breachable** (or Unmark). Eden: place **Modules > TrueNavMesh > Breachable** and sync it to the props. With *Breach marked props only* on (the default), the AI blow nothing else. Any object with `this setVariable ["sai_main_noBreach", true]` is never blown.

## Baking networks in the editor

For your own structures and compositions you can bake the network in Eden so nothing is scanned during the mission:

1. Place **Systems > Modules > TrueNavMesh > Walk Network (baked)** in the middle of the structure. Put it inside the composition if you save one.
2. Open its attributes and set the **Radius** (up to 150 m), the **Height above** and the **Depth below** so they cover the whole structure. In Eden a ring shows the area: a bright ring at the logic's height, and dim rings at the top and bottom of what gets scanned. Yellow means not baked yet, green means baked.
3. **Tools > Bake TrueNavMesh walk networks.** Every Walk Network logic in the mission is baked; you don't need to select them. A note at the top shows the stage and percent every few seconds. The *Editor bake speed* setting picks Fast (the editor stutters while baking) or Background (smooth, so you can keep working elsewhere, but slower). Afterwards the baked network is drawn within about 80 m of the camera (green walk, yellow door, cyan climb, blue drop, pink vault, white ladder, orange jump) so you can check it. **Tools > Show / hide TrueNavMesh walk networks** turns that drawing off and on. It also shows networks baked earlier when you reopen the mission.
4. Save the mission (or the composition, logics included).

Changed just one part? Select its Walk Network logic(s) and use **Tools > Bake selected TrueNavMesh walk networks**: only those are baked again, the rest keep their bake.

**Big structures: use several logics.** Place a Walk Network logic on each part with circles that overlap a bit (40 to 60 m each bakes quickly). At mission start, overlapping baked networks are joined into one, and spots on either side of the seams are linked wherever a man can walk across.

**Scan spacing** (attribute, 0 = the setting) sets how far apart the sample points are for that logic only, so only the part that needs the detail pays for it. The Zeus scan dialog has the same slider.

**Parkour area** (attribute, and a checkbox in the Zeus scan dialog) is for tightrope builds: 0.35 m spacing and 1 m spots, narrow ledges, pipes and wall tops kept as walkable, **jump** links across gaps of 1 to 2.2 m (same level or up to 1.2 m down), and men there always move scripted, in single file, a few metres apart. A man who falls is put back where he last stood, unless *Parkour: falls count* is on. Fine scans are slow: keep parkour logics small. Jumps are drawn orange.

**Ladders** are found by themselves: any building or prop whose config lists ladders, including a standalone ladder you place to link two parts of a composition. The floor at the foot of each ladder is linked to the floor at its top (drawn white). Men climb with the ladder animation, one at a time, while the rest wait. Ladder links aren't stored in the bake: they're found again from the ladders when the mission starts, so a ladder whose ends fall in two different Walk Network logics is linked once they're joined. Modded ladders built as plain scenery (no ladder config) need a manual link.

When the mission starts, Zeus chat says how many baked networks loaded. A group coming from outside walks (with the game's own pathfinding) to the baked structure's nearest way in from open ground, then follows the baked network inside. The network moves and turns with the logic, so a baked composition placed anywhere in Eden brings its network along. Bake again after changing the structure. A baked network is used before any scan.

### Letting players join without the mod

TrueNavMesh only runs on the server (the host when you host from your game), and Zeus needs it for the menus. Players don't. But a mission lists the mod of every object placed in it, so a **Walk Network, Door or Breachable module** placed in Eden makes every joining player need TrueNavMesh. Before saving the mission you play, use **Tools > TrueNavMesh: let players join without the mod**. It swaps those modules for plain Game Logics and init lines that carry the same data, which players without the mod can load. To edit or rebake, use **Tools > TrueNavMesh: convert back to modules** first, then convert again before saving. Missions without any TrueNavMesh modules never need it on players' machines.

## Climbing and Advanced Vault System

With **Advanced Vault System** (Webknight) loaded **on the server**, AI walked by TrueNavMesh climb and vault with its animations. TrueNavMesh faces the unit at the obstacle and calls AVS's own climb, the same one the player's V key uses, so AVS picks the right climb or vault for what's in front. If AVS can't do it, or doesn't land the unit where the route needs, TrueNavMesh does that step itself. Drops never use AVS, because AVS might turn them into a running jump. You can turn AVS off in the settings.

Units run by Webknight's own scripted AI (Covenant from WBK OPTRE Additions, Zombies & Creatures) never take TrueNavMesh's own walking (*Leave Webknight AI alone*), since the two would fight over the unit. Instead they are **guided** (*Guide Webknight AI*). Their AI keeps choosing where to go (its target, a flanking spot beside it, Zeus waypoints) and keeps all the fighting: as soon as a unit can see its target, its own strafing, dodging, melee and grenades take over. Until then TrueNavMesh walks it there along the walk network (to the nearest reachable spot if their flanking spot is inside a wall), opening doors on the way. Their AI re-orders every few seconds; the walk network's way wins until they can see their target. They skip climbs, ladders and jumps (no human animations). Zeus **Move here / Run here** works on their groups too: the group is guided there and still fights what it sees on the way (other orders don't apply to them). The **wall guard** (*Wall guard*) checks everyone inside a walk network ten times a second. Webknight units and **Brutes** (Project Brute) are always watched: if a leap, dodge, strafe or knockback carried one through a wall, floor or ceiling, the move is undone. Everyone else, players included, is only watched while thrown (faster than a sprint, or knocked out), so a Brute's hammer can't launch anyone out of the hull. Moves that stay inside the room are left alone. Brutes run their own simple AI (they walk at their target with the game's pathfinding), so they're guided like any other AI. With *Catch falls out of walk networks* on, a guided man pushed through a floor or out of a hull (their scripted strafes can do that on thin walls) is put back where he last stood on the network.

Safety nets for scripted walking: a man who would walk into a wall stops and turns instead, and a man who falls more than 2.5 m below where he last stood (through a floor, off a ledge he shouldn't) is put back.

Without AVS, climbs, drops and vaults play the vanilla vault animation and carry the unit along an arc to the landing spot.

Another mod can take the move over instead by setting a handler:

```sqf
sai_main_climbHandler = {
    params ["_unit", "_fromASL", "_toASL", "_type"]; // type 2 climb, 3 drop, 4 vault
    // start your own climb, return its duration in seconds, or -1 to let TrueNavMesh do it
};
```

## Skeletons (OPTRE and other non-human units)

The scripted walk uses the normal human animations. Each unit's skeleton is read from config (`moves`):

- **Human:** scripted walk. Climbs use AVS if it's loaded, otherwise TrueNavMesh's own.
- **OPTRE Spartans (`CfgMovesMaleSevenFoot`) and Space Marines:** the game's own straight-line walking. They climb and vault with AVS when AVS **and its matching expansion** (Spartans Expansion / Space Marine Expansion) are loaded on the server. Without the expansion, their group paths around climbs instead.
- **Anything else** (Elites, IMS, creatures...): the game's own walking, and the group never climbs, drops or vaults. It paths around instead.

A skeleton can be taught its own walk animations later (see `addons/main/functions/fnc_skeleton.sqf`):

```sqf
sai_main_skeletons set ["CfgMovesSomething", createHashMapFromArray [
    ["WALK", "anim"], ["RUN", "anim"], ["STOP", "anim"], ["VAULT", "anim"], ["climb", true]
]];
```

## Grav lifts

Halo-style grav lifts: a glowing purple beam that carries anyone standing in it (players, AI, and vehicles if you allow it) to an exit somewhere else, such as up into a ship's belly. Players don't need the mod to use or see a lift; the server sends them the beam and the motion. The hum and whoosh sounds only play for players who have the mod.

- **Exit above the beam:** they float up the beam, the screen fades, and they're standing at the exit.
- **Exit below the beam:** they step on the pad, the screen fades, and they float down onto the exit. A beam shows coming down onto the exit.
- For both ways, place two lifts. Keep each lift's pad a few metres away from the other lift's exit, or people bounce straight back.

**Eden:** Systems > Modules > TrueNavMesh > **Grav Lift** where the beam starts (radius, lift time, vehicles, AI may use it), and a **Grav Lift Exit** where people come out, facing the way they should face. Sync the lift to the exit. Both work inside floating compositions: their height is saved with the mission.

**Zeus:** module **TrueNavMesh > Grav Lift** where the beam starts, set radius and time, then left-click where people come out. **Grav Lift on / off** and **Remove Grav Lift** act on the nearest lift (beam or exit within 15 m).

**AI:** when a unit's destination is on another walk network (or out on open ground) and a lift joins the two sides, TrueNavMesh routes it through the lift: it walks to the pad, waits to be carried, and carries on from the exit. This works for TrueNavMesh orders, guided AI (Zeus waypoints) and Webknight Covenant. A plain way in on the ground wins when it's shorter. Untick *AI may use it* to keep the AI off a lift.

## Settings

Everything is in **Addon Options > TrueNavMesh**. *Zeus chat messages* sets how chatty TrueNavMesh is in Zeus chat (off, important only by default, or everything), and *Debug log* copies every message into the RPT. Other settings: scan spacing, radius, height and depth, headroom, step height, climb and drop limits, vaulting, scan time per frame, movement method (scripted animation or engine direct), **game walks open stretches** (any open floor, open ground only, or never), **guiding** (all AI, players' squads, Webknight AI, and how many men at once), **breaching** (marked props only, anyone can breach, charge timer), pace, turn rate, corner check time, opening doors, stack spacing, parkour falls, the Extras (hunting, breaching squads), Zeus labels and network draw range.

## Scripting

```sqf
group this setVariable ["sai_main_noGuide", true, true]; // leave a group to its own AI entirely
[group this, "MOVE", [getPosASL target, "RUN"]] call sai_main_fnc_order;
[group this, "CLEAR", [getPosASL house, 15]] call sai_main_fnc_order;
[group this, "HUNT"] call sai_main_fnc_order;
[group this, "NORMAL"] call sai_main_fnc_order;
[getPosASL player, 40] call sai_main_fnc_scanArea;
```

The internal prefix stays `sai_` so missions made before the rename keep working. Run these where the group is local (the server, or the headless client that runs it). From any machine, `[[group], "MOVE", [...]] call sai_main_fnc_sendOrder` sends the order to the right one.

## Other mods

LAMBS Danger keeps running every unit. While a group carries out a TrueNavMesh order, only LAMBS' group tactics are paused (so they don't send the men elsewhere), and a man's LAMBS reactions pause for the second or two he's in a climb, vault, ladder or jump.

## Limits

- Headless clients: groups with orders and guided AI run wherever they're local. Each headless client gets a copy of every walk network from the server (baked ones at start, Zeus scans when they finish). A group handed to another machine keeps its last Zeus order there. The guiding cap counts per machine.
- Guiding is capped at 30 men per machine by default; raise it if your server copes.
- Not yet tested in game. Things to check first: whether the scripted walk looks right, door detection on your map's buildings, and climbs.
