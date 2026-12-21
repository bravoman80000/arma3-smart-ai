#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The walk-network spot a position stands on, from the 1 m floor index (no rays: cheap).
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Position ASL <ARRAY>
 *
 * Return Value:
 * Spot, -1 if none <NUMBER>
 */
params ["_area", "_p"];
private _cells = _area get "cells";
private _best = -1;
private _bd = 1e9;
for "_dx" from -1 to 1 do {
    for "_dy" from -1 to 1 do {
        {
            private _d = abs ((_x select 2) - (_p select 2)) * 2 + abs _dx + abs _dy;
            if (abs ((_x select 2) - (_p select 2)) < 1.6 && {_d < _bd}) then {_bd = _d; _best = _x select 3};
        } forEach (_cells getOrDefault [[floor (_p select 0) + _dx, floor (_p select 1) + _dy], []]);
    };
};
_best
