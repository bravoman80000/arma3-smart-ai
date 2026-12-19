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

// Grav lift: walk onto its pad, then wait while the lift carries him to its exit.
if (_type == EDGE_LIFT) exitWith {
    _extra params [["_exit", _tp], ["_radius", 1.5]];
    private _me = getPosASL _unit;
    if ((_me distance _exit) < 3) exitWith {
        _u deleteAt "liftT";
        _holder set ["wp", _wp + 1];
        _u set ["prep", false];
        if (_recordTrail) then {(_holder get "trail") pushBack [_exit, EDGE_WALK, [], -1, -1]};
        "MOVING"
    };
    private _t0 = _u getOrDefault ["liftT", -1];
    private _onPad = (_me distance2D _tp) < ((_radius * 0.7) max 0.6) && {abs ((_me select 2) - (_tp select 2)) < 2};
    if (_onPad && {_t0 < 0}) then {
        _t0 = _now;
        _u set ["liftT", _now];
        [_unit, _u] call FUNC(stand);
        if (_recordTrail) then {(_holder get "trail") pushBack [_tp, EDGE_LIFT, _extra, -1, -1]};
    };
    // On the pad or being carried: wait for the lift (a lift that never takes him: stuck).
    if (_t0 >= 0) exitWith {
        if (_now - _t0 > 20) exitWith {_u deleteAt "liftT"; "STUCK"};
        "WAIT"
    };
    if (([_unit, _u, _tp, _pace, _dt, 2, 0.5] call FUNC(moveToward)) == 2) exitWith {"STUCK"};
    "MOVING"
};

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
        _u set ["pauseUntil", _now + (GVAR(pieTime) max 1.2)]; // sliding doors take a moment
        "WAIT"
    } else {
        "BLOCKED"
    };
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
            private _turn = abs (((((_tp getDir _next) - (_prevP getDir _tp)) + 540) % 360) - 180);
            if (_turn > 50) then {
                [_unit, _u] call FUNC(stand);
                _unit doWatch (ASLToAGL (_next vectorAdd [0, 0, 1.5]));
                _u set ["pauseUntil", _now + GVAR(pieTime)];
            };
        };
    };
};
"MOVING"
