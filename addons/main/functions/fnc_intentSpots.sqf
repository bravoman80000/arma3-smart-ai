#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Reach the fight: spots of a walk network to go to for an enemy. Spots that can see
 * where he is (a window, a ledge, a doorway), cheapest first: close to the group and on
 * its own level, so a window over a courtyard wins over walking down and around. If none
 * can see him, the spot closest to him.
 *
 * Line of sight from each spot is cached per network (structures don't move), keyed by
 * the spot and the enemy's position to 2 m.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Group position ASL <ARRAY>
 * 2: Enemy position ASL (as the group knows it) <ARRAY>
 * 3: Enemy <OBJECT>
 * 4: Most spots wanted <NUMBER>
 * 5: Only the closest spot to him (melee) <BOOL> (default: false)
 *
 * Return Value:
 * [[position ASL, can see him], ...] <ARRAY>
 */
params ["_area", "_from", "_P", "_en", "_n", ["_melee", false]];

private _pos = _area get "pos";
private _out = [];
if (!_melee) then {
    private _cache = _area getOrDefault ["losCache", createHashMap];
    if (count _cache > 20000) then {_cache = createHashMap};
    _area set ["losCache", _cache];
    private _key0 = _P apply {round (_x / 2)};
    private _cands = [];
    {
        private _d = _x distance _P;
        if (_d < 70 && {_d > 2.5}) then {
            _cands pushBack [(_x distance _from) + 3 * abs ((_x select 2) - (_from select 2)) + 0.3 * _d, _forEachIndex];
        };
    } forEach _pos;
    _cands sort true;
    private _tested = 0;
    {
        if (_tested >= 40 || {count _out >= _n}) exitWith {};
        private _i = _x select 1;
        private _p = _pos select _i;
        if (_out findIf {((_x select 0) distance _p) < 2} == -1) then {
            private _key = [_i, _key0];
            private _los = _cache get _key;
            if (isNil "_los") then {
                _tested = _tested + 1;
                _los = (lineIntersectsSurfaces [_p vectorAdd [0, 0, 1.5], _P vectorAdd [0, 0, 1.2], _en, objNull, true, 1, "FIRE", "GEOM"]) isEqualTo [];
                _cache set [_key, _los];
            };
            if (_los) then {_out pushBack [_p, true]};
        };
    } forEach _cands;
};
if (_out isEqualTo []) then {
    private _best = -1;
    private _bd = 1e9;
    {
        private _d = _x distance _P;
        if (_d < _bd) then {_bd = _d; _best = _forEachIndex};
    } forEach _pos;
    if (_best >= 0) then {_out pushBack [_pos select _best, false]};
};
_out
