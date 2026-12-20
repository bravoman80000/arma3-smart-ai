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
 * Guiding (guideTick) walks the men who go; their own AI fights once they see him.
 * Webknight AI (setting) and Brutes go straight for the enemy (melee), with the same limits.
 */
if (!GVAR(reachFight) || {!GVAR(guideAI) && {!GVAR(guideWebknight)}}) exitWith {
    {
        private _it = _x getVariable QGVAR(intent);
        if (!isNil "_it") then {_it set ["why", "setting off"]};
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

private _fnc_hold = {
    params ["_u"];
    _u setVariable [QGVAR(intentHold), getPosASL _u];
    if (local _u) then {doStop _u} else {[_u] remoteExec ["doStop", _u]};
};

// One more man sets off, if the limits allow. Returns true if one did.
private _fnc_addGoer = {
    params ["_group", "_it"];
    private _en = _it get "enemy";
    private _total = 0;
    {
        private _o = _x getVariable QGVAR(intent);
        if (!isNil "_o" && {(_o get "enemy") isEqualTo _en}) then {_total = _total + ({alive (_x select 0)} count (_o get "goers"))};
    } forEach GVAR(intentGroups);
    if (_total >= GVAR(reachEnemyCap)) exitWith {false};
    private _goers = _it get "goers";
    private _gone = _goers apply {_x select 0};
    private _cands = (units _group) select {alive _x && {!isPlayer _x} && {!(_x in _gone)} && {isNull objectParent _x}};
    if (_cands isEqualTo []) exitWith {false};
    private _fire = _it get "fire";
    _cands = _cands apply {[[_x, _group, _fire] call _fnc_role, _x]};
    _cands sort true;
    private _u = (_cands select 0) select 1;
    private _spots = _it get "spots";
    if (_spots isEqualTo []) exitWith {false};
    private _spot = (_spots select ((count _goers) mod (count _spots))) select 0;
    private _depart = (_it getOrDefault ["nextDepart", 0]) max _now;
    _it set ["nextDepart", _depart + GVAR(reachStagger)];
    _goers pushBack [_u, damage _u];
    if (isNil {_u getVariable QGVAR(intentHold)}) then {[_u] call _fnc_hold};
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
    private _spots = [_area, _from, _P, _it get "enemy", 6, _melee] call FUNC(intentSpots);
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
                _u setVariable [QGVAR(intentGoal), [(_spots select (_forEachIndex mod count _spots)) select 0, _ig select 1]];
            };
        } forEach (_it get "goers");
    };
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2: enemy at %3, %4 spot(s), %5", _now toFixed 1, groupId _group, _P apply {round _x}, count _spots,
        ["none can see him, going as close as possible", ["can see him", "firing point on our level"] select (_it get "fire")] select ((_spots param [0, [[], false]]) select 1)]};
};

private _fnc_group = {
    params ["_group"];
    private _it = _group getVariable QGVAR(intent);
    private _fnc_stop = {
        params ["_why"];
        if (!isNil "_it") then {_it set ["why", _why]; [_group] call FUNC(intentEnd)};
    };
    private _leader = leader _group;
    if (isNull _group || {!alive _leader} || {isPlayer _leader} || {!local _group}) exitWith {["no leader / not local"] call _fnc_stop};
    if ((units _group) findIf {isPlayer _x} != -1) exitWith {["player's group"] call _fnc_stop};
    private _wbk = !isNil {_leader getVariable "WBK_AI_AttachedHandlers"};
    if (_wbk && {!GVAR(reachWebknight) || {!GVAR(guideWebknight)}}) exitWith {["Webknight off"] call _fnc_stop};
    if (!_wbk && {!GVAR(guideAI)}) exitWith {["guiding off"] call _fnc_stop};
    if (_group getVariable [QGVAR(noGuide), false]) exitWith {["guiding off for group"] call _fnc_stop};
    private _st = _group getVariable QGVAR(state);
    if (!isNil "_st" && {!(_st getOrDefault ["engine", false])}) exitWith {["TrueNavMesh order"] call _fnc_stop};
    if ((_group getVariable [QGVAR(guideGoal), []]) isNotEqualTo []) exitWith {["Zeus move"] call _fnc_stop};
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
        private _ens = ((_leader targets [true, GVAR(reachRange)]) select {alive _x}) apply {[_leader distance _x, _x]};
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
    {
        if (_forEachIndex < 6 && {alive _x} && {([_x, "VIEW", _en] checkVisibility [eyePos _x, aimPos _en]) > 0.3}) exitWith {_see = true};
    } forEach units _group;
    private _seen = _group getVariable [QGVAR(intentSeen), createHashMap];
    _group setVariable [QGVAR(intentSeen), _seen];
    if (_see) then {_seen set [hashValue _en, _now]};

    if (isNil "_it") exitWith {
        // Not yet: wait until nobody has seen him for 5 s.
        private _watch = _group getVariable [QGVAR(intentWatch), [objNull, _now]];
        if (_see || {(_watch select 0) isNotEqualTo _en}) exitWith {_group setVariable [QGVAR(intentWatch), [_en, _now]]};
        if (_now - (_watch select 1) < 5) exitWith {};
        // Only heard (never seen by the group): a chance per wall in between.
        if (_now - (_seen getOrDefault [hashValue _en, -1e9]) > 30 && {GVAR(reachMuffle) < 1}) then {
            private _walls = count (lineIntersectsSurfaces [eyePos _leader, _P vectorAdd [0, 0, 1.2], _leader, _en, true, 8, "GEOM", "NONE", true]);
            if (_walls > 0 && {random 1 > GVAR(reachMuffle) ^ _walls}) then {
                _ignore set [hashValue _en, _now + 60];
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
            ["planT", -1e9], ["fire", false], ["melee", _wbk || {"brute" in toLowerANSI typeOf _leader}], ["nextDepart", _now], ["lastSee", -1e9]
        ];
        _group setVariable [QGVAR(intent), _it];
        GVAR(intentGroups) pushBackUnique _group;
        if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2 (%3 men): going for %4 (%5), %6 m away, %7 m above/below", _now toFixed 1, groupId _group, count units _group, _en, typeOf _en, round (_me distance _P), round ((_P select 2) - (_me select 2))]};
        {if (alive _x && {!isPlayer _x}) then {[_x] call _fnc_hold}} forEach units _group;
        [_group, _it, _area, _P] call _fnc_spots;
        for "_m" from 1 to GVAR(reachGoers) do {[_group, _it] call _fnc_addGoer};
    };

    // Going: keep it up to date.
    if (_see) then {_it set ["lastSee", _now]};
    if ((_P distance (_it get "P")) > 8 && {_now - (_it get "planT") > 8} && {!_see}) then {[_group, _it, _area, _P] call _fnc_spots};
    private _goers = _it get "goers";
    private _backup = 0;
    {
        _x params ["_u", "_dmg"];
        if (!alive _u) then {_backup = _backup + 1; _goers set [_forEachIndex, objNull]} else {
            if (damage _u > _dmg + 0.05) then {_backup = _backup + 1; _x set [1, damage _u]};
        };
    } forEach _goers;
    _goers = _goers - [objNull];
    _it set ["goers", _goers];
    for "_m" from 1 to _backup do {[_group, _it] call _fnc_addGoer};
    if (!_see && {_now - (_it get "lastSee") > 5} && {_now - (_it get "lastAdd") > GVAR(reachEscalate)}) then {
        if !([_group, _it] call _fnc_addGoer) then {_it set ["lastAdd", _now]};
    };
    // Men holding stay put (their own AI, LAMBS or Webknight may try to move them on).
    {
        private _h = _x getVariable QGVAR(intentHold);
        if (!isNil "_h" && {alive _x} && {(_x getVariable [QGVAR(intentGoal), []]) isEqualTo []}) then {
            private _ed = expectedDestination _x;
            if ((_ed select 1) != "DoNotPlan" && {((AGLToASL (_ed select 0)) distance2D _h) > 3}) then {
                if (local _x) then {doStop _x} else {[_x] remoteExec ["doStop", _x]};
            };
        };
    } forEach units _group;

    private _lvl = round (((_P select 2) - (_me select 2)) / 3);
    private _going = {alive (_x select 0)} count _goers;
    _group setVariable [QGVAR(intentLabel), format ["%1: %2 going, %3 holding%4",
        ["Reaching fight", "Fighting (can see him)"] select _see, _going, ({alive _x} count units _group) - _going,
        switch (true) do {
            case (_lvl > 0): {format [" (enemy %1 floor(s) up)", _lvl]};
            case (_lvl < 0): {format [" (enemy %1 floor(s) down)", -_lvl]};
            default {""};
        }
    ]];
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
