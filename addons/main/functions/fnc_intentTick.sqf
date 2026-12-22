#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Reach the fight (once a second, where AI groups are local). The group's own AI still
 * decides what it knows and how it fights; this only answers "where do I stand to fight
 * him?", which Arma's AI can't work out inside structures (it doesn't plan between
 * floors of placed buildings).
 *
 * A group in a walk network that knows about an enemy nobody in it can see (for 5 s):
 *  - picks spots that can see where the enemy is (windows and ledges close by first,
 *    else down and around), or the spot closest to him if none can;
 *  - sends only a few men (setting), one after another, by role: riflemen first, machine
 *    gunners and marksmen first when the spot is a firing point on the group's own level,
 *    medic and leader last. The rest hold where they are;
 *  - one more goes every so often while nobody can see the enemy, and right away when
 *    one of them is killed or hit; all groups together send at most a set number of men
 *    at one enemy;
 *  - an enemy only heard through walls is acted on with a chance per wall.
 * Only groups TrueNavMesh walks (every AI group inside a walk network): a group of one
 * or two goes as a whole; from bigger groups each man who goes is split off into a group of his own that
 * walks to his spot and holds it, and rejoins his group when it's over (intentEnd).
 * Webknight AI (setting) and Brutes go straight for the enemy (melee), with the same limits.
 */
// (The squad brain does this job with teams when it's on, see brainTick.)
if (!GVAR(reachFight) || {GVAR(squadBrain)}) exitWith {
    {
        private _it = _x getVariable QGVAR(intent);
        if (!isNil "_it") then {_it set ["why", ["setting off", "squad brain on"] select GVAR(squadBrain)]};
        [_x] call FUNC(intentEnd);
    } forEach +GVAR(intentGroups);
};
if (count GVAR(areas) == 0) exitWith {};

private _now = CBA_missionTime;

// Who goes first: lower goes earlier.
private _fnc_role = {
    params ["_u", "_group", "_fire"];
    if (_u == leader _group) exitWith {100};
    if (_u getUnitTrait "medic") exitWith {60};
    private _cur = toLowerANSI getText (configFile >> "CfgWeapons" >> primaryWeapon _u >> "cursor");
    if (_cur in ["mg", "srifle"] || {secondaryWeapon _u != ""}) exitWith {[30, 5] select _fire};
    10 + random 1
};


// Shared plans (per side, not knowledge): the living men of this side going for this enemy,
// across all groups.
private _fnc_sideGoers = {
    params ["_side", "_en"];
    private _men = [];
    {
        private _o = _x getVariable QGVAR(intent);
        if (!isNil "_o" && {side _x == _side} && {(_o get "enemy") isEqualTo _en}) then {
            {if (alive (_x select 0)) then {_men pushBack (_x select 0)}} forEach (_o get "goers");
        };
    } forEach GVAR(intentGroups);
    _men
};

// What a man's weapon wants: 0 close (shotguns, SMGs, pistols: go down and in), 1 either
// (rifles, ARs), 2 from above (DMRs, snipers). Cached per weapon class.
private _fnc_kind = {
    params ["_u"];
    private _w = primaryWeapon _u;
    if (_w == "") exitWith {0};
    private _k = GVAR(weaponKind) getOrDefault [_w, -1];
    if (_k isEqualTo -1) then {
        private _cfg = configFile >> "CfgWeapons" >> _w;
        private _cur = toLowerANSI getText (_cfg >> "cursor");
        private _mags = getArray (_cfg >> "magazines");
        private _ammo = if (_mags isEqualTo []) then {""} else {getText (configFile >> "CfgMagazines" >> (_mags select 0) >> "ammo")};
        private _a = configFile >> "CfgAmmo" >> _ammo;
        private _la = toLowerANSI _ammo;
        private _shot = getText (_a >> "simulation") == "shotSpread" || {"pellet" in _la} || {"buck" in _la} || {"slug" in _la} || {"gauge" in _la};
        _k = switch (true) do {
            case (_shot || {_cur in ["smg"]}): {0};
            case (_cur == "srifle"): {2};
            default {1};
        };
        GVAR(weaponKind) set [_w, _k];
    };
    _k
};

// A spot for this man: from above (a firing point over the enemy) or down on his floor,
// by weapon. ARs and riflemen go either way (more often down when someone already holds
// above), DMRs and snipers mostly stay up, shotguns and SMGs go down. Spots others of
// the group already went for are taken last.
private _fnc_pick = {
    params ["_u", "_it"];
    private _spots = _it get "spots";
    if (_spots isEqualTo []) exitWith {[]};
    private _P = _it get "P";
    // Shared plans: spots any man of this side already went for, for this enemy.
    private _taken = (([side group _u, _it get "enemy"] call _fnc_sideGoers) select {_x != _u}) apply {(_x getVariable [QGVAR(intentGoal), [[0, 0, -1e6]]]) select 0};
    private _highTaken = _taken findIf {((_x select 2) - (_P select 2)) > 2} != -1;
    private _wantHigh = switch ([_u] call _fnc_kind) do {
        case 2: {random 1 < 0.85};
        case 0: {random 1 < 0.1};
        default {random 1 < ([0.5, 0.3] select _highTaken)};
    };
    private _best = [];
    private _bestS = -1e9;
    {
        _x params ["_q", "_los", "_cover"];
        private _el = (_q select 2) - (_P select 2);
        private _high = _el > 2;
        private _s = (100 - _forEachIndex * 3) + ([0, 15] select _los) + ([0, 6] select _cover);
        if (_wantHigh isEqualTo _high) then {_s = _s + 40};
        if (!_wantHigh && {abs _el < 1.5}) then {_s = _s + 10};
        if (_taken findIf {(_x distance _q) < 1.5} != -1) then {_s = _s - 60};
        // Spots where men were hit or killed: given up (each costs more).
        {if ((_x distance _q) < 3) then {_s = _s - 80}} forEach (_it getOrDefault ["bad", []]);
        if (_s > _bestS) then {_bestS = _s; _best = _q};
    } forEach _spots;
    _best
};

// One more man sets off, if the limits allow. Returns true if one did.
private _fnc_addGoer = {
    params ["_group", "_it"];
    private _en = _it get "enemy";
    if (count ([side _group, _en] call _fnc_sideGoers) >= GVAR(reachEnemyCap)) exitWith {false};
    private _goers = _it get "goers";
    private _gone = _goers apply {_x select 0};
    private _cands = (units _group) select {alive _x && {!([_x] call FUNC(handsOff))} && {!(_x in _gone)} && {isNull objectParent _x}};
    if (_cands isEqualTo []) exitWith {false};
    private _fire = _it get "fire";
    _cands = _cands apply {[[_x, _group, _fire] call _fnc_role, _x]};
    _cands sort true;
    private _u = (_cands select 0) select 1;
    private _spots = _it get "spots";
    if (_spots isEqualTo []) exitWith {false};
    private _spot = [_u, _it] call _fnc_pick;
    private _depart = (_it getOrDefault ["nextDepart", 0]) max _now;
    _it set ["nextDepart", _depart + GVAR(reachStagger)];
    _goers pushBack [_u, damage _u];
    _u setVariable [QGVAR(intentGoal), [_spot, _depart]];
    _it set ["lastAdd", _now];
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2: %3 (%4) goes to %5 at +%6 s", _now toFixed 1, groupId _group, _u, typeOf _u, _spot apply {round _x}, (_depart - _now) toFixed 1]};
    true
};

// Fresh spots for where the enemy is now; men already going get the new ones.
private _fnc_spots = {
    params ["_group", "_it", "_area", "_P"];
    private _melee = _it get "melee";
    private _from = getPosASL leader _group;
    private _spots = [_area, _from, _P, _it get "enemy", 8, _melee] call FUNC(intentSpots);
    _it set ["spots", _spots];
    _it set ["P", _P];
    _it set ["planT", _now];
    private _first = _spots param [0, []];
    _it set ["fire", _first isNotEqualTo [] && {_first select 1} && {abs (((_first select 0) select 2) - (_from select 2)) < 2} && {((_first select 0) distance _from) < 40}];
    if (_spots isNotEqualTo []) then {
        {
            _x params ["_u"];
            private _ig = _u getVariable [QGVAR(intentGoal), []];
            if (alive _u && {_ig isNotEqualTo []}) then {
                _u setVariable [QGVAR(intentGoal), [[_u, _it] call _fnc_pick, _ig select 1]];
            };
        } forEach (_it get "goers");
    };
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2: enemy at %3, %4 spot(s), %5", _now toFixed 1, groupId _group, _P apply {round _x}, count _spots,
        ["none can see him, going as close as possible", ["can see him", "firing point on our level"] select (_it get "fire")] select ((_spots param [0, [[], false]]) select 1)]};
};

// Walked by TrueNavMesh: men whose turn has come set off (split off into a group of their
// own, or the whole group of one or two moves), and go to new spots when the enemy moved.
private _fnc_dispatch = {
    params ["_group", "_it", "_see"];
    private _spots = _it get "spots";
    if (_spots isEqualTo []) exitWith {};
    if (_it get "whole") exitWith {
        private _spot = _it getOrDefault ["wholeSpot", []];
        if (_spot isEqualTo [] || {(_it get "planT") != (_it getOrDefault ["wholeT", -1])}) then {
            _spot = [leader _group, _it] call _fnc_pick;
            _it set ["wholeSpot", _spot];
            // (Seen by the rest of the side as taken.)
            {_x setVariable [QGVAR(intentGoal), [_spot, _now]]} forEach units _group;
            _it set ["wholeT", _it get "planT"];
        };
        private _sent = _it get "sent";
        if (_sent isEqualTo [] || {!_see && {(_sent distance _spot) > 4}}) then {
            _it set ["sent", _spot];
            [_group, "MOVE", [_spot, "RUN"], true] call FUNC(order);
        };
    };
    {
        _x params ["_u"];
        private _ig = _u getVariable [QGVAR(intentGoal), []];
        if (alive _u && {_ig isNotEqualTo []} && {_now >= (_ig select 1)}) then {
            private _spot = _ig select 0;
            private _cg = _u getVariable [QGVAR(intentChild), grpNull];
            if (isNull _cg || {group _u != _cg}) then {
                if (group _u == _group) then {[_group, _u, _spot, _it] call FUNC(intentSplit)};
            } else {
                private _cs = _cg getVariable QGVAR(state);
                if (!_see && {!isNil "_cs"} && {((_u getVariable [QGVAR(intentSent), [0, 0, 0]]) distance _spot) > 4} && {(_cs get "task") in ["HOLD", "MOVE"]}) then {
                    _u setVariable [QGVAR(intentSent), _spot];
                    [_cg, "MOVE", [_spot, "RUN"]] call FUNC(order);
                };
            };
        };
    } forEach (_it get "goers");
};

private _fnc_group = {
    params ["_group"];
    // A man split off to reach the fight: his group runs it. On his own once it's gone.
    if (!isNil {_group getVariable QGVAR(intentParent)}) exitWith {
        private _par = _group getVariable [QGVAR(intentParent), grpNull];
        if (isNull _par || {(units _par) findIf {alive _x} == -1} || {isNil {_par getVariable QGVAR(intent)}}) then {
            _group setVariable [QGVAR(intentParent), nil];
        };
    };
    private _it = _group getVariable QGVAR(intent);
    private _fnc_stop = {
        params ["_why"];
        if (!isNil "_it") then {_it set ["why", _why]; [_group] call FUNC(intentEnd)};
    };
    private _leader = leader _group;
    if (isNull _group || {!alive _leader} || {isPlayer _leader} || {!local _group}) exitWith {["no leader / not local"] call _fnc_stop};
    if ((units _group) findIf {isPlayer _x} != -1) exitWith {["player's group"] call _fnc_stop};
    private _wbk = !isNil {_leader getVariable "WBK_AI_AttachedHandlers"};

    if (_group getVariable [QGVAR(noGuide), false]) exitWith {["guiding off for group"] call _fnc_stop};
    private _st = _group getVariable QGVAR(state);
    private _scripted = !isNil "_st" && {!(_st getOrDefault ["engine", false])};
    // Walked by TrueNavMesh: only while it stands by or is on one of its own moves, not
    // under a Zeus order.
    if (_scripted && {
        private _t = _st get "task";
        !((_t == "HOLD" && {!(_st getOrDefault ["stayPut", false]) || {_st getOrDefault ["reacting", false]}})
            || {_t == "MOVE" && {_st getOrDefault ["reacting", false]}})
    }) exitWith {["TrueNavMesh order"] call _fnc_stop};
    // Only while TrueNavMesh walks the group.
    if (!_scripted) exitWith {["not walked by TrueNavMesh"] call _fnc_stop};
    if ((units _group) findIf {!isNull objectParent _x} != -1) exitWith {["in a vehicle"] call _fnc_stop};

    // Which enemy: the one already going for while the group still knows about him,
    // else the nearest known one not ruled out.
    private _ignore = _group getVariable [QGVAR(intentIgnore), createHashMap];
    private _en = objNull;
    if (!isNil "_it") then {
        private _e = _it get "enemy";
        if (alive _e && {(_leader knowsAbout _e) > 0.1}) then {_en = _e};
    };
    if (isNull _en) then {
        // Enemies others of the side are already going for count as further away, so
        // groups spread over the enemies they know of instead of all piling onto one.
        private _ens = ((_leader targets [true, GVAR(reachRange)]) select {alive _x}) apply {[(_leader distance _x) + 15 * count ([side _group, _x] call _fnc_sideGoers), _x]};
        _ens sort true;
        {
            private _e = _x select 1;
            if (_now >= (_ignore getOrDefault [hashValue _e, -1])) exitWith {_en = _e};
        } forEach _ens;
    };
    if (isNull _en) exitWith {["enemy gone or forgotten"] call _fnc_stop};
    private _k = _leader targetKnowledge _en;
    // Where he is. (targetKnowledge's position isn't sea level based, which made floors
    // come out wrong: "enemy 12 floors down" for the floor below. For finding the way there
    // his real position will do.)
    private _P = getPosASL _en;
    if (time - (_k param [2, time]) > 120 && {time - (_k param [3, time]) > 120}) exitWith {["enemy not seen or heard for 2 min"] call _fnc_stop};

    // Only inside (or right by) a walk network.
    private _me = getPosASL _leader;
    private _area = [[_me]] call FUNC(findArea);
    if (count _area == 0 && {!isNil "_it"}) then {
        // The leader may have gone ahead: any of the group in it?
        private _in = (units _group) findIf {alive _x && {count ([[getPosASL _x]] call FUNC(findArea)) > 0}};
        if (_in >= 0) then {_area = [[getPosASL (units _group select _in)]] call FUNC(findArea)};
    };
    if (count _area == 0) exitWith {["left the walk network"] call _fnc_stop};

    // Can anyone in the group see him?
    private _see = false;
    private _mates = units _group;
    if (!isNil "_it") then {{if (!isNull _x) then {_mates append units _x}} forEach (_it getOrDefault ["children", []])};
    {
        if (_forEachIndex < 8 && {alive _x} && {([_x, "VIEW", _en] checkVisibility [eyePos _x, aimPos _en]) > 0.3}) exitWith {_see = true};
    } forEach _mates;
    private _seen = _group getVariable [QGVAR(intentSeen), createHashMap];
    _group setVariable [QGVAR(intentSeen), _seen];
    if (_see) then {_seen set [hashValue _en, _now]};

    if (isNil "_it") exitWith {
        // Not yet: wait until nobody has seen him for 5 s.
        private _watch = _group getVariable [QGVAR(intentWatch), [objNull, _now]];
        if (_see || {(_watch select 0) isNotEqualTo _en}) exitWith {_group setVariable [QGVAR(intentWatch), [_en, _now]]};
        if (_now - (_watch select 1) < 5) exitWith {};
        // Only heard (never seen by the group): a chance per wall in between.
        // (Close by, under 25 m, always: that was a fight next door they ignored.)
        if (_now - (_seen getOrDefault [hashValue _en, -1e9]) > 30 && {GVAR(reachMuffle) < 1} && {(_leader distance _en) > 25}) then {
            private _walls = count (lineIntersectsSurfaces [eyePos _leader, _P vectorAdd [0, 0, 1.2], _leader, _en, true, 8, "GEOM", "NONE", true]);
            if (_walls > 0 && {random 1 > GVAR(reachMuffle) ^ _walls}) then {
                // Rolled again in 20 s (the fight goes on, they hear more of it).
                _ignore set [hashValue _en, _now + 20];
                _group setVariable [QGVAR(intentIgnore), _ignore];
                if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2: heard %3 through %4 wall(s), not going (rolled)", _now toFixed 1, groupId _group, _en, _walls]};
            } else {
                _group setVariable [QGVAR(intentWatch), [_en, _now - 1e4]];
            };
        } else {
            _group setVariable [QGVAR(intentWatch), [_en, _now - 1e4]];
        };
        if (_now < (_ignore getOrDefault [hashValue _en, -1])) exitWith {};
        // Go.
        _it = createHashMapFromArray [
            ["enemy", _en], ["P", _P], ["spots", []], ["goers", []], ["start", _now], ["lastAdd", _now],
            ["planT", -1e9], ["fire", false], ["melee", _wbk || {"brute" in toLowerANSI typeOf _leader}], ["nextDepart", _now], ["lastSee", -1e9],
            ["scripted", _scripted], ["whole", ({alive _x} count units _group) <= 2], ["children", []], ["sent", []]
        ];
        _group setVariable [QGVAR(intent), _it];
        GVAR(intentGroups) pushBackUnique _group;
        if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2 (%3 men): going for %4 (%5), %6 m away, %7 m above/below", _now toFixed 1, groupId _group, count units _group, _en, typeOf _en, round (_me distance _P), round ((_P select 2) - (_me select 2))]};
        if ((_st get "task") != "HOLD") then {
            // Stop where it is (it was walking to where its own AI wanted).
            [_group, "HOLD", [], true] call FUNC(order);
            _st set ["stayPut", false];
        };
        [_group, _it, _area, _P] call _fnc_spots;
        if (_it get "whole") then {
            {if (alive _x) then {(_it get "goers") pushBack [_x, damage _x]}} forEach units _group;
        } else {
            for "_m" from 1 to GVAR(reachGoers) do {[_group, _it] call _fnc_addGoer};
        };
        [_group, _it, _see] call _fnc_dispatch;
    };

    // Going: keep it up to date.
    if (_see) then {_it set ["lastSee", _now]};
    if ((_P distance (_it get "P")) > 8 && {_now - (_it get "planT") > 8} && {!_see}) then {[_group, _it, _area, _P] call _fnc_spots};
    private _goers = _it get "goers";
    private _backup = 0;
    {
        _x params ["_u", "_dmg"];
        private _spotWas = (_u getVariable [QGVAR(intentGoal), []]) param [0, []];
        if (!alive _u) then {
            _backup = _backup + 1;
            _goers set [_forEachIndex, objNull];
            if (_spotWas isNotEqualTo []) then {
                private _bad = _it getOrDefault ["bad", []];
                _bad pushBack _spotWas;
                _it set ["bad", _bad];
            };
        } else {
            if (damage _u > _dmg + 0.05) then {
                _backup = _backup + 1;
                _x set [1, damage _u];
                // Hit at (or on the way to) his spot: fall back to another one.
                if (_spotWas isNotEqualTo [] && {GVAR(fallBack)}) then {
                    private _bad = _it getOrDefault ["bad", []];
                    _bad pushBack _spotWas;
                    _it set ["bad", _bad];
                    private _new = [_u, _it] call _fnc_pick;
                    if (_new isNotEqualTo [] && {(_new distance _spotWas) > 3}) then {
                        _u setVariable [QGVAR(intentGoal), [_new, _now]];
                        private _cg = _u getVariable [QGVAR(intentChild), grpNull];
                        private _mover = [grpNull, _group] select (_it get "whole");
                        if (!isNull _cg && {group _u == _cg}) then {_mover = _cg};
                        if (!isNull _mover) then {
                            _u setVariable [QGVAR(intentSent), _new];
                            if (_it get "whole") then {_it set ["wholeSpot", _new]; _it set ["sent", _new]};
                            [_mover, "MOVE", [_new, "RUN"], _it get "whole"] call FUNC(order);
                            if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2: %3 hit at %4, falling back to %5", _now toFixed 1, groupId _group, _u, _spotWas apply {round _x}, _new apply {round _x}]};
                        };
                    };
                };
            };
        };
    } forEach _goers;
    _goers = _goers - [objNull];
    _it set ["goers", _goers];
    if !(_it get "whole") then {
        for "_m" from 1 to _backup do {[_group, _it] call _fnc_addGoer};
        if (!_see && {_now - (_it get "lastSee") > 5} && {_now - (_it get "lastAdd") > GVAR(reachEscalate)}) then {
            if !([_group, _it] call _fnc_addGoer) then {_it set ["lastAdd", _now]};
        };
    };
    [_group, _it, _see] call _fnc_dispatch;
    // Cover the men going: while one of them is on his way, a couple of those holding who
    // can see roughly where the enemy is fire at it now and then.
    if (GVAR(overwatch) && {!_see} && {!(_it get "whole")} && {_now >= (_it getOrDefault ["nextCover", 0])}) then {
        _it set ["nextCover", _now + 3 + random 2];
        private _moving = (_it get "children") findIf {
            private _cs = _x getVariable QGVAR(state);
            !isNull _x && {!isNil "_cs"} && {(_cs get "task") == "MOVE"}
        } != -1;
        if (_moving) then {
            private _gone = (_it get "goers") apply {_x select 0};
            private _n = 0;
            {
                private _uu = _x getVariable QGVAR(state);
                if (_n < 2 && {alive _x} && {!(_x in _gone)} && {!isNil "_uu"} && {(_uu getOrDefault ["mode", ""]) == "STAND"}
                    && {([_x, "VIEW", _en] checkVisibility [eyePos _x, _P vectorAdd [0, 0, 1]]) > 0.15}
                    && {!GVAR(checkFire) || {isNull ([_x, _P vectorAdd [0, 0, 1], 1.2] call FUNC(friendsOnLine))}}
                ) then {
                    _uu set ["coverP", _P vectorAdd [0, 0, 1]];
                    _uu set ["coverUntil", _now + 6];
                    _x doSuppressiveFire (ASLToAGL (_P vectorAdd [0, 0, 1]));
                    _n = _n + 1;
                };
            } forEach units _group;
            if (_n > 0 && {GVAR(debug)}) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2: %3 man/men covering", _now toFixed 1, groupId _group, _n]};
        };
    };

    private _dz = round ((_P select 2) - (_me select 2));
    private _going = {alive (_x select 0)} count _goers;
    private _gone = _goers apply {_x select 0};
    private _label = format ["%1: %2 going, %3 holding%4",
        ["Reaching fight", "Fighting (can see him)"] select _see, _going, {alive _x && {!(_x in _gone)}} count units _group,
        switch (true) do {
            case (_dz > 2): {format [" (enemy %1 m above)", _dz]};
            case (_dz < -2): {format [" (enemy %1 m below)", -_dz]};
            default {""};
        }
    ];
    _group setVariable [QGVAR(intentLabel), _label];
};

// Groups already going first, then the rest in turns, a few each second.
GVAR(intentGroups) = GVAR(intentGroups) select {!isNull _x};
if (GVAR(intentQueue) isEqualTo []) then {
    GVAR(intentQueue) = allGroups select {local _x && {!(_x in GVAR(intentGroups))} && {alive leader _x} && {!isPlayer leader _x} && {(leader _x) isKindOf "CAManBase"}};
};
private _budget = GVAR(reachMaxGroups);
{
    [_x] call _fnc_group;
    _budget = _budget - 1;
} forEach +GVAR(intentGroups);
while {_budget > 0 && {GVAR(intentQueue) isNotEqualTo []}} do {
    private _grp = GVAR(intentQueue) deleteAt 0;
    if (!isNull _grp && {!(_grp in GVAR(intentGroups))}) then {
        // Cheap check first: only groups that know an enemy.
        if (count ((leader _grp) targets [true, GVAR(reachRange)]) > 0) then {
            [_grp] call _fnc_group;
            _budget = _budget - 1;
        };
    };
};
