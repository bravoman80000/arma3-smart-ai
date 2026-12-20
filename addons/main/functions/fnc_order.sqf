#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Gives a group an order. Runs where the group is local (server or headless client);
 * Zeus orders are passed on to that machine.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Order <STRING>
 *    "SMART"  make smart and hold
 *    "NORMAL" back to normal AI
 *    "HOLD"   stop and hold
 *    "MOVE"   [destination ASL, pace "WALK"/"RUN"]
 *    "CLEAR"  [centre ASL, radius]  search every spot in the area
 *    "PATROL" [centre ASL, radius]  keep sweeping the rooms of the area at random
 *    "HUNT"   [] chase the nearest enemy (a Zeus hunt always knows where enemies are)
 *    "LEASH"  [centre ASL, radius]  never chase or search beyond this (orders from Zeus still go anywhere)
 *    "UNLEASH" []
 * 2: Arguments <ARRAY> (default: [])
 * 3: TrueNavMesh's own reaction to contact, not a Zeus order <BOOL> (default: false)
 */
params ["_group", "_task", ["_args", []], ["_reacting", false]];

if (isNull _group) exitWith {};
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Order %2 -> %3 %4%5", CBA_missionTime toFixed 1, groupId _group, _task, _args apply {if (_x isEqualType []) then {_x apply {if (_x isEqualType 0) then {round _x} else {_x}}} else {_x}}, ["", " (reaction)"] select _reacting]};
if (_task == "NORMAL") exitWith {
    // Released from an automatic walk: it stays off until Zeus guides it again.
    if (((_group getVariable [QGVAR(state), createHashMap]) getOrDefault ["auto", false])) then {_group setVariable [QGVAR(noGuide), true, true]};
    [_group] call FUNC(unmake);
};

// Webknight AI (Covenant, Flood...) keep their own AI: a move order is carried out by
// guiding them there (see guideTick) instead of walking them.
if (GVAR(skipWebknight) && {isNil {_group getVariable QGVAR(state)}} && {[_group] call FUNC(isWebknight)}) exitWith {
    switch (_task) do {
        case "MOVE": {
            private _dest = _args select 0;
            _group setVariable [QGVAR(guideGoal), _dest];
            {
                private _g = _x getVariable QGVAR(guide);
                if (!isNil "_g") then {_g set ["planT", -1e9]; _g set ["sent", []]};
            } forEach units _group;
            [format ["%1 (Webknight AI): guided there; it still fights what it sees on the way", groupId _group], 2] call FUNC(feedback);
        };
        case "NORMAL";
        case "HOLD": {_group setVariable [QGVAR(guideGoal), nil]};
        default {
            [format ["%1 is run by Webknight's AI: only Move / Run here work on it (it's guided there)", groupId _group]] call FUNC(feedback);
        };
    };
};

private _state = [_group] call FUNC(makeSmart);
if (isNil "_state") exitWith {};
if (_task == "SMART") exitWith {
    // Made smart by Zeus: walked by TrueNavMesh everywhere (its own AI picks where to
    // go, see autoTick), not only inside walk networks.
    _state set ["auto", true];
    _state set ["forced", true];
    _state set ["group", _group];
    _group setVariable [QGVAR(noGuide), nil, true];
};

// Breaching squad: stacks up and clears rooms at doors on its way.
if (_task == "BREACHSQUAD") exitWith {
    _group setVariable [QGVAR(breachSquad), true, true];
    if (GVAR(breachGear) && {isClass (configFile >> "CfgMagazines" >> "ACE_M84")}) then {
        {
            if (alive _x && {!isPlayer _x} && {"ACE_M84" countType magazines _x < 2}) then {
                for "_i" from 1 to 2 do {_x addMagazine "ACE_M84"};
            };
        } forEach units _group;
    };
    [format ["%1 is now a breaching squad", groupId _group], 2] call FUNC(feedback);
};
if (_task == "UNBREACHSQUAD") exitWith {
    _group setVariable [QGVAR(breachSquad), nil, true];
    _state deleteAt "entry";
};

if (_task == "LEASH") exitWith {
    _state set ["leash", _args];
    _group setVariable [QGVAR(leash), _args, true];
    [format ["%1: leashed to %2 m", groupId _group, round (_args select 1)], 2] call FUNC(feedback);
};
if (_task == "UNLEASH") exitWith {
    _state set ["leash", []];
    _group setVariable [QGVAR(leash), nil, true];
};

// What to go back to after reacting to contact: a patrol, or holding alert.
if (!_reacting) then {
    _state set ["base", [[], [_task, _args]] select (_task == "PATROL")];
    // Carried over if the group moves to another machine (headless client)
    _state set ["lastOrder", [_task, _args]];
};

private _leader = leader _group;
_state set ["task", _task];
// Zeus "Hold" means stay put even under fire; any other order leaves the group free to react.
_state set ["stayPut", _task == "HOLD"];
_state set ["reacting", _reacting];
_state set ["path", []];
_state set ["wp", 0];
_state set ["planId", (_state getOrDefault ["planId", 0]) + 1];
_state set ["planning", false];
_state set ["planFail", ""];
_state set ["needPlan", false];
_state set ["replans", 0];
_state set ["hops", 0];
_state deleteAt "breach";
_state deleteAt "entry";
if (!_reacting) then {
    _state set ["breaches", 0];
};
_state set ["huntOut", false];
_state set ["trailId", (_state get "trailId") + 1];
_state set ["trail", [[getPosASL _leader, EDGE_WALK, [], -1, -1]]];
_state set ["lookUntil", 0];

{
    private _u = _x getVariable QGVAR(state);
    if (!isNil "_u") then {
        // Finish any climb at once so the new order starts clean.
        private _act = _u getOrDefault ["act", []];
        if (_act isNotEqualTo []) then {
            _x setPosASL (_act select 1);
            _x setVariable [QGVAR(acting), nil];
            _x setVariable [QGVAR(lastGood), nil];
            _u set ["act", []];
            _u set ["mode", "STAND"];
            _x enableAI "ANIM";
        };
        _u set ["planId", (_u getOrDefault ["planId", 0]) + 1];
        _u set ["planning", false];
        _u set ["pauseUntil", 0];
    };
} forEach units _group;

// Standing up again (crouched while defending)
if (_task != "DEFEND") then {{_x setUnitPos "UP"} forEach units _group};
_state deleteAt "posMode";
_state set ["nextStance", 0];

switch (_task) do {
    case "MOVE": {
        _args params ["_dest", ["_pace", GVAR(pace)]];
        _state set ["dest", _dest];
        _state set ["pace", _pace];
        _state set ["needPlan", true];
        [_group, "Moving"] call FUNC(setStatus);
    };
    case "CLEAR": {
        _args params ["_center", ["_radius", 15]];
        _state set ["searchPos", [[], _center] select _reacting];
        _state set ["pace", "WALK"];
        _state set ["pending", createHashMap];
        _state set ["total", 0];
        [_state, _leader, _center, _radius] call FUNC(setupClear);
        [_group, "Clearing: preparing"] call FUNC(setStatus);
    };
    case "PATROL": {
        _args params ["_center", ["_radius", 25]];
        _state set ["pace", "WALK"];
        _state set ["pending", createHashMap];
        _state set ["total", 0];
        _state set ["patrol", [_center, _radius]];
        [_state, _leader, _center, _radius, 0.35] call FUNC(setupClear);
        [_group, "Patrolling"] call FUNC(setStatus);
    };
    case "HUNT": {
        _state set ["pace", "RUN"];
        _state set ["huntPos", []];
        _state set ["nextHunt", 0];
        _state set ["lastTarget", CBA_missionTime];
        [_group, "Hunting"] call FUNC(setStatus);
    };
    case "DEFEND": {
        _args params ["_threat", ["_fromLosses", false]];
        _state set ["threat", _threat];
        _state set ["defendLosses", _fromLosses];
        _state set ["defendUntil", CBA_missionTime + GVAR(defendTime)];
        _state set ["losses", ([side _group, getPosASL _leader] call FUNC(recentLosses)) select 0];
        _state set ["pace", "RUN"];
        private _area = [[getPosASL _leader]] call FUNC(findArea);
        private _slots = [_area, _leader, count units _group, _threat] call FUNC(defendSlots);
        if (_slots isEqualTo []) then {_slots = [getPosASL _leader]};
        _state set ["dest", _slots select 0];
        _state set ["defSlots", _slots select [1]];
        _state set ["needPlan", true];
        {_x setUnitPos "MIDDLE"} forEach units _group;
        [_group, "Defending"] call FUNC(setStatus);
    };
    default {
        _state set ["task", "HOLD"];
        {
            private _u = _x getVariable QGVAR(state);
            if (!isNil "_u") then {[_x, _u] call FUNC(stand)};
        } forEach units _group;
        [_group, ["Standing by", "Holding"] select (_task == "HOLD" && {_state getOrDefault ["stayPut", false]})] call FUNC(setStatus);
    };
};
