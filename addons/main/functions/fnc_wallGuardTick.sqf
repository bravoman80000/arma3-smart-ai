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
 * Moves that stay on his side of the walls are left alone, and a man who slides into a wall
 * at a flat angle keeps his move, on his side of it. Webknight units fighting with their
 * own AI, and anyone thrown, have to fit with their shoulders too.
 *
 * Arguments:
 * 0: PFH arguments <ARRAY>
 * 1: PFH handle <NUMBER>
 */
if (!GVAR(wallGuard) || {count GVAR(areas) == 0}) exitWith {};

// How long since the last look: more than a tenth of a second when the frame rate is low.
private _dt = ((CBA_missionTime - (missionNamespace getVariable [QGVAR(wallGuardLast), CBA_missionTime])) max 0.1) min 1;
GVAR(wallGuardLast) = CBA_missionTime;

// Who's inside a walk network (each man every half second, a fifth of them each time).
GVAR(guardSlice) = (GVAR(guardSlice) + 1) % 5;
if (GVAR(guardSlice) == 0) then {GVAR(wallGuardUnits) = GVAR(wallGuardUnits) select {alive _x}};
{
    if (_forEachIndex % 5 != GVAR(guardSlice)) then {continue};
    private _in = alive _x && {isNull objectParent _x} && {local _x || {isServer && {isPlayer _x}}} && {count ([_x] call FUNC(areaOf)) > 0};
    if (_in) then {
        GVAR(wallGuardUnits) pushBackUnique _x;
        _x setVariable [QGVAR(wallGuardAlways), !([_x] call FUNC(handsOff))];
    } else {
        // Men who left every walk network start afresh when they come back.
        private _i = GVAR(wallGuardUnits) find _x;
        if (_i != -1) then {
            GVAR(wallGuardUnits) deleteAt _i;
            _x setVariable [QGVAR(lastGood), nil];
        };
    };
} forEach allUnits;

{
    private _unit = _x;
    if (!alive _unit) then {continue};
    // In a vehicle, or carried or dragged: moved by something else.
    if (!isNull objectParent _unit || {!isNull attachedTo _unit}) then {_unit setVariable [QGVAR(lastGood), nil]; continue};
    if (_unit getVariable [QGVAR(acting), false]) then {_unit setVariable [QGVAR(lastGood), nil]; continue};
    // Carried by a grav lift (or another teleport): not a wall crossing.
    if ((_unit getVariable [QGVAR(teleportUntil), -1e9]) > CBA_missionTime) then {_unit setVariable [QGVAR(lastGood), nil]; continue};
    private _p = getPosASL _unit;
    private _last = _unit getVariable [QGVAR(lastGood), []];
    // Faster than any lunge or throw (35 m/s) is a teleport (a script): where he is now
    // counts. Zeus moving him and grav lifts always do.
    if (_last isEqualTo [] || {(_p distance _last) > (3 max (35 * _dt))} || {CBA_missionTime - (_unit getVariable [QGVAR(zeusMoved), -1e9]) < 2}) then {_unit setVariable [QGVAR(lastGood), _p]; continue};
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
    // Glancing hits (a strafe or dodge at a flat angle) count once he's really past the
    // surface: see below.
    private _dir = vectorNormalized (_p vectorDiff _last);
    private _glancing = []; // [normal, how far past the surface]
    private _fnc_enters = {
        params ["_a", "_b"];
        private _enters = false;
        {
            _x params ["_at", "_nrm"];
            private _dot = _nrm vectorDotProduct _dir;
            if (abs (_nrm select 2) < 0.5 && {_dot < -0.02}) then {
                if (_dot < -0.3) then {_enters = true} else {
                    _glancing pushBack [_nrm, (_at vectorDiff _b) vectorDotProduct _nrm];
                };
            };
        } forEach ([_a, _b, 3] call FUNC(rayHits));
        _enters
    };
    private _through = _guard && {
        [_last vectorAdd [0, 0, 0.6], _p vectorAdd [0, 0, 0.6]] call _fnc_enters
        || {[_last vectorAdd [0, 0, 0.9], _p vectorAdd [0, 0, 0.9]] call _fnc_enters}
        || {[_last vectorAdd [0, 0, 1.2], _p vectorAdd [0, 0, 1.2]] call _fnc_enters}
        || {(_p select 2) < (_last select 2) - 0.3 && {(([_last vectorAdd [0, 0, 0.2], _p vectorAdd [0, 0, 0.2], 3] call FUNC(rayHits)) findIf {((_x select 1) select 2) > 0.5}) != -1}}
    };
    // Not through a wall head-on, but maybe sliding into one: he keeps his move, on the right
    // side of the surface. Followed from a point in front of it, so going in a few
    // centimetres at a time adds up too.
    if (_guard && {!_through}) then {
        private _to = []; // where he should be
        private _shove = false; // move him there now
        if (_glancing isNotEqualTo []) then {
            _to = _p;
            {
                _x params ["_nrm", "_past"];
                private _flat = vectorNormalized [_nrm select 0, _nrm select 1, 0];
                _to = _to vectorAdd (_flat vectorMultiply ((_past max 0) + 0.03));
                if (_past > 0.08) then {_shove = true};
            } forEach (_glancing select [0, 1]);
        } else {
            // Webknight's own strafes, dodges and lunges, and anyone thrown: his shoulders have
            // to pass as well (Elites are wide). One shoulder caught, on a door frame say: a
            // small step to the other side instead.
            private _u = _unit getVariable [QGVAR(state), createHashMap];
            if ((_u getOrDefault ["mode", ""]) == "WBK" || {vectorMagnitude velocity _unit > 7}) then {
                private _move = [_dir select 0, _dir select 1, 0];
                if (vectorMagnitude _move < 0.3) exitWith {};
                private _side = (vectorNormalized [_dir select 1, -(_dir select 0), 0]) vectorMultiply 0.3;
                private _caught = [_side, _side vectorMultiply -1] select {
                    private _off = _x;
                    [0.6, 1.2] findIf {
                        private _o = _off vectorAdd [0, 0, _x];
                        // (Only if there's no wall between him and his shoulder to begin with.)
                        ([_last vectorAdd _o, _p vectorAdd _o, 3] call FUNC(rayHits)) findIf {
                            private _nrm = _x select 1;
                            abs (_nrm select 2) < 0.5 && {(_nrm vectorDotProduct _dir) < -0.3}
                        } != -1
                        && {([_last vectorAdd [0, 0, _x], _last vectorAdd _o, 1] call FUNC(rayHits)) isEqualTo []}
                    } != -1
                };
                if (_caught isNotEqualTo []) then {
                    _shove = true;
                    _to = if (count _caught == 1) then {_last vectorAdd ((_caught select 0) vectorMultiply -0.4)} else {_last};
                };
            };
        };
        if (_to isNotEqualTo []) then {
            // Never through something else.
            private _blocked = [0.6, 1.2] findIf {
                (([_last vectorAdd [0, 0, _x], _to vectorAdd [0, 0, _x], 3] call FUNC(rayHits)) findIf {abs ((_x select 1) select 2) < 0.5}) != -1
            } != -1;
            if (_blocked) then {_to = [_p, _last] select _shove};
            _unit setVariable [QGVAR(lastGood), _to];
            if (_shove) then {
                if (local _unit) then {_unit setPosASL _to} else {[_unit, _to] remoteExec ["setPosASL", _unit]};
                private _slides = (_unit getVariable [QGVAR(wallSlides), 0]) + 1;
                _unit setVariable [QGVAR(wallSlides), _slides];
                if (_slides <= 3 || {_slides % 20 == 0}) then {
                    ["wall", ["%1 (%2) slid into a wall at %3 (%4 times so far): kept on his side", _unit, typeOf _unit, _last apply {round _x}, _slides]] call FUNC(debugLog);
                };
            };
            continue;
        };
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
        if (count _hits >= 4 && {local _unit} && {!([_unit] call FUNC(handsOff))}) then {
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
                // On a cover move of the game's own: that's what walks him into it. No more of
                // those for half a minute.
                if (!isNil {_unit getVariable QGVAR(coverAnchor)}) then {
                    _unit disableAI "PATH";
                    doStop _unit;
                    _unit setVariable [QGVAR(coverAnchor), nil];
                    _unit setVariable [QGVAR(coverCool), CBA_missionTime + 30];
                };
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
            ["wall", ["%1 (%2) went into a wall at %3 (%4 times so far): %5", _unit, typeOf _unit, _last apply {round _x}, _total, ["put back", "kept at it, moved to the network's floor close by"] select _moved]] call FUNC(debugLog);
        };
    } else {
        _unit setVariable [QGVAR(lastGood), _p];
    };
} forEach GVAR(wallGuardUnits);
