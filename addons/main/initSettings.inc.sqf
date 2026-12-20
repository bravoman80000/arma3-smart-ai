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
    QGVAR(spacing), "SLIDER",
    ["Scan spacing (m)", "Distance between sample points. Smaller finds narrow doorways more reliably but scans slower. 0.75 suits most buildings."],
    _category, [0.5, 1.5, 0.75, 2], 1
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
    QGVAR(moveMethod), "LIST",
    ["Movement method", "Animation: fully scripted steps along the route (precise, the default). Engine direct: the game walks each leg in a straight line (smoother, may wander)."],
    _category, [["ANIM", "DIRECT"], ["Animation (scripted)", "Engine direct"], 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(pace), "LIST",
    ["Default pace", "Pace of AI under a TrueNavMesh order unless ordered to run."],
    _category, [["WALK", "RUN"], ["Tactical walk", "Run"], 0], 1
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
    QGVAR(engineWalk), "LIST",
    ["Game walks open stretches", "Where the game's own walking (smoother, natural) is used instead of TrueNavMesh's scripted steering. TrueNavMesh always steers through doorways, narrow spots, climbs and drops."],
    _category, [["ALL", "WIDE", "TERRAIN", "NEVER"], ["Every straight stretch (smoothest, default)", "Any open floor (rooms, yards)", "Open ground outdoors only", "Never (always scripted)"], 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(normalOutside), "CHECKBOX",
    ["Hunters outside are normal AI", "A group hunting (Extras) an enemy who is out in the open is just normal Arma AI (and LAMBS) until the enemy goes inside."],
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


[
    QGVAR(skipWebknight), "CHECKBOX",
    ["Leave Webknight AI alone", "Units driven by Webknight's scripted AI (Covenant, Zombies & Creatures...) never take TrueNavMesh orders, so the two don't fight over them (they are still guided)."],
    _category, true, 1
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
    ["Peek around corners", "Men holding a spot with an enemy known close by (60 m) but out of sight lean out to the side (side-peek stance), or step out and lean for a wider corner, fire, and lean back in."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Guiding (any AI, navigation only)"];

[
    QGVAR(takeOver), "CHECKBOX",
    ["Walk AI inside walk networks", "On by default. AI groups inside a walk network are walked by TrueNavMesh itself (the game's own walking doesn't know the walls of placed structures and lets men clip through them). Their own AI (vanilla or LAMBS) still picks where to go (waypoints, combat moves) and does the spotting and fighting. Back to normal 8 s after leaving the network. Webknight AI and AI in players' squads are only guided. Off: everyone is only guided."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(takeOverMax), "SLIDER",
    ["Most men walked at once", "Cap on AI walked inside walk networks at the same time, per machine (server or headless client). Groups over the cap are guided instead."],
    _category, [5, 200, 40, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(guideAI), "CHECKBOX",
    ["Guide all AI through walk networks", "All AI keep their own AI (vanilla or LAMBS: spotting, cover, fighting, where to go), but when they're inside a walk network, or heading into one, and can't walk straight there, TrueNavMesh hands them the real way through as move points, opens doors and does climbs and ladders.."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(guideMax), "SLIDER",
    ["Most men guided at once", "Cap on AI guided through walk networks at the same time, per machine (server or headless client). Webknight units don't count."],
    _category, [5, 150, 30, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(guidePlayers), "CHECKBOX",
    ["Guide AI in players' squads", "AI in a player's group are guided to where the player sent them, or back to him, through walk networks. Players don't need the mod. AI that run on another player's machine are only helped back to him when stuck behind, without climbs or ladders."],
    _category, true, 1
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

[
    QGVAR(guideWebknight), "CHECKBOX",
    ["Guide Webknight AI", "Units run by Webknight's scripted AI (Covenant, Flood...) keep their own AI, but when their enemy is out of sight and inside (or they are inside) a walk network, TrueNavMesh gives them the real way there as their move point and opens doors for them."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Reach the fight"];

[
    QGVAR(reachFight), "CHECKBOX",
    ["Reach the fight", "AI in a walk network that know about an enemy they can't see walk to a spot where they can (a window or ledge first, else down and around), then their own AI fights. Doesn't change how they fight."],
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
    ["Chance per wall (heard enemies)", "An enemy nobody in the group can see is only acted on with this chance per wall between them (0.5: one wall 50%, two walls 25%). Rolled once per enemy."],
    _category, [0, 1, 0.5, 2], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reachWebknight), "CHECKBOX",
    ["Webknight AI too", "Covenant and other Webknight AI also reach the fight when their target is out of sight (straight to it, for melee), with the same limits on how many go."],
    _category, true, 1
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
