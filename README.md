# Smart AI

Scripted close-quarters AI for Arma 3, controlled from Zeus. Smart AI don't use the game's indoor pathfinding. They scan the area into their own walk network: floors, stairs, doors, openings, ledges they can climb and low walls they can vault. Then they move along it with scripted steps, open doors, check corners, stack up behind their leader, clear rooms and hunt.

It's built for tunnels, bunkers and buildings with poor or missing AI paths, and for **a handful of smart groups per area**. Scanning and pathfinding cost host CPU.

**Server and Zeus only.** Players don't need it. Load it on the host or dedicated server and on the Zeus's PC. Needs **CBA**. The Zeus controls need **Zeus Enhanced (ZEN)**.

## Install

Download `sai-latest.zip` from the Latest build release, unzip it, and load the `@smart_ai` folder as a local mod.

## How it works

There's no special faction. **Any AI group can be made smart from Zeus**, and turned back to normal AI the same way.

1. **Scan.** A vertical line is cast down every grid column of the area (0.75 m apart by default). Each surface facing up with enough headroom above it becomes a walk point. That includes ground, every storey, rooftops, and tunnels under the terrain. Points next to walls are nudged off them. Neighbouring points are then linked where a man can walk between them, pass a door, climb up, drop down or vault over. The scan spreads over frames (a few ms each) and takes a few seconds for a normal area.
2. **Pooled.** Each area's network lives once on the server and **every smart group whose route lies inside it uses it**. You don't need to scan by hand. When a smart group is sent somewhere with no network, the area covering both ends is scanned automatically. You can also scan ahead of time so nobody waits. Each scan covers whatever is there at that moment, including furniture, barricades and objects Zeus placed. If you change things a lot, use **Forget walk network here** and it rescans on the next order.
3. **Route.** A* over the network, then the grid zig-zag is smoothed into straight legs. Doors, climbs, drops and vaults stay as their own steps.
4. **Move.** The leader walks the route: a walk loop and a scripted turn toward each point, so he goes exactly where the route says. He stops at doors to open them and look through, and pauses at sharp corners to check around them. Followers stack in single file on the leader's own footsteps, climbs included, and cover sectors when they stop.
5. **Fight.** A few times a second each man checks for enemies. Anyone in plain sight within 25 m is noticed at once, even behind him. Known enemies further out are engaged in sight. He stops, fights, and carries on when the enemy is down or gone.

## Using it in Zeus

Select AI units or groups, right-click a spot and open **Smart AI**:

- **Make smart.** The group holds and waits for orders.
- **Move here / Run here.** Normal Zeus waypoints also work on a smart group ("Full" speed means run).
- **Clear this building.** Right-click on a building. The group searches every spot it can reach in it until it has seen everywhere, then reports "area clear".
- **Clear area...** does the same with a radius you choose.
- **Hunt nearest enemy.** The group chases the nearest enemy it knows about, re-routing as the target moves. With *Hunters always know where you are* in the settings it's creature-style and needs no spotting.
- **Hold** and **Back to normal AI.**
- **Scan area here...** pre-scans an area with a radius you choose.
- **Forget walk network here.**
- **Show / hide walk network** draws the network around your camera. Green is walk, yellow is door, cyan is climb, blue is drop and pink is vault. Use it to see what the AI think is walkable.

Modules under **Smart AI**: Make Smart, Scan Area, Show / Hide Walk Network.

A label over each smart group's leader shows what it's doing ("Scanning area", "Moving", "Clearing 60%", "Engaging"...). Messages such as "area clear" or "no route" go to Zeus chat.

## Skeletons (OPTRE and other non-human units)

The scripted walk and vault use the normal human animations. Each unit's skeleton is read from config (`moves`). Units on any other skeleton, such as OPTRE Spartans and Elites, IMS or creatures, are handled like this:

- they move with the engine's own straight-line walking instead of scripted animations,
- **their group never climbs, drops or vaults** and paths around instead.

A skeleton can be taught its own animations later (see `addons/main/functions/fnc_skeleton.sqf`):

```sqf
sai_main_skeletons set ["CfgMovesSpartan", createHashMapFromArray [
    ["WALK", "anim"], ["RUN", "anim"], ["STOP", "anim"], ["VAULT", "anim"], ["climb", true]
]];
```

## Climbing and Advanced Vault System

Climbs, drops and vaults use the vanilla vault animation and carry the unit along an arc to the landing spot. Another mod can take the move over (for example, to play Advanced Vault System's climb animations) by setting a handler:

```sqf
sai_main_climbHandler = {
    params ["_unit", "_fromASL", "_toASL", "_type"]; // type 2 climb, 3 drop, 4 vault
    // start your own climb, return its duration in seconds, or -1 to let Smart AI do it
};
```

## Settings

Everything is in **Addon Options > Smart AI**: scan spacing, radius, height and depth, headroom, step height, climb and drop limits, vaulting, scan time per frame, movement method (scripted animation or engine direct), pace, turn rate, corner check time, opening doors, stack spacing, awareness and engage ranges, hunting, Zeus labels and network draw range.

## Scripting

```sqf
[group this, "SMART"] call sai_main_fnc_order;
[group this, "MOVE", [getPosASL target, "RUN"]] call sai_main_fnc_order;
[group this, "CLEAR", [getPosASL house, 15]] call sai_main_fnc_order;
[group this, "HUNT"] call sai_main_fnc_order;
[group this, "NORMAL"] call sai_main_fnc_order;
[getPosASL player, 40] call sai_main_fnc_scanArea;
```

Run these on the server. From a client, use `[[group], "MOVE", [...]] call sai_main_fnc_sendOrder`.

## Limits

- Smart groups must be run by the server, not a headless client.
- Built for a few smart groups per area, not whole armies.
- Not yet tested in game. Things to check first: whether the scripted walk looks right, door detection on your map's buildings, and climbs.
