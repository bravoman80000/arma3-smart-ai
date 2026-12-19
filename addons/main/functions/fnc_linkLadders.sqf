#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Adds ladder links to a finished walk network: the spot at the foot of each ladder is
 * linked to the spot at its top. Also links ladders whose ends fall in two different
 * baked networks once they're joined, and ladders placed after the network was made
 * (run again when a network is loaded, joined or scanned). Ladder links aren't baked:
 * they're found again from the ladders themselves.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 *
 * Return Value:
 * Ladder links added <NUMBER>
 */
params ["_area"];

if !(_area getOrDefault ["ready", false]) exitWith {0};
private _cells = _area get "cells";
private _edges = _area get "edges";
private _added = 0;

// Nearest floor (and its spot) to a point, inside a band of heights.
private _fnc_floor = {
    params ["_p", "_zMin", "_zMax", "_highest"];
    private _best = [];
    private _score = 1e9;
    for "_dx" from -2 to 2 do {
        for "_dy" from -2 to 2 do {
            {
                private _q = _x select [0, 3];
                private _h = _q distance2D _p;
                private _z = _q select 2;
                if (_h <= 1.8 && {_z >= _zMin} && {_z <= _zMax}) then {
                    private _s = if (_highest) then {_h - _z * 3} else {_h + abs (_z - (_p select 2))};
                    if (_s < _score) then {_score = _s; _best = _x};
                };
            } forEach (_cells getOrDefault [[floor (_p select 0) + _dx, floor (_p select 1) + _dy], []]);
        };
    };
    _best
};

private _seen = createHashMap;
{
    _x params ["_c", "_r"];
    {
        _x params ["_obj", "_idx", "_bottom", "_top"];
        if ([_obj, _idx] in _seen) then {continue};
        _seen set [[_obj, _idx], true];
        private _lo = [_bottom, (_bottom select 2) - 1, (_bottom select 2) + 1, false] call _fnc_floor;
        if (_lo isEqualTo []) then {continue};
        private _hi = [_top, ((_lo select 2) + 1.5) max ((_top select 2) - 3), (_top select 2) + 0.8, true] call _fnc_floor;
        if (_hi isEqualTo []) then {continue};
        private _a = _lo select 3;
        private _b = _hi select 3;
        if (_a == _b) then {continue};
        private _pa = _lo select [0, 3];
        private _pb = _hi select [0, 3];
        if ((_edges select _a) findIf {(_x select 2) == EDGE_LADDER && {(_x select 0) == _b}} != -1) then {continue};
        private _cost = (((_area get "pos") select _a) distance _pa) + (_pa distance _pb) + 6 + (_pb distance ((_area get "pos") select _b));
        (_edges select _a) pushBack [_b, _cost, EDGE_LADDER, [_obj, _idx], [_pa, _pb]];
        (_edges select _b) pushBack [_a, _cost, EDGE_LADDER, [_obj, _idx], [_pb, _pa]];
        _added = _added + 1;
    } forEach ([_c, _r] call FUNC(findLadders));
} forEach (_area getOrDefault ["parts", [[_area get "center", _area get "radius"]]]);
if (_added > 0) then {diag_log format ["[TrueNavMesh] Network %1: %2 ladder link(s)", _area get "id", _added]};
// Walk Links placed in Eden are applied at the same moments.
[_area] call FUNC(manualLinks);
_added
