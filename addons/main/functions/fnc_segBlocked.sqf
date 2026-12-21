#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Does a straight walk between two floor points run into a vehicle or a prop placed
 * during the mission (see blockTick)? The walk network itself was built without them.
 *
 * Arguments:
 * 0: From ASL (floor) <ARRAY>
 * 1: To ASL (floor) <ARRAY>
 * 2: Blockers to test, as blockTick lists them <ARRAY> (default: GVAR(blockers))
 *
 * Return Value:
 * Blocked <BOOL>
 */
params ["_a", "_b", ["_list", GVAR(blockers)]];

if (_list isEqualTo []) exitWith {false};
private _mid = (_a vectorAdd _b) vectorMultiply 0.5;
private _half = (_a distance2D _b) / 2;
private _hit = false;
{
    _x params ["_obj", "_c", "_r", "_mins", "_maxs", ["_hollow", false]];
    if (!_hit && {!isNull _obj} && {(_c distance2D _mid) < (_r + _half)}) then {
        // In the object's own frame, at knee height.
        private _p = _obj worldToModel ASLToAGL (_a vectorAdd [0, 0, 0.7]);
        private _q = _obj worldToModel ASLToAGL (_b vectorAdd [0, 0, 0.7]);
        private _z = ((_p select 2) + (_q select 2)) / 2;
        if (_z < (_mins select 2) - 0.3 || {_z > (_maxs select 2)}) then {continue};
        // Segment against the footprint (widened by a man's half width): Liang-Barsky.
        private _t0 = 0;
        private _t1 = 1;
        private _d = _q vectorDiff _p;
        {
            _x params ["_i", "_lo", "_hi"];
            private _s = _p select _i;
            private _v = _d select _i;
            if (abs _v < 1e-6) then {
                if (_s < _lo || {_s > _hi}) then {_t0 = 2};
            } else {
                private _ta = (_lo - _s) / _v;
                private _tb = (_hi - _s) / _v;
                if (_ta > _tb) then {private _tt = _ta; _ta = _tb; _tb = _tt};
                _t0 = _t0 max _ta;
                _t1 = _t1 min _tb;
            };
        } forEach [[0, (_mins select 0) - 0.35, (_maxs select 0) + 0.35], [1, (_mins select 1) - 0.35, (_maxs select 1) + 0.35]];
        if (_t0 <= _t1) then {
            _hit = !_hollow || {
                [0.6, 1.2] findIf {
                    ([_a vectorAdd [0, 0, _x], _b vectorAdd [0, 0, _x], 6] call FUNC(rayHits)) findIf {(_x select 2) isEqualTo _obj || {(_x select 3) isEqualTo _obj}} != -1
                } != -1
            };
        };
    };
} forEach _list;
_hit
