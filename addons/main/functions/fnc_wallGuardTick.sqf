#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Wall guard, ten times a second, for men inside a walk network:
 *  - Every AI man. The game's own pathfinding doesn't know the walls of compositions, so
 *    AI pushing into one can squeeze through it. Webknight units (Covenant...) and Brutes
 *    (Project Brute) also leap, dodge, strafe and get knocked back with scripted moves
 *    that can carry them through a thin wall, floor or ceiling.
 *  - Players only while thrown: moving faster than a sprint, or knocked out (a Brute's
 *    hammer or punch launches its target).
 * Climbs, vaults, drops and ladders TrueNavMesh does itself are left alone.
 * If such a move crossed a wall, floor or ceiling, the man is put back where he was.
 * Moves that stay on his side of the walls are left alone.
 *
 * Arguments:
 * 0: PFH arguments <ARRAY>
 * 1: PFH handle <NUMBER>
 */
if (!GVAR(wallGuard) || {count GVAR(areas) == 0}) exitWith {};

// Who's inside a walk network (every half second).
if (diag_tickTime > GVAR(wallGuardNext)) then {
    GVAR(wallGuardNext) = diag_tickTime + 0.5;
    private _was = GVAR(wallGuardUnits);
    GVAR(wallGuardUnits) = allUnits select {
        alive _x && {isNull objectParent _x} && {local _x || {isServer && {isPlayer _x}}}
        && {count ([[getPosASL _x]] call FUNC(findArea)) > 0}
    };
    // Men who left every walk network start afresh when they come back.
    {_x setVariable [QGVAR(lastGood), nil]} forEach (_was - GVAR(wallGuardUnits));
    {
        _x setVariable [QGVAR(wallGuardAlways), !isPlayer _x];
    } forEach GVAR(wallGuardUnits);
};

{
    private _unit = _x;
    if (!alive _unit || {!isNull objectParent _unit}) then {continue};
    if (_unit getVariable [QGVAR(acting), false]) then {_unit setVariable [QGVAR(lastGood), nil]; continue};
    // Carried by a grav lift (or another teleport): not a wall crossing.
    if ((_unit getVariable [QGVAR(teleportUntil), -1e9]) > CBA_missionTime) then {_unit setVariable [QGVAR(lastGood), nil]; continue};
    private _p = getPosASL _unit;
    private _last = _unit getVariable [QGVAR(lastGood), []];
    // A jump of metres in a tenth of a second is a teleport (Zeus moving him, a script):
    // where he is now counts.
    if (_last isEqualTo [] || {(_p distance _last) > 3} || {CBA_missionTime - (_unit getVariable [QGVAR(zeusMoved), -1e9]) < 2}) then {_unit setVariable [QGVAR(lastGood), _p]; continue};
    if ((_p distance _last) < 0.05) then {continue};
    private _guard = (_unit getVariable [QGVAR(wallGuardAlways), false])
        || {vectorMagnitude velocity _unit > 7}
        || {lifeState _unit == "INCAPACITATED"}
        || {"ragdoll" in toLowerANSI animationState _unit || {"unconscious" in toLowerANSI animationState _unit}};
    // Knee and chest height from where he was to where he is now (a drop through a floor
    // also crosses it low down).
    // Only a wall he walked INTO counts: a surface facing him as he moved, steep enough to be
    // a wall (not a step, ramp or threshold). Leaving a surface, or rubbing along a wall his
    // position is already touching, isn't going through it. (Counting those put men back
    // over and over, many times a second: they walked a step, were put back, stopped...)
    private _dir = vectorNormalized (_p vectorDiff _last);
    private _fnc_enters = {
        params ["_a", "_b"];
        (([_a, _b, 3] call FUNC(rayHits)) findIf {
            private _nrm = _x select 1;
            abs (_nrm select 2) < 0.5 && {(_nrm vectorDotProduct _dir) < -0.3}
        }) != -1
    };
    private _through = _guard && {
        [_last vectorAdd [0, 0, 0.6], _p vectorAdd [0, 0, 0.6]] call _fnc_enters
        || {[_last vectorAdd [0, 0, 1.2], _p vectorAdd [0, 0, 1.2]] call _fnc_enters}
        || {(_p select 2) < (_last select 2) - 0.3 && {(([_last vectorAdd [0, 0, 0.2], _p vectorAdd [0, 0, 0.2], 3] call FUNC(rayHits)) findIf {((_x select 1) select 2) > 0.5}) != -1}}
    };
    if (_through) then {
        // Pushing into the same wall again and again: put him back a little further off it,
        // so he isn't left stuck against it. Still at it: onto the walk network's floor close
        // by, and he finds his way again from there.
        private _back = _last;
        private _hits = (_unit getVariable [QGVAR(wallHits), []]) select {_x > CBA_missionTime - 5};
        _hits pushBack CBA_missionTime;
        _unit setVariable [QGVAR(wallHits), _hits];
        private _total = (_unit getVariable [QGVAR(wallTotal), 0]) + 1;
        _unit setVariable [QGVAR(wallTotal), _total];
        private _moved = false;
        if (count _hits >= 4 && {local _unit} && {!isPlayer _unit}) then {
            private _area = [[_last]] call FUNC(findArea);
            private _cells = _area getOrDefault ["cells", createHashMap];
            private _cands = [];
            for "_dx" from -3 to 3 do {
                for "_dy" from -3 to 3 do {
                    {
                        private _q = _x select [0, 3];
                        private _d = _q distance2D _last;
                        if (abs ((_q select 2) - (_last select 2)) < 1 && {_d > 0.8} && {_d < 3.5}) then {_cands pushBack [_d, _q]};
                    } forEach (_cells getOrDefault [[floor (_last select 0) + _dx, floor (_last select 1) + _dy], []]);
                };
            };
            _cands sort true;
            {
                private _q = _x select 1;
                if (_forEachIndex < 12 && {[_last, _q] call FUNC(canWalk)}) exitWith {_back = _q; _moved = true};
            } forEach _cands;
            if (_moved) then {
                _unit setVariable [QGVAR(wallHits), []];
                private _u = _unit getVariable QGVAR(state);
                private _st = (group _unit) getVariable QGVAR(state);
                if (!isNil "_u" && {!isNil "_st"} && {!("entry" in _st)}) then {
                    if (_unit == leader group _unit) then {
                        if ((_st get "task") in ["MOVE", "DEFEND"]) then {_st set ["path", []]; _st set ["needPlan", true]};
                    } else {
                        // (As after standing spread out: he finds his way back to the group.)
                        _u set ["path", []];
                        _u set ["fan", []];
                        _u set ["fmode", "SPREAD"];
                    };
                };
            };
        };
        if (!_moved && {count _hits >= 2}) then {
            private _dir = (_last vectorDiff _p) vectorMultiply [1, 1, 0];
            if ((vectorMagnitude _dir) > 0.01) then {
                private _c = _last vectorAdd ((vectorNormalized _dir) vectorMultiply 0.4);
                if (([_last vectorAdd [0, 0, 0.6], _c vectorAdd [0, 0, 0.6], 1] call FUNC(rayHits)) isEqualTo []) then {_back = _c};
            };
        };
        _unit setVariable [QGVAR(lastGood), _back];
        if (local _unit) then {
            _unit setVelocity [0, 0, 0];
            _unit setPosASL _back;
        } else {
            [_unit, [0, 0, 0]] remoteExec ["setVelocity", _unit];
            [_unit, _back] remoteExec ["setPosASL", _unit];
        };
        if (_moved || {_total <= 3} || {_total % 10 == 0}) then {
            ["wall", ["%1 went into a wall at %2 (%3 times so far): %4", _unit, _last apply {round _x}, _total, ["put back", "kept at it, moved to the network's floor close by"] select _moved]] call FUNC(debugLog);
        };
    } else {
        _unit setVariable [QGVAR(lastGood), _p];
    };
} forEach GVAR(wallGuardUnits);
