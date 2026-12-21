#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Moves a unit along a route one frame: legs, door opening, corner checks,
 * climbs, drops and vaults.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Route holder (has "path" and "wp"; a group state also records a trail) <HASHMAP>
 * 3: Pace <STRING>
 * 4: Frame time <NUMBER>
 * 5: Stop after this waypoint, -1 for the end <NUMBER> (default: -1)
 *
 * Return Value:
 * "MOVING", "WAIT", "DONE", "STUCK" or "BLOCKED" <STRING>
 */
params ["_unit", "_u", "_holder", "_pace", "_dt", ["_limit", -1]];

private _path = _holder get "path";
private _wp = _holder get "wp";
private _end = count _path - 1;
if (_limit >= 0) then {_end = _end min _limit};
if (_wp > _end) exitWith {
    if ((_u get "mode") != "ACT") then {[_unit, _u] call FUNC(stand)};
    "DONE"
};

private _now = CBA_missionTime;
if (_now < (_u getOrDefault ["pauseUntil", 0])) exitWith {"WAIT"};

(_path select _wp) params ["_tp", "_type", "_extra", "", "", ["_how", 0], ["_arrive", 15], ["_parkour", false]];
_u set ["parkour", _parkour];
private _recordTrail = "trail" in _holder;

// Climb, drop, vault, ladder, jump
if (_type in EDGES_ACT) exitWith {
    private _starting = (_u getOrDefault ["act", []]) isEqualTo [];
    // One man on a ladder (or a narrow jump) at a time; the rest wait their turn.
    if (_starting && {_type in [EDGE_LADDER, EDGE_JUMP]}) then {
        private _key = [_type, _extra param [0, objNull], _extra param [1, 0], _tp];
        if (_type == EDGE_JUMP) then {_key = [_type, round (_tp select 0), round (_tp select 1)]};
        private _who = GVAR(busyLinks) getOrDefault [_key, objNull];
        if (!isNull _who && {_who != _unit} && {alive _who} && {!isNil {_who getVariable QGVAR(state)}}
            && {(((_who getVariable QGVAR(state)) getOrDefault ["act", []]) isNotEqualTo [])}) exitWith {_starting = false};
        GVAR(busyLinks) set [_key, _unit];
        _u set ["busyKey", _key];
    };
    if (!_starting && {(_u getOrDefault ["act", []]) isEqualTo []}) exitWith {[_unit, _u] call FUNC(stand); "WAIT"};
    if (_recordTrail && {_starting}) then {
        (_holder get "trail") pushBack [getPosASL _unit, EDGE_WALK, [], -1, -1];
    };
    if ([_unit, _u, _tp, _type, _extra] call FUNC(act)) then {
        GVAR(busyLinks) deleteAt (_u getOrDefault ["busyKey", []]);
        _u deleteAt "busyKey";
        _holder set ["wp", _wp + 1];
        _u set ["prep", false];
        if (_recordTrail) then {(_holder get "trail") pushBack [_tp, _type, _extra, -1, -1]};
    };
    "MOVING"
};

// Door: stop, open it, look through, then go.
if (_type == EDGE_DOOR && {!(_u getOrDefault ["prep", false])}) exitWith {
    _u set ["prep", true];
    _extra params [["_bld", objNull], ["_n", 0]];
    if ([_bld, _n] call FUNC(openDoor)) then {
        [_unit, _u] call FUNC(stand);
        _unit doWatch (ASLToAGL (_tp vectorAdd [0, 0, 1.5]));
        // Sliding doors take a moment; with enemies about he takes longer, looking in first.
        private _doorAlert = _unit getVariable [QGVAR(crouch), false];
        private _wait = [GVAR(pieTime) max 1.2, (GVAR(pieTime) max 1.2) + 1] select _doorAlert;
        _u set ["pauseUntil", _now + _wait];
        // With enemies about: lean into the doorway to slice the room (toward the way the
        // route goes on the other side).
        // (Not when he throws a grenade in first.)
        private _threw = [_unit, _u, _tp] call FUNC(throwGrenade);
        if (_doorAlert && {!_threw}) then {
            private _after = (_path select ((_wp + 1) min (count _path - 1))) select 0;
            private _me0 = getPosASL _unit;
            private _signed = ((((_me0 getDir _after) - (_me0 getDir _tp)) + 540) % 360) - 180;
            private _side = [[-1, 1] select (_signed > 0), selectRandom [-1, 1]] select (abs _signed < 5);
            [_unit, _u, false, [_side, _wait, _tp vectorAdd [0, 0, 1.5]]] call FUNC(peekTick);
        };
        "WAIT"
    } else {
        "BLOCKED"
    };
};

// Watch corners: the gun points at the next opening or corner he can't see around yet
// (the first route point well off his line, or a door), not just ahead, and he slows to a
// walk in the last few metres before a sharp corner (slicing the pie).
private _me = getPosASL _unit;
private _alert = _unit getVariable [QGVAR(crouch), false];
if (_now >= (_u getOrDefault ["nextWatch", 0]) && {isNull (_u getOrDefault ["target", objNull])}) then {
    _u set ["nextWatch", _now + 0.5];
    private _dir = _me getDir _tp;
    private _look = [];
    for "_j" from (_wp + 1) to ((_wp + 6) min (count _path - 1)) do {
        (_path select _j) params ["_p", "_t"];
        if ((_p distance _me) > 18) exitWith {};
        private _off = abs ((((_me getDir _p) - _dir) + 540) % 360 - 180);
        if (_t == EDGE_DOOR || {_off > 30}) exitWith {_look = _p};
    };
    if (_look isEqualTo []) then {
        private _ahead = _me vectorAdd [10 * sin _dir, 10 * cos _dir, 0];
        _look = [_tp, _ahead] select ((_tp distance2D _me) < 4);
    };
    _u set ["watchPt", _look];
    _unit doWatch (ASLToAGL (_look vectorAdd [0, 0, 1.4]));
};
if (_alert && {_pace == "RUN"} && {_wp < count _path - 1} && {(_tp distance2D _me) < 3.5}) then {
    private _next = (_path select (_wp + 1)) select 0;
    private _prevP = if (_wp > 0) then {(_path select (_wp - 1)) select 0} else {_me};
    if (abs (((((_tp getDir _next) - (_prevP getDir _tp)) + 540) % 360) - 180) > 50) then {_pace = "WALK"};
};

private _res = [_unit, _u, _tp, _pace, _dt, _how, _arrive] call FUNC(moveToward);
if (_res == 2) exitWith {"STUCK"};

if (_res == 1) then {
    _holder set ["wp", _wp + 1];
    _u set ["prep", false];
    // Sharp corner ahead: stop and check around it before going on.
    if (GVAR(pieTime) > 0 && {_wp < _end}) then {
        private _next = (_path select (_wp + 1)) select 0;
        private _prevP = if (_wp > 0) then {(_path select (_wp - 1)) select 0} else {_tp};
        if (_prevP distance2D _tp > 0.5 && {_tp distance2D _next > 1.5}) then {
            private _signed = ((((_tp getDir _next) - (_prevP getDir _tp)) + 540) % 360) - 180;
            if (abs _signed > 50) then {
                [_unit, _u] call FUNC(stand);
                _unit doWatch (ASLToAGL (_next vectorAdd [0, 0, 1.5]));
                // With enemies about: lean out around the corner (the way he turns) and
                // aim down the new way a little longer before going on.
                private _wait = [GVAR(pieTime), (GVAR(pieTime) max 1.2) + 0.8] select _alert;
                _u set ["pauseUntil", _now + _wait];
                if (_alert) then {[_unit, _u, false, [[-1, 1] select (_signed > 0), _wait, _next vectorAdd [0, 0, 1.5]]] call FUNC(peekTick)};
            };
        };
    };
};
"MOVING"
