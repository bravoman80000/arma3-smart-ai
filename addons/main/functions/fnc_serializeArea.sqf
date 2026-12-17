#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A finished area as text, relative to an origin and direction (a baked logic).
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Origin ASL <ARRAY>
 * 2: Direction <NUMBER>
 *
 * Return Value:
 * Text for parseSimpleArray <STRING>
 */
params ["_area", "_origin", "_dir"];

private _c = cos _dir;
private _s = sin _dir;
private _fnc_rel = {
    private _d = _this vectorDiff _origin;
    _d params ["_wx", "_wy", "_wz"];
    [
        round ((_wx * _c - _wy * _s) * 100) / 100,
        round ((_wx * _s + _wy * _c) * 100) / 100,
        round (_wz * 100) / 100
    ]
};

private _spots = (_area get "pos") apply {_x call _fnc_rel};
// Ladder links aren't saved: they're found again from the ladders at mission start.
private _edges = (_area get "edges") apply {
    (_x select {(_x select 2) != EDGE_LADDER}) apply {
        _x params ["_to", "_cost", "_type", "_extra", ["_via", []]];
        private _door = [];
        if (_type == EDGE_DOOR) then {
            _extra params [["_obj", objNull], ["_n", 1]];
            if (!isNull _obj) then {_door = [typeOf _obj, (getPosASL _obj) call _fnc_rel, _n]};
        };
        private _v = if (_via isEqualTo []) then {[]} else {[(_via select 0) call _fnc_rel, (_via select 1) call _fnc_rel]};
        [_to, round (_cost * 10) / 10, _type, _door, _v]
    }
};
private _cells = [];
{
    {
        _x params ["_x2", "_y2", "_z", "_spot"];
        _cells pushBack (([_x2, _y2, _z] call _fnc_rel) + [_spot]);
    } forEach _y;
} forEach (_area get "cells");
private _info = (_area get "info") apply {_x apply {[0, 1] select _x}};

// Also the origin's height above the terrain: at mission start a logic placed up in a
// structure may be put down on the ground, so its own height can't be trusted.
private _atl = (_origin select 2) - getTerrainHeightASL _origin;
str [2, _area get "radius", _spots, _edges, _cells, _info, round (_atl * 100) / 100]
