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

// Never into a friendly grenade that hasn't gone off yet.
if (GVAR(liveNades) isNotEqualTo [] && {(_u getOrDefault ["act", []]) isEqualTo []} && {[_unit, _tp] call FUNC(nadeAhead)}) exitWith {
    [_unit, _u] call FUNC(stand);
    "WAIT"
};

// Grav lift: walk onto its pad, then wait while the lift carries him to its exit.
if (_type == EDGE_LIFT) exitWith {
    _extra params [["_exit", _tp], ["_radius", 1.5]];
    private _me = getPosASL _unit;
    if ((_me distance _exit) < 3) exitWith {
        _u deleteAt "liftT";
        _u set ["safePos", []]; // (the fall check starts afresh up here)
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
        // Sliding doors take a moment; with enemies about he takes longer, looking in first.
        private _doorAlert = _unit getVariable [QGVAR(crouch), false];
        private _wait = [GVAR(pieTime) max 1.2, (GVAR(pieTime) max 1.2) + 1] select _doorAlert;
        _u set ["pauseUntil", _now + _wait];
        // With enemies about: lean into the doorway to slice the room (toward the way the
        // route goes on the other side).
        // (Not when he throws a grenade in first: that's once the door has opened. Men stacked
        // up do that together, see entryTick.)
        private _meD = getPosASL _unit;
        private _mid = (_meD vectorAdd _tp) vectorMultiply 0.5;
        _mid set [2, _tp select 2];
        private _threw = !("entry" in (group _unit getVariable [QGVAR(state), createHashMap])) && {[_unit, _u, _mid, _meD getDir _tp, true] call FUNC(throwGrenade)};
        if (_threw) then {
            [{
                params ["_unit", "_u"];
                if (alive _unit && {local _unit} && {!isNil {_unit getVariable QGVAR(state)}} && {CBA_missionTime < (_u getOrDefault ["pauseUntil", 0])}) then {_this call FUNC(throwGrenade)};
            }, [_unit, _u, _mid, _meD getDir _tp], 1] call CBA_fnc_waitAndExecute;
        };
        if (GVAR(peeks) && {_doorAlert} && {!_threw}) then {
            _u set ["pauseUntil", _now + _wait + 0.8];
            // The room's near corners, a bit past the door: the side the route goes first.
            private _me0 = getPosASL _unit;
            private _dir = _me0 getDir _tp;
            private _after = (_path select ((_wp + 1) min (count _path - 1))) select 0;
            private _s = [-1, 1] select ((((((_me0 getDir _after) - _dir) + 540) % 360) - 180) > 0);
            private _in = _tp vectorAdd [2.5 * sin _dir, 2.5 * cos _dir, 1.4];
            private _across = [cos _dir, -sin _dir, 0];
            private _looks = [_in vectorAdd (_across vectorMultiply (2.5 * _s)), _in vectorAdd (_across vectorMultiply (-2.5 * _s))];
            // (Once the door is open: while it's shut there's nothing to see past it.)
            [{
                params ["_unit", "_u", "_looks", "_secs"];
                if (alive _unit && {local _unit} && {!isNil {_unit getVariable QGVAR(state)}} && {(_u getOrDefault ["mode", ""]) == "STAND"}
                    && {CBA_missionTime < (_u getOrDefault ["pauseUntil", 0])} && {isNull (_u getOrDefault ["target", objNull])}
                ) then {[_unit, _u, _looks, _secs] call FUNC(leanCorner)};
            }, [_unit, _u, _looks, _wait - 0.2], 0.9] call CBA_fnc_waitAndExecute;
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
if (_alert && {_wp < count _path - 1} && {(_tp distance2D _me) < 3.5}) then {
    private _next = (_path select (_wp + 1)) select 0;
    private _prevP = if (_wp > 0) then {(_path select (_wp - 1)) select 0} else {_me};
    if (abs (((((_tp getDir _next) - (_prevP getDir _tp)) + 540) % 360) - 180) > 50) then {
        _pace = "WALK";
        // Before he steps out: if the corner's edge hides the way he turns and leaning shows
        // it, lean out and look first (at most once per corner).
        if ((_u getOrDefault ["mode", ""]) == "MOVE" && {(_u getOrDefault ["leanAt", []]) isNotEqualTo _tp} && {_now >= (_u getOrDefault ["nextLean", 0])}) then {
            _u set ["nextLean", _now + 0.25];
            private _len = (_tp distance _next) max 0.1;
            private _look = (_tp vectorAdd ((_next vectorDiff _tp) vectorMultiply ((6 min _len) / _len))) vectorAdd [0, 0, 1.4];
            private _secs = (GVAR(pieTime) max 1.2) + 0.8;
            if ([_unit, _u, [_look], _secs] call FUNC(leanCorner)) then {
                _u set ["leanAt", _tp];
                _u set ["pauseUntil", _now + _secs];
            };
        };
    };
};
if (_now < (_u getOrDefault ["pauseUntil", 0])) exitWith {"WAIT"};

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
                // (With enemies about he leaned out before he got here, if there was an edge
                // to lean around: here he can see down the new way already.)
                _u set ["pauseUntil", _now + GVAR(pieTime)];
            };
        };
    };
};
"MOVING"
