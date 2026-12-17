#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The room spot a position belongs to: the spot owning the floor right there, else the
 * nearest one around on the same level, preferring one in plain line of sight.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Position ASL <ARRAY>
 * 2: Search distance (m) <NUMBER> (default: 4)
 *
 * Return Value:
 * Spot index, -1 if none <NUMBER>
 */
params ["_area", "_posASL", ["_maxDist", 4]];

private _cells = _area get "cells";
_posASL params ["_px", "_py", "_pz"];
private _fx = floor _px;
private _fy = floor _py;
private _r = ceil _maxDist;

private _cands = [];
for "_dx" from -_r to _r do {
    for "_dy" from -_r to _r do {
        {
            _x params ["_x2", "_y2", "_z", "_c"];
            private _dz = _z - _pz;
            if (_dz > -2.5 && {_dz < 1.2}) then {
                // Strongly prefer his own level: someone on a box is on the box, not the floor below.
                private _d = ([_x2, _y2] distance2D _posASL) + abs _dz * 2 + ([0, 6] select (abs _dz > 0.7));
                if (_d <= _maxDist + 7) then {_cands pushBack [_d, _c, [_x2, _y2, _z]]};
            };
        } forEach (_cells getOrDefault [[_fx + _dx, _fy + _dy], []]);
    };
};
if (_cands isEqualTo []) exitWith {-1};
_cands sort true;

private _eye = _posASL vectorAdd [0, 0, 0.9];
private _found = -1;
private _tested = 0;
{
    if (_found < 0 && {_tested < 8}) then {
        _x params ["", "_c", "_p"];
        _tested = _tested + 1;
        if (([_eye, _p vectorAdd [0, 0, 0.9]] call FUNC(rayHits)) isEqualTo []) then {_found = _c};
    };
} forEach _cands;

[_found, (_cands select 0) select 1] select (_found < 0)
