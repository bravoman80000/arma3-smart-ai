#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Defensive spots near the leader facing a threat: each one watches down the way the
 * threat would come (a long clear view toward it) from beside a wall or corner (some
 * cover on the side), not out in the middle and not closer to the threat than needed.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Leader <OBJECT>
 * 2: How many <NUMBER>
 * 3: Threat position ASL <ARRAY>
 *
 * Return Value:
 * Positions ASL <ARRAY>
 */
params ["_area", "_leader", "_count", "_threat"];

if (count _area == 0 || {_count < 1}) exitWith {[]};
private _cells = _area get "cells";
private _here = getPosASL _leader;
private _fx = floor (_here select 0);
private _fy = floor (_here select 1);
private _tDist = _here distance2D _threat;

private _cands = [];
for "_dx" from -12 to 12 step 2 do {
    for "_dy" from -12 to 12 step 2 do {
        {
            private _p = [_x select 0, _x select 1, _x select 2];
            if ((_p distance2D _here) <= 12 && {abs ((_p select 2) - (_here select 2)) < 1.5}
                && {(_p distance2D _threat) > _tDist - 4}) then {_cands pushBack _p};
        } forEach (_cells getOrDefault [[_fx + _dx, _fy + _dy], []]);
    };
};
if (count _cands > 50) then {_cands = (_cands call BIS_fnc_arrayShuffle) select [0, 50]};

private _scored = _cands apply {
    private _p = _x;
    private _eye = _p vectorAdd [0, 0, 1.2];
    private _dir = _p getDir _threat;
    // How far he can see toward the threat (and slightly to each side of it)
    private _view = 0;
    {
        private _d = _dir + _x;
        private _end = _eye vectorAdd [30 * sin _d, 30 * cos _d, 0];
        private _h = [_eye, _end, 1] call FUNC(rayHits);
        _view = _view + ([30, ((_h select 0) select 0) distance _eye] select (_h isNotEqualTo []));
    } forEach [-15, 0, 15];
    // Cover on a side (a wall or corner to lean on)
    private _cover = 0;
    {
        private _d = _dir + _x;
        if (([_eye, _eye vectorAdd [1.3 * sin _d, 1.3 * cos _d, 0], 1] call FUNC(rayHits)) isNotEqualTo []) then {_cover = _cover + 1};
    } forEach [-90, 90, -45, 45];
    // Out in the open all round is bad
    [(_view min 60) / 3 + 6 * (_cover min 2) - 0.3 * (_p distance2D _here), _p]
};
_scored sort false;

private _chosen = [];
{
    _x params ["", "_p"];
    if (count _chosen < _count && {_chosen findIf {(_x distance2D _p) < 2} == -1}) then {_chosen pushBack _p};
} forEach _scored;
_chosen
