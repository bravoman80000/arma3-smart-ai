#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Is a position on (or within a few metres of) a walk network's own floor? Being inside
 * the network's circle isn't enough: under a floating ship or beside a structure there's
 * nothing to walk on. No rays, cheap.
 *
 * Arguments:
 * 0: Position ASL <ARRAY>
 * 1: How far off it still counts (m) <NUMBER> (default: 3)
 *
 * Return Value:
 * On the network <BOOL>
 */
params ["_p", ["_dist", 3]];
private _area = [[_p]] call FUNC(findArea);
if (count _area == 0) exitWith {false};
// (Still being scanned: the circle is all there is to go by.)
if !(_area getOrDefault ["ready", true]) exitWith {true};
private _cells = _area get "cells";
private _fx = floor (_p select 0);
private _fy = floor (_p select 1);
private _z = _p select 2;
private _r = ceil _dist;
private _on = false;
for "_dx" from -_r to _r do {
    for "_dy" from -_r to _r do {
        if (!_on) then {
            _on = ((_cells getOrDefault [[_fx + _dx, _fy + _dy], []]) findIf {abs ((_x select 2) - _z) < 1.6}) != -1;
        };
    };
};
_on
