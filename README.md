# TrueNavMesh

Walk networks (a navmesh) for Arma 3 interiors: compositions, tunnels, bunkers and buildings with poor or missing AI paths. Inside a walk network, the AI find their way through interiors the game's pathfinding can't handle, open doors, climb (with Advanced Vault System if loaded), use ladders, jump gaps, and fight as teams in close quarters. **Outside, they are the game's own AI (or LAMBS, if loaded).**

**Server and Zeus only.** Players don't need it. Load it on the host or dedicated server (and headless clients) and on the Zeus's PC. Needs **CBA**. The Zeus controls need **Zeus Enhanced (ZEN)**. Optional: **Advanced Vault System** on the server for proper climbing animations.

## Install

Download `sai-latest.zip` from the Latest build release, unzip it, and load the `@truenavmesh` folder as a local mod (it replaces the old `@smart_ai` folder; missions made with it still load).

## How it works

1. **Walk networks.** You bake them in Eden (below) or scan them from Zeus. A scan casts a vertical line down every grid column of the area (0.75 m apart by default). Each surface facing up with enough headroom becomes a floor point: ground, every storey, rooftops, tunnels under the terrain. Neighbouring points are linked where a man can walk, pass a door, climb, drop, vault, take a ladder or (in parkour areas) jump. Anything nobody can reach is dropped. The points are then melted into a light network of **room spots** linked through doorways, gaps and climbs, so planning is fast. Overlapping networks join into one. The AI never scan by themselves.
2. **Walking.** Every AI group whose leader stands on a walk network is taken over: TrueNavMesh walks it along the network (the game's own walking on straight open stretches, scripted steps at doors, climbs, ladders and tight spots), in a loose wedge that squeezes to single file in corridors. Zeus waypoints still say where it goes. Off the network for 8 s, it's the game's own AI (or LAMBS) again.
3. **Close quarters.** Inside, groups work as teams: they assault, cover and hold, stack up at doors, take spots that watch the enemy's way in, and go to where the enemy was last seen or heard. See *Squad brain* below.
4. **Orders (optional).** From Zeus you can give a group a TrueNavMesh order (move, run, hold, or the Extras). It leaves the squad brain while it carries the order out.

Doors: any door whose parts or animations are named "door" plus a number is found and opened by TrueNavMesh. That covers vanilla, CUP and most mods. Standalone door props (smaller than 8 m) that have a door, hatch or gate animation, or an "Open" action, count as doors too, which covers most modded sliding doors. For doors it still doesn't recognise, mark them by hand: in Eden, place **Modules > TrueNavMesh > Door** and sync it to one of the doors; in Zeus, right-click a door > **TrueNavMesh > Mark as door (whole type)**. Either way every prop of that type counts as a door. Rebake (or forget and rescan) afterwards. While an area is scanned, rays look straight through door props (nothing is hidden), so the floor behind a closed door is found too. Locked doors (locked by Zeus or the mission) are treated as walls when planning, and so are door props that turn out to have nothing that opens them (sealed or locked props); props named "locked" or "sealed" are never taken for doors. When the AI reach a door they open it with its door animation, its config "Open" action, or an "Open" action a script added to it. Doors named some other way can be linked by hand (below).

## Walked AI and the squad brain

**Who is walked.** Any AI group whose leader is on a walk network's floor, vanilla, LAMBS or Webknight's Covenant. AI in players' squads, garrisoned men (pathing off), and groups set to be left alone are not. At most 150 men are walked at once per machine, split evenly between the sides there (*Most men walked at once*). Men over the cap hold where they are and still fight, until there's room.

**Teams.** Squads stay one team up to 8 men; bigger ones are split into linked teams. Lone men team up with others they can walk to. With an enemy about, teams near him get jobs:

- **Assault** goes to a spot on his floor that can see him, stacking up at doors on the way, then pushes on. If there's no way to his floor, it covers instead.
- **Overwatch** follows an assault team about a room behind and covers it.
- **Hold** takes a spot in its own ground that watches his way in.

Teams with no job stand by and now and then take a position covering a doorway. When a team stops, each man gets his own spot a few metres from the others.

**What they know.** A team goes by where the enemy was last seen or heard, not where he really is. If he isn't there, it searches the rooms around.

**Doors.** Teams of two or more stack up, go in once most of them are in place (12 s at the latest), clear the corners and carry on. The squad brain gives no new orders until they're through. A Zeus order or waypoint still wins.

**Line of fire.** Walked men hold their fire while a friendly (AI or player) is between them and their target or in front of their gun, and covering fire isn't given past one (*Hold fire with friendlies in the way*). Webknight's units fire by their own scripts and aren't checked.

**Grenades.** The game's own AI throws with friendlies in the way, so walked men don't carry frags or flashbangs: TrueNavMesh plans each throw. Only assault teams (at an enemy who went out of sight, or enemies bunched up) and the first man at a door throw. Throws are flat, direct tosses (higher only over something low in the way). A throw needs a clear path through the air, nobody friendly near that path, and nobody friendly in the blast, about to walk into it, or on the way there. Friendlies then stay out until it goes off. At most one per team every 45 s, one per side at the same contact every 20 s, and one per door. Held-back grenades come back on death, when a man is let go, and when he joins a player's squad.

**Zeus remote control.** While a Zeus remote controls a man (the game's module or ZEN), TrueNavMesh leaves him alone. If he leads a group, the next man leads it meanwhile, and he gets both his place and the walking back afterwards.

**Room for a man.** Every point and link is checked from knee to chest height and at head height, at shoulder width, so low, narrow or inward-leaning spots get no network. Spots up to 6 m apart with a straight walk between them are linked too, so there is more than one way along a hallway. Networks baked before 22 Dec 2026 need a rebake for this.

**Making way.** Men standing in the way of a group on the move step aside and go back once it has passed. Assault teams also ask teams that come toward them.

**Obstacles.** Vehicles, wrecks and props Zeus places mid-mission cut the network where they stand. Dropped weapons, effects and other clutter from fights don't. Structures Zeus places and then scans become part of the network. A link where a group jams is closed for a minute (longer if it keeps happening), then tried again.

## Using it in Zeus

Select AI units or groups, right-click a spot and open **TrueNavMesh**. You can also right-click the AI themselves, pick an order, then left-click the spot (right-click cancels). Orders go to the surface under your cursor, so you can point at a floor inside a composition, a tunnel or a rooftop.

- **Orders: Move here / Run here.** The group walks the network there, then stands by again.
- **Orders: Hold (stay put).** Stays in place (fighting from there) until you give another order.
- **Hand back to its own AI / Let TrueNavMesh take it again.** Leaves a group entirely to its own AI, or undoes that.
- **Take over.** TrueNavMesh walks the group everywhere, not only on walk networks, until you hand it back.
- **Extras:** clear this building, clear area, patrol area, hunt nearest enemy, make / stop breaching squad (below).
- **Walk network:** scan area here (radius, spot size, scan spacing, parkour), link from here to... (manual path), forget walk network here, show / hide walk network (green walk, yellow door, cyan climb, blue drop, pink vault, white ladder, orange jump).
- **This prop:** mark as door / not a door (whole type), don't walk on this (whole type), mark / unmark breachable.

Normal Zeus waypoints work as usual: a group on a walk network is walked to them along the network, and goes back to the squad brain when it has done them all. A new waypoint cancels a TrueNavMesh order. Waypoints sit on the terrain; over a composition TrueNavMesh aims for the group's own floor.

Modules under **TrueNavMesh**: Take Over, Take Over (radius), TrueNavMesh on / off (group), Scan Area, Show / Hide Walk Network.

## Extras

Tactics on top of the navigation, only when you order them:

- **Clear this building / Clear area...** The group goes to the nearest unseen spot by route, looks around, and repeats until it has seen every spot it can reach, then reports "area clear".
- **Patrol area...** The group keeps sweeping a random set of rooms inside a radius.
- **Hunt nearest enemy.** The group chases the nearest enemy, re-routing as he moves. Out in the open it's normal AI until he goes inside.

### Breaching squads: stack up and clear

Right-click a group > **TrueNavMesh > Extras > Make breaching squad**. With ACE, each man gets two M84 flashbangs. From then on, whenever its route while **clearing, hunting or patrolling** goes through a door:

1. **Stack.** About 5 m out the squad stops and each man runs to a slot on the wall beside the door, on the near side: split left and right when there's wall on both sides, otherwise one line. The point man is closest to the door; the leader is behind the entry team.
2. **Go.** The entry team (up to four men, never the leader) goes through one by one, 0.7 s apart. The point man opens the door if it's shut. A door that won't open (locked, sealed, broken) ends the entry and the squad finds another way.
3. **Points of domination.** The first man goes to the corner along the entry wall on one side, the second to the other corner, the third deeper into the middle, the fourth just inside the door. Corners are picked from the room's own floor, so odd shapes work.
4. **Room clear.** Each man covers the room facing away from the door. After a moment with no contact the room is called clear (it counts as searched for a Clear order), the leader and the rest fold in, and the squad carries on.
5. **Losses.** The rest of the squad holds the hallway, facing back the way it came. For each man lost inside, one of them goes in to take his place.

Anyone who sees an enemy fights at once. Each door is entered at most once every two minutes. Settings: *Stack up and clear at doors*, *Give breaching gear* (under Breaching squads). **Stop being a breaching squad** turns it off.

### Getting in: bunkers, sandbags and breaching

- **Structures the normal AI can't get into.** TrueNavMesh route through the walk network from the ground in, so they find the way in through doors, gaps, ladders of boxes and climbable walls by themselves. If there is truly no way to the target, they go to the closest spot they can reach, preferring one with a line of sight.
- **New obstacles (trenches, sandbags).** A group that gets stuck closes that stretch for a while and plans another way. It never throws away a network.
- **Breaching.** When there's still no way through, the obstacle in front of the group is blown. The man carrying a demo or satchel charge (or the leader, if *Anyone can breach* is on) moves up and plants it, and the group falls back at least 25 m along the way it came (or simply runs away from it if there's no way back). Only walls in the way on the group's own level are breached. By default only props marked breachable are blown; with *Breach marked props only* off, unmarked small props are fair game too (sandbags, barricades, fences, crates), never big structure pieces. With ACE it's a real ACE charge on a timer (15 s by default), so players can disarm it. Then a link through the breach is added to the network and the group carries on. Props that can't be destroyed are removed only if they're marked breachable.
- **Marking props.** Zeus: right-click a prop > **TrueNavMesh > This prop > Mark breachable** (or Unmark). Eden: place **Modules > TrueNavMesh > Breachable** and sync it to the props. With *Breach marked props only* on (the default), the AI blow nothing else. Any object with `this setVariable ["sai_main_noBreach", true]` is never blown.

## Baking networks in the editor

For your own structures and compositions you can bake the network in Eden so nothing is scanned during the mission:

1. Place **Systems > Modules > TrueNavMesh > Walk Network (baked)** in the middle of the structure. Put it inside the composition if you save one.
2. Drag the logic's area circle over the structure, like a trigger's (up to 150 m; for a bigger structure, or a floor nothing walkable leads to, place more logics with overlapping circles: they are joined). In its attributes set the **Height above** and the **Depth below** so they cover the whole structure. Dim rings show the top and bottom of what gets scanned. Yellow means not baked yet, green means baked.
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

Units run by Webknight's own scripted AI (Covenant from WBK OPTRE Additions, Zombies & Creatures) are walked like any AI while they can't see their target. As soon as they can, their own AI takes over: strafing, dodging, melee and grenades. They skip climbs, ladders and jumps (no human animations). *Leave Webknight AI alone* leaves them to their own AI completely.

The **wall guard** (*Wall guard*) checks everyone inside a walk network ten times a second and undoes any move that carried a man into a wall or through a floor. A man who slides into a wall at a flat angle keeps his move, on his side of it, and Webknight units fighting with their own AI have to fit with their shoulders too. A man who keeps pushing into the same wall is moved to the network's floor close by. Players are only watched while thrown (faster than a sprint, or knocked out), so a Brute's hammer can't launch anyone out of the hull. With *Catch falls out of walk networks* on, a man pushed out of a hull is put back where he last stood on the network, also when he had been hanging on the outside for up to a minute before he dropped.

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

Halo-style grav lifts: a see-through glowing purple tube with rings of light flowing along it, heat shimmer and Halo-style sparkles, that carries whoever stands in it to an exit somewhere else, such as up into a ship's belly. A player is taken after 3 seconds in the beam (time to move around first), floats straight up from where he stands, can look around and shoot on the way, and can drift inside the beam with the move keys. **Players can't use a lift unless Zeus (or the mission) allows it**; AI always can (untick *AI may use it* to stop them). Players don't need the mod to ride a lift or see it: without the mod they see a purple haze column in place of the tube, and no hum.

- **Exit above the beam:** they float up the beam (all the way, up to just under a ceiling or hull), the screen fades, and they're standing at the exit. Beams go up to 150 m.
- **Exit below the beam:** they step on the pad, the screen fades, and they float down onto the exit. A beam shows coming down onto the exit.
- For both ways, place two lifts. Keep each lift's pad a few metres away from the other lift's exit, or people bounce straight back.

**Eden:** Systems > Modules > TrueNavMesh > **Grav Lift** where the beam starts (radius, lift time, players can use it, vehicles, AI may use it, which effects show, beam height), and a **Grav Lift Exit** where people come out, facing the way they should face. Sync the lift to the exit. Both work inside floating compositions: their height is saved with the mission.

**Zeus modules** (TrueNavMesh): **Grav Lift** (place where the beam starts, set it up, then left-click where people come out), and, placed on a lift's beam or exit: **Grav Lift: Toggle State (players)**, **Grav Lift: Toggle State (AI)**, **Grav Lift: Send down Reinforcements**, **Grav Lift on / off**, **Remove Grav Lift**. In the Zeus view each lift is labelled with whether players can use it. Easiest: **right-click on or near a lift > Grav lift** for the same choices (Send down Reinforcements, let / stop players, let / stop AI, on / off, remove).

**Send down Reinforcements** opens ZEN's own Spawn Reinforcements window without the vehicle parts (so grav lifts need ZEN): pick the side, double-click premade groups or single men into the current group, then what they do once down (hold by the beam, seek and destroy nearby, or move to a spot you click), how many such groups, and their behaviour. They appear at the top of the beam one after another and float down it. As each man lands he's switched on at once: he knows every enemy his side has already spotted (so he can engage far targets straight away), steps off the pad, and from then on is normal AI (vanilla, LAMBS, Webknight...), walked through walk networks like anyone else.

**Look:** beam, sparks, lights and hum can each be switched off, and the beam given a height, for example to put only the sparks over a beam prop of your own.

**AI:** when a lift is the way to where a walked unit is going (another deck of the same walk network, another network, or open ground), TrueNavMesh routes it through the lift: it walks to the pad, waits to be carried, and carries on from the exit. A plain way on foot wins when it's shorter. Untick *AI may use it* (or Zeus: Stop AI using it) to keep the AI off a lift: they neither route through it nor get carried by it.

Setting (each player's own): *Solid grav lift beam*. Off shows the haze column instead of the tube.

## Settings

Everything is in **Addon Options > TrueNavMesh**. *Zeus chat messages* sets how chatty TrueNavMesh is in Zeus chat (off, important only by default, or everything), and *Debug log* copies every message into the RPT. Other settings: scan spacing, radius, height and depth, headroom, step height, climb and drop limits, vaulting, scan time per frame, movement method (scripted animation or engine direct), **game walks open floor** (any open floor, outside only, or never), the **squad brain** (team sizes and job shares), **most men walked at once**, grenades, **breaching** (marked props only, anyone can breach, charge timer), pace, turn rate, corner check time, opening doors, stack spacing, parkour falls, the Extras (hunting, breaching squads), Zeus labels and network draw range, **never walk on** (prop class names whose tops get no walk network; in Zeus, This prop > Don't walk on this) and **floors from visual shapes** (curved ramps and decks with no solid geometry under their walking surface).

### Reading the debug log

With *Debug log* on (the default), lines about these carry a tag you can search for, and a totals line counts them every minute:

| Tag | What it shows |
| --- | --- |
| `#clutter`, `#placed` | props that don't block, props that do, and the links they cut |
| `#breach` | stacking up, going in, how each entry ended |
| `#spots` | spots given out when a team stops, or when someone joins it |
| `#nade` | grenades held back, each planned throw (or why not), and who was close when any grenade went off |
| `#holdfire` | men holding fire, and who was in the way; the totals line counts the seconds |
| `#nadekill`, `#friendlyfire` | men who died within 20 s of a grenade going off near them, with whose it was; men shot by their own side |
| `#waypoint` | teams leaving the squad brain for a Zeus waypoint |
| `#frozen` | men who get their pathing back |
| `#aside` | men stepping aside for another team, and those with nowhere to go |
| `#lift` | grav lifts linked into a walk network |
| `#jam` | links closed after a jam, and opened again; groups held up by friendly men (the link stays open) |
| `#reach` | spots given up because there's no way there or no view |
| `#offmesh` | groups beside or under a structure that are left alone |
| `#sight` | view checks started afresh after a door opened |
| `#lastknown` | where a team thinks the enemy is, and how far off that is |
| `#wall` | wall guard |
| `#control` | men a Zeus starts or stops remote controlling |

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

LAMBS Danger is paused for groups while TrueNavMesh walks them, and takes over again when they leave the walk network or stand out in the open.

## Limits

- Headless clients: walked groups run wherever they're local. Each headless client gets a copy of every walk network from the server (baked ones at start, Zeus scans when they finish). A group handed to another machine keeps its last Zeus order there. The cap on walked men counts per machine.
