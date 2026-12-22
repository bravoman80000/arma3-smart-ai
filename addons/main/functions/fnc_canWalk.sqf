#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Can a man walk straight from one floor spot to another? Room for all of him on the way
 * (knees, chest and head, see fits), and floor all the way with no step too high and no hole.
 *
 * Arguments:
 * 0: From ASL (on the floor) <ARRAY>
 * 1: To ASL (on the floor) <ARRAY>
 * 2: Check him at more heights (walk network scans, see fits) <BOOL> (default: false)
 *
 * Return Value:
 * Clear <BOOL>
 */
params ["_a", "_b", ["_fine", false]];

private _len = _a distance2D _b;
if (_len < 0.05) exitWith {abs ((_b select 2) - (_a select 2)) < GVAR(maxStep)};
if (([_a, _b, true, false, _fine] call FUNC(fits)) isNotEqualTo []) exitWith {false};

// Floor all along: sample about every 0.7 m.
private _steps = ceil (_len / 0.7);
// Up to a step, or a slope as steep as a ramp's crest (a real step blocks the knee rays).
private _rise = GVAR(maxStep) max ((_len / _steps) * 1.25);
private _z = _a select 2;
private _ok = true;
for "_k" from 1 to _steps do {
    if (_ok) then {
        private _p = _a vectorAdd ((_b vectorDiff _a) vectorMultiply (_k / _steps));
        private _h = [[_p select 0, _p select 1, _z + 0.7], [_p select 0, _p select 1, _z - 0.9], 3] call FUNC(rayHits);
        if (_h isEqualTo []) then {
            _ok = false;
        } else {
            private _hz = ((_h select 0) select 0) select 2;
            if (abs (_hz - _z) > _rise) then {_ok = false} else {_z = _hz};
        };
    };
};
_ok && {abs ((_b select 2) - _z) < _rise + 0.1}
