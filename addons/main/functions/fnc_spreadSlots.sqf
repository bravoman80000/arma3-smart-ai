#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Spots for the followers to spread to while the leader is stopped: on his level,
 * in his sight, within a few metres, and as far apart as the room allows
 * (so men split to the corners instead of bunching up behind him).
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Leader <OBJECT>
 * 2: How many <NUMBER>
 *
 * Return Value:
 * Positions ASL <ARRAY>
 */
params ["_area", "_leader", "_count"];

if (count _area == 0 || {_count < 1}) exitWith {[]};
private _cells = _area get "cells";
private _here = getPosASL _leader;
private _eye = eyePos _leader;
private _fx = floor (_here select 0);
private _fy = floor (_here select 1);

// Candidates: floor on his level a few metres off, that he can see
private _cands = [];
for "_dx" from -5 to 5 do {
    for "_dy" from -5 to 5 do {
        {
            private _p = [_x select 0, _x select 1, _x select 2];
            private _d = _p distance2D _here;
            if (_d >= 1.5 && {_d <= 5} && {abs ((_p select 2) - (_here select 2)) < 1}) then {_cands pushBack _p};
        } forEach (_cells getOrDefault [[_fx + _dx, _fy + _dy], []]);
    };
};
if (count _cands > 60) then {_cands = (_cands call BIS_fnc_arrayShuffle) select [0, 60]};
_cands = _cands select {
    ([_eye, _x vectorAdd [0, 0, 1.2]] call FUNC(rayHits)) isEqualTo []
    // Not hugging a wall
    && {([_x vectorAdd [-0.4, 0, 1], _x vectorAdd [0.4, 0, 1]] call FUNC(rayHits)) isEqualTo []}
    && {([_x vectorAdd [0, -0.4, 1], _x vectorAdd [0, 0.4, 1]] call FUNC(rayHits)) isEqualTo []}
};

// Farthest-point picking: each spot as far as possible from the leader and the others
private _chosen = [];
private _taken = [_here];
for "_n" from 1 to _count do {
    private _best = [];
    private _bestScore = -1;
    {
        private _p = _x;
        private _score = 1e9;
        {_score = _score min (_p distance2D _x)} forEach _taken;
        if (_score > _bestScore) then {_best = _p; _bestScore = _score};
    } forEach _cands;
    if (_bestScore < 1.2) exitWith {};
    _chosen pushBack _best;
    _taken pushBack _best;
};
_chosen
