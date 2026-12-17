// Settings marked 1 are forced from the server, which runs the smart AI.

private _category = [SETTINGS_CATEGORY, "Scanning (advanced)"];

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
    ["Climb ledges", "Smart AI climb up ledges, boxes and walls."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(maxClimb), "SLIDER",
    ["Highest climb (m)", "Tallest ledge smart AI will climb up."],
    _category, [0.8, 3, 2.2, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(maxDrop), "SLIDER",
    ["Highest drop (m)", "Tallest ledge smart AI will jump down from."],
    _category, [0.8, 6, 3.5, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(allowVault), "CHECKBOX",
    ["Vault low obstacles", "Smart AI vault over low walls, fences, tables and through open windows."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(useAVS), "CHECKBOX",
    ["Use Advanced Vault System", "If Advanced Vault System is loaded (on the server), smart AI climb and vault with its animations. Its Spartans Expansion lets OPTRE Spartans climb too."],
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
    ["Default pace", "Pace of smart AI unless ordered to run."],
    _category, [["WALK", "RUN"], ["Tactical walk", "Run"], 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(turnRate), "SLIDER",
    ["Turn rate (degrees per second)", "How fast a moving smart unit turns."],
    _category, [90, 720, 360, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(pieTime), "SLIDER",
    ["Corner check time (s)", "Pause at sharp corners and doors to look around them first. 0 = never pause."],
    _category, [0, 3, 0.7, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(openDoors), "CHECKBOX",
    ["Open doors", "Smart AI open closed doors on their route. Locked doors make them find another way."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(stackGap), "SLIDER",
    ["Stack spacing (m)", "Distance between men following their leader in single file."],
    _category, [0.8, 5, 1.5, 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(followWaypoints), "CHECKBOX",
    ["Follow Zeus waypoints", "A waypoint given to a smart group becomes a smart move. The waypoint is used up. Full speed = run."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(engineWalk), "LIST",
    ["Game walks open stretches", "Where the game's own walking (smoother, natural) is used instead of Smart AI's scripted steering. Smart AI always steers through doorways, narrow spots, climbs and drops."],
    _category, [["ALL", "WIDE", "TERRAIN", "NEVER"], ["Every straight stretch (smoothest, default)", "Any open floor (rooms, yards)", "Open ground outdoors only", "Never (always scripted)"], 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(normalOutside), "CHECKBOX",
    ["Normal AI outside", "Out in the open, a smart group holding (or chasing an enemy who is also outside) is just normal Arma AI (and LAMBS). Smart AI takes over for orders and for anything inside structures."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Combat"];

[
    QGVAR(spotRange), "SLIDER",
    ["Close awareness (m)", "Smart AI notice any enemy in plain sight within this range at once, even behind them."],
    _category, [0, 60, 25, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(engageRange), "SLIDER",
    ["Engage range (m)", "Smart AI stop to shoot at known enemies in sight within this range."],
    _category, [10, 400, 100, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(reactToContact), "CHECKBOX",
    ["React to contact", "Smart groups that aren't under a Zeus Hold order go after enemies they know about (shots fired at or near them) but can't see. Zeus Hold always holds."],
    _category, true, 1
] call CBA_fnc_addSetting;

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
    QGVAR(shareRange), "SLIDER",
    ["Call out contacts (m)", "When a smart unit is shot at or hit, friendly groups (smart or not) within this range learn where the shooter is, so the whole area reacts, not just the man who was shot. 0 = off."],
    _category, [0, 300, 80, 0], 1
] call CBA_fnc_addSetting;

[
    QGVAR(defendReact), "CHECKBOX",
    ["Defend when unsure or taking losses", "Instead of always charging off after a contact, a group that only heard where the enemy is, or has seen two or more friends die nearby, takes up positions facing the threat (corners, long views toward it, crouched). After a quiet spell it searches carefully (if it only heard) or goes back to what it was doing (if men died)."],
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
    QGVAR(skipWebknight), "CHECKBOX",
    ["Leave Webknight AI alone", "Units driven by Webknight's scripted AI (Covenant, Zombies & Creatures...) are never made smart, so the two don't fight over them."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Breaching squads"];

[
    QGVAR(stackDoors), "CHECKBOX",
    ["Stack up and clear at doors", "Breaching squads (Zeus: Smart AI > Make breaching squad) stack on the wall beside each door on their way while clearing, hunting or patrolling, go in one by one to the room's corners, and call it clear before moving on. Up to four go in; the leader comes last with the rest, who hold the hallway and replace anyone lost inside."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(breachGear), "CHECKBOX",
    ["Give breaching gear", "Making a breaching squad gives each man two flashbangs (ACE M84, if ACE is loaded)."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Guiding (any AI, navigation only)"];

[
    QGVAR(guideAI), "CHECKBOX",
    ["Guide all AI through walk networks", "AI nobody made smart keep their own AI (vanilla or LAMBS: spotting, cover, fighting, where to go), but when they're inside a walk network, or heading into one, and can't walk straight there, Smart AI hands them the real way through as move points, opens doors and does climbs and ladders. Replaces the old Auto smart AI."],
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
    QGVAR(guideWebknight), "CHECKBOX",
    ["Guide Webknight AI", "Units run by Webknight's scripted AI (Covenant, Flood...) keep their own AI, but when their enemy is out of sight and inside (or they are inside) a walk network, Smart AI gives them the real way there as their move point and opens doors for them."],
    _category, true, 1
] call CBA_fnc_addSetting;

_category = [SETTINGS_CATEGORY, "Breaching"];

[
    QGVAR(breach), "CHECKBOX",
    ["Breaching", "When there's no way through, smart AI blow the obstacle in the way: someone plants a charge (a real ACE charge on a timer when ACE is loaded, so players can disarm it) and the group takes cover."],
    _category, true, 1
] call CBA_fnc_addSetting;

[
    QGVAR(breachMarkedOnly), "CHECKBOX",
    ["Breach marked props only", "Only blow objects marked breachable (Zeus right-click > Smart AI > This prop > Mark breachable, or the Breachable module in Eden). Off: small unmarked props (under 7 m) may be blown too."],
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
    ["Zeus chat messages", "What Smart AI tells Zeus in chat."],
    _category, [[0, 1, 2], ["Off", "Important only (loading, scans, failures)", "Everything (each group's reactions too)"], 1], 1
] call CBA_fnc_addSetting;

[
    QGVAR(debug), "CHECKBOX",
    ["Debug log", "Write every Smart AI message to the RPT log too, for bug reports."],
    _category, false, 1
] call CBA_fnc_addSetting;

[
    QGVAR(zeusLabels), "CHECKBOX",
    ["Show smart group labels", "Zeus sees what each smart group is doing above its leader."],
    _category, true, 0
] call CBA_fnc_addSetting;

[
    QGVAR(drawRange), "SLIDER",
    ["Network draw range (m)", "When the walk network is shown, it is drawn this far around the spot the Zeus camera is looking at."],
    _category, [5, 300, 80, 0], 0
] call CBA_fnc_addSetting;
