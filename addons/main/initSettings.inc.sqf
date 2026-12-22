// Settings marked 1 are forced from the server, which runs the AI.

private _category = [SETTINGS_CATEGORY, "Scanning (advanced)"];

[
    QGVAR(keepIslands), "LIST",
    ["Keep floors nothing walks to", "Floors the scan can't reach on foot from the ground, people or the logic (a missed link, a floor only a lift reaches). Roofed only: rooms are kept, open tops (roofs, hull tops) dropped. All: every sizeable floor is kept. Dropped floors are listed in the RPT. Tip: a man placed on a floor in Eden makes it count as reached."],
    _category, [["ROOFED", "ALL"], ["Roofed only (default)", "All"], 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(visualFloors), "CHECKBOX",
    ["Floors from visual shapes", "Also find floors on a model's visual surface where it has no solid geometry (some curved ramps and decks are only walkable surfaces). Turn off if the network appears on glass, decals or other things nobody can stand on."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(noWalkList), "EDITBOX",
    ["Never walk on (class names)", "Props the AI must never walk on, by class name, separated by commas (hover a prop in Zeus or Eden to see its class). Their tops get no walk network: decorations, pipes, consoles, hull edges... Zeus can also add types with This prop > Don't walk on this. Scan or bake again afterwards."],
    _category, "", 1, {
        GVAR(noWalk) = createHashMap;
        {
            private _c = toLowerANSI (_x trim [" ", 0]);
            if (_c != "") then {GVAR(noWalk) set [_c, true]};
        } forEach (_this splitString ",;");
    }
] call CBA_fnc_addSetting;

[
    QGVAR(defaultRadius), "SLIDER",
    ["Default scan radius (m)", "Starting radius of the Zeus Scan area dialog."],
    _category, [10, 100, 35, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(maxRadius), "SLIDER",
    ["Largest scan radius (m)", "Areas bigger than this are refused. Scan time grows with the square of the radius."],
    _category, [20, 150, 90, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(scanUp), "SLIDER",
    ["Scan height above (m)", "How far above the area's centre to look for floors (upper storeys, rooftops)."],
    _category, [3, 80, 25, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(scanDown), "SLIDER",
    ["Scan depth below (m)", "How far below the area's centre to look for floors (cellars, tunnels)."],
    _category, [3, 80, 15, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(headroom), "SLIDER",
    ["Headroom (m)", "Minimum clear height above a floor for a man to stand there."],
    _category, [1.4, 2.2, 1.75, 2], 1
] call CBA_fnc_addSetting;

[
    QGVAR(maxStep), "SLIDER",
    ["Highest step (m)", "Height difference between neighbouring points that still counts as walking (stairs)."],
    _category, [0.3, 1, 0.6, 2], 1
] call CBA_fnc_addSetting;

[
    QGVAR(allowClimb), "CHECKBOX",
    ["Climb ledges", "TrueNavMesh climb up ledges, boxes and walls."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(maxClimb), "SLIDER",
    ["Highest climb (m)", "Tallest ledge AI will climb up."],
    _category, [0.8, 3, 2.2, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(maxDrop), "SLIDER",
    ["Highest drop (m)", "Tallest ledge AI will jump down from."],
    _category, [0.8, 6, 3.5, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(allowVault), "CHECKBOX",
    ["Vault low obstacles", "TrueNavMesh vault over low walls, fences, tables and through open windows."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(useAVS), "CHECKBOX",
    ["Use Advanced Vault System", "If Advanced Vault System is loaded (on the server), AI climb and vault with its animations. Its Spartans Expansion lets OPTRE Spartans climb too."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(scanBudget), "SLIDER",
    ["Scan time per frame (ms)", "Host time spent scanning each frame. Higher scans faster but costs more frame rate while it runs."],
    _category, [1, 20, 6, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(bakeSpeed), "LIST",
    ["Editor bake speed", "Fast bakes several times quicker but the editor stutters while it runs. Background keeps the editor smooth so you can keep working elsewhere."],
    _category, [["FAST", "BACKGROUND"], ["Fast", "Background (smooth)"], 0], 0
] call CBA_fnc_addSetting;

[
    QGVAR(spotSize), "SLIDER",
    ["Spot size (m)", "How far apart the walk network's spots are. Smaller = a tighter, denser network that follows narrow walkways and thin corridors more closely (more spots, slower planning). A Walk Network logic can set its own."],
    _category, [1, 4, 3, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(parkourFalls), "CHECKBOX",
    ["Parkour: falls count", "In parkour areas, a man who falls stays fallen (off: he's put back on the last spot he stood on)."],
    _category, false, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Movement"];

[
    QGVAR(pace), "LIST",
    ["Default pace", "Pace of AI under a TrueNavMesh order unless ordered to run."],
    _category, [["WALK", "RUN"], ["Tactical walk", "Run"], 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(gameWalk), "LIST",
    ["Game walks open floor", "Straight stretches of a route the game's own walking may do (looks less stiff). Open floor: any open floor, inside too; the stretches are checked clear first. Outside only: open ground outdoors. Never: every step scripted (stiffest, never clips)."],
    _category, [["OPEN", "OUTSIDE", "NEVER"], ["Open floor (default)", "Outside only", "Never"], 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(dynamicBlock), "CHECKBOX",
    ["Vehicles and placed props block", "Vehicles (wrecks too) and props Zeus places during the mission cut the walk network where they stand (dropped weapons and other clutter don't); AI walk around them, and groups whose route runs through one plan again. Props placed in Eden before baking are already part of the network."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(turnRate), "SLIDER",
    ["Turn rate (degrees per second)", "How fast a unit walked by TrueNavMesh turns."],
    _category, [90, 720, 360, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(pieTime), "SLIDER",
    ["Corner check time (s)", "Pause at sharp corners and doors to look around them first. 0 = never pause."],
    _category, [0, 3, 0.7, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(openDoors), "CHECKBOX",
    ["Open doors", "TrueNavMesh open closed doors on their route. Locked doors make them find another way."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(stackGap), "SLIDER",
    ["Stack spacing (m)", "Distance between men following their leader in single file."],
    _category, [0.8, 5, 1.5, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(normalOutside), "CHECKBOX",
    ["Own AI out in the open", "A taken-over group standing on open ground outdoors (and a group hunting an enemy who's out in the open) runs on its own AI (vanilla or LAMBS) until it goes back inside."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Extras: hunting"];

[
    QGVAR(huntRange), "SLIDER",
    ["Hunt range (m)", "Hunting groups chase enemies within this distance."],
    _category, [20, 500, 150, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(huntKnows), "CHECKBOX",
    ["Hunters always know where you are", "Hunting groups chase the nearest enemy without needing to have spotted him (creature style)."],
    _category, false, 1
] call CBA_fnc_addSetting;


_category = [SETTINGS_CATEGORY, "Extras: breaching squads"];

[
    QGVAR(stackDoors), "CHECKBOX",
    ["Stack up and clear at doors", "Breaching squads (Zeus: TrueNavMesh > Make breaching squad) stack on the wall beside each door on their way while clearing, hunting or patrolling, go in one by one to the room's corners, and call it clear before moving on. Up to four go in; the leader comes last with the rest, who hold the hallway and replace anyone lost inside."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(breachGear), "CHECKBOX",
    ["Give breaching gear", "Making a breaching squad gives each man two flashbangs (ACE M84, if ACE is loaded)."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Combat"];

[
    QGVAR(ownSpotting), "CHECKBOX",
    ["TrueNavMesh spotting", "Men TrueNavMesh walks notice any enemy in plain sight within Close awareness at once, even behind them, and stop to shoot known enemies in sight within Engage range. Off: only what their own AI (vanilla or LAMBS) has spotted, closer to vanilla."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(spotRange), "SLIDER",
    ["Close awareness (m)", "Men TrueNavMesh walks notice any enemy in plain sight within this range at once, even behind them."],
    _category, [0, 60, 25, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(engageRange), "SLIDER",
    ["Engage range (m)", "Men TrueNavMesh walks stop to shoot at known enemies in sight within this range."],
    _category, [10, 400, 100, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reactToContact), "CHECKBOX",
    ["React to contact", "Groups TrueNavMesh walks that aren't under a Zeus Hold order go after enemies they know about (shots fired at or near them) but can't see: to the last known spot, then a search. Zeus Hold always holds."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(shareRange), "SLIDER",
    ["Call out contacts (m)", "When a man TrueNavMesh walks is shot at or hit, friendly groups within this range learn where the shooter is, so the whole area reacts, not just the man who was shot. 0 = off."],
    _category, [0, 300, 80, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(defendReact), "CHECKBOX",
    ["Defend when unsure or taking losses", "Instead of always charging off after a contact, a group that only heard where the enemy is, or has seen two or more friends die nearby, takes up positions facing the threat (corners, long views toward it, crouched). If it only heard gunfire, one or two men go and look while the rest cover. After a quiet spell it searches carefully (if it only heard) or goes back to what it was doing (if men died)."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(defendTime), "SLIDER",
    ["Defend for (s)", "How long a defending group holds its positions after the last loss nearby."],
    _category, [20, 600, 90, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(defendRange), "SLIDER",
    ["Losses count within (m)", "Friendly deaths this close to a group make it defend instead of hunting."],
    _category, [10, 200, 50, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(defendMemory), "SLIDER",
    ["Losses remembered for (s)", "How long a friendly death keeps counting."],
    _category, [20, 120, 90, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(crouchInContact), "CHECKBOX",
    ["Crouch when enemies are about", "Men TrueNavMesh walks move crouched (tactical pace) while their group knows of an enemy or is reaching a fight."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(coverMoves), "CHECKBOX",
    ["Small cover moves when stopped", "Men TrueNavMesh walks may step a few metres off their spot by themselves to take cover while standing still (the game's own cover moves). They're put back if they go over 4 m away, up or down a level, or off the walk network."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(peeks), "CHECKBOX",
    ["Peek around corners", "Men holding a spot with an enemy known close by (60 m) walk up to a corner or edge next to them, lean out on the side that shows him, aim and fire, and lean back in. On the move they lean around sharp corners and into doorways first. Only where there's a real edge to lean around."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(autoBreach), "CHECKBOX",
    ["Stack up at doors on the way to a fight", "Groups of two or more TrueNavMesh walks stack up at each door on their way to a fight and go in one by one to the room's corners (like breaching squads do). Men on their own stop at the door and look in first."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(grenades), "CHECKBOX",
    ["Grenades into rooms", "The man at a door throws a flashbang (ACE M84) or else a frag in first if an enemy is known just inside, and assault teams throw at enemies ahead who went out of sight or bunched up. Only with a clear path and no friendlies in the way or near the spot, and nobody walks in until it has gone off."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(grenadeLimit), "CHECKBOX",
    ["Grenade limit", "The game's own AI throws grenades with friendlies in the way. Walked men don't carry frags or flashbangs except for a throw TrueNavMesh has checked: one per team every 45 s, one per side at the same contact every 20 s, and one per door they stack up on. Held-back grenades come back on death (for looting) and when a man is let go. Off: the game's own AI throws as it likes."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(checkFire), "CHECKBOX",
    ["Hold fire with friendlies in the way", "Walked men don't shoot while a friendly (AI or player) is in their line of fire, and don't give covering fire past one. Blocked for a while, they pick another enemy or keep moving."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(overwatch), "CHECKBOX",
    ["Cover the men going", "While some of a group go for an enemy, the men holding who can see roughly where he is fire at it now and then to keep his head down."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(fallBack), "CHECKBOX",
    ["Fall back from bad spots", "A man hit at (or on his way to) his spot for a fight falls back to another one, and spots where men were hit or killed are given up."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(searchAfter), "CHECKBOX",
    ["Search when the enemy is lost", "When a group loses an enemy it went for (not killed), the men who went search the rooms around where he was last seen, then rejoin their group."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Walk networks"];

[
    QGVAR(takeOverMax), "SLIDER",
    ["Most men walked at once", "Every AI group (vanilla or LAMBS) whose leader is inside a walk network is walked by TrueNavMesh: its movement, teams, cover and leans inside structures. Out of every network for 8 s, it's the game's own AI again. This caps how many men are walked at the same time, per machine (server or headless client), split evenly between the sides with AI in walk networks (150: one side 150, three sides 50 each). Men over the cap hold where they are and still fight. AI in players' squads and garrisoned AI (pathing off) are left alone."],
    _category, [5, 300, 150, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(skipWebknight), "CHECKBOX",
    ["Leave Webknight AI alone", "Off (default): Webknight's Covenant are walked inside walk networks like any AI while they can't see their target, and fight with their own AI (strafing, melee...) once they can. On: they're left to their own AI completely."],
    _category, false, 1
] call CBA_fnc_addSetting;

[
    QGVAR(catchFalls), "CHECKBOX",
    ["Catch falls out of walk networks", "A guided man who drops through a floor or out of a structure's hull (scripted strafes and dodges, like Webknight's, can push AI through thin walls) and lands where there's no walk network is put back where he last stood."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(wallGuard), "CHECKBOX",
    ["Wall guard", "Inside a walk network, Webknight units (Covenant...) and Brutes can't leap, dodge, strafe or get knocked through walls, floors or ceilings, and nobody (players too) can be thrown through one by a Brute's hammer or a knockback: a move that crosses one is undone."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Squad brain"];

[
    QGVAR(squadBrain), "CHECKBOX",
    ["Squad brain", "One brain per side puts every AI group walked in a walk network into a team as soon as it's taken over (squads stay whole, lone men team up by walking distance, not straight-line distance), and gives teams jobs when there's an enemy about: Assault (moves on the enemy), Overwatch (follows an assault team a room behind, covering) or Hold (takes a spot in its own ground watching his way in). Teams with no job stand by and take hold positions by doorways one at a time. Off: men go back to their own groups, and the older Reach the fight is used instead."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(teamSize), "SLIDER",
    ["Men per team (lone men)", "Lone men (one-man groups) are put together in teams of up to this many. Teams that lose men take in lone men close by."],
    _category, [2, 8, 4, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(teamMax), "SLIDER",
    ["Largest team (squads)", "Squads placed as a squad stay one team up to this many men; bigger squads are split into teams of this size that work side by side."],
    _category, [2, 12, 8, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(teamRadius), "SLIDER",
    ["Teaming distance (m, walking)", "Men only team up if they can walk to each other in this many metres on the walk network."],
    _category, [5, 60, 20, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(assaultShare), "SLIDER",
    ["Assault share (%)", "Of the teams near a contact, about this share assault it (at least one)."],
    _category, [10, 100, 40, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(overwatchShare), "SLIDER",
    ["Overwatch share (%)", "Of the teams near a contact, about this share follow and cover an assault team. The rest hold."],
    _category, [0, 90, 30, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(overwatchTeams), "CHECKBOX",
    ["Overwatch teams", "Assault teams get a team following them about a room behind, holding the angles they passed and covering them."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(holdRange), "SLIDER",
    ["Contact range (m)", "Teams within this distance of a contact get a job (assault, overwatch, hold). Further away they stand by."],
    _category, [10, 300, 100, 0], 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Reach the fight"];

[
    QGVAR(reachFight), "CHECKBOX",
    ["Reach the fight (squad brain off)", "Only used with the squad brain off. AI in a walk network that know about an enemy they can't see walk to a spot where they can (a window or ledge first, else down and around), then their own AI fights."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachRange), "SLIDER",
    ["Enemy range (m)", "Enemies further than this from the group are left to the group's own AI."],
    _category, [30, 500, 150, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachGoers), "SLIDER",
    ["Men who go at first", "How many men of a group set off for the fight at first. The rest hold where they are, so a room doesn't empty out at once."],
    _category, [1, 12, 2, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachStagger), "SLIDER",
    ["Seconds between men leaving", "Men set off one after another, this far apart."],
    _category, [0, 15, 3, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachEscalate), "SLIDER",
    ["Seconds before one more goes", "While nobody in the group can see the enemy, one more man goes this often. A man who goes and is killed or hit is backed up straight away."],
    _category, [5, 120, 20, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachEnemyCap), "SLIDER",
    ["Most men going for one enemy", "All groups together: once this many are on their way to the same enemy, other groups hold."],
    _category, [1, 30, 4, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachMuffle), "SLIDER",
    ["Chance per wall (heard enemies)", "An enemy nobody in the group can see is only acted on with this chance per wall between them (0.75: one wall 75%, two walls 56%). Rolled again every 20 s; enemies under 25 m away always count."],
    _category, [0, 1, 0.75, 2], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachMaxGroups), "SLIDER",
    ["Groups thinking per second", "Performance: at most this many groups decide where to go each second (the rest wait their turn)."],
    _category, [1, 50, 8, 0], 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Extras: breaching obstacles"];

[
    QGVAR(breach), "CHECKBOX",
    ["Breaching", "When there's no way through, AI under an order blow the obstacle in the way: someone plants a charge (a real ACE charge on a timer when ACE is loaded, so players can disarm it) and the group takes cover."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(breachMarkedOnly), "CHECKBOX",
    ["Breach marked props only", "Only blow objects marked breachable (Zeus right-click > TrueNavMesh > This prop > Mark breachable, or the Breachable module in Eden). Off: small unmarked props (under 7 m) may be blown too."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(breachAnyone), "CHECKBOX",
    ["Anyone can breach", "If nobody in the group carries an explosive charge, the leader plants one anyway. Off: only men carrying charges breach."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(breachTimer), "SLIDER",
    ["Breach charge timer (s)", "Seconds from planting to the blast."],
    _category, [5, 60, 15, 0], 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Zeus"];

[
    QGVAR(zeusChat), "LIST",
    ["Zeus chat messages", "What TrueNavMesh tells Zeus in chat."],
    _category, [[0, 1, 2], ["Off", "Important only (loading, scans, failures)", "Everything (each group's reactions too)"], 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(debug), "CHECKBOX",
    ["Debug log", "Write what TrueNavMesh does to the RPT log, for bug reports: every message, each group's orders, labels and routes, doors, climbs, guards, and a status line every minute. On while testing."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(zeusLabels), "CHECKBOX",
    ["Show group labels", "Zeus sees what each group with a TrueNavMesh order is doing above its leader."],
    _category, true, 0
] call CBA_fnc_addSetting;

[
    QGVAR(drawRange), "SLIDER",
    ["Network draw range (m)", "When the walk network is shown, it is drawn this far around the spot the Zeus camera is looking at."],
    _category, [5, 300, 80, 0], 0
] call CBA_fnc_addSetting;
