#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Nearest network point to a position, preferring one in plain line of sight.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Position ASL <ARRAY>
 * 2: Search distance (m) <NUMBER> (default: 3)
 *
 * Return Value:
 * Node index, -1 if none <NUMBER>
 */
params ["_area", "_posASL", ["_maxDist", 3]];

private _s = _area get "spacing";
private _c = _area get "center";
private _pos = _area get "pos";
private _cells = _area get "cells";
private _dead = _area get "dead";
private _ix = round (((_posASL select 0) - (_c select 0)) / _s);
private _iy = round (((_posASL select 1) - (_c select 1)) / _s);
private _r = ceil (_maxDist / _s);

private _cands = [];
for "_dx" from -_r to _r do {
    for "_dy" from -_r to _r do {
        {
            private _p = _pos select _x;
            private _dz = (_p select 2) - (_posASL select 2);
            if (_dz > -2.5 && {_dz < 1.2} && {!(_x in _dead)}) then {
                private _d = (_p distance2D _posASL) + abs _dz * 2;
                if (_d <= _maxDist + 2) then {_cands pushBack [_d, _x]};
            };
        } forEach (_cells getOrDefault [[_ix + _dx, _iy + _dy], []]);
    };
};
if (_cands isEqualTo []) exitWith {-1};
_cands sort true;

private _eye = _posASL vectorAdd [0, 0, 0.9];
private _found = -1;
{
    if (_found < 0 && {_forEachIndex < 8}) then {
        _x params ["", "_idx"];
        private _p = (_pos select _idx) vectorAdd [0, 0, 0.9];
        if (([_eye, _p] call FUNC(rayHits)) isEqualTo []) then {_found = _idx};
    };
} forEach _cands;

[_found, (_cands select 0) select 1] select (_found < 0)
