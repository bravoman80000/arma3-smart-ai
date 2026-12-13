#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Ticks off every spot of a clear order the unit can see from where he stands.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Group state <HASHMAP>
 * 2: Most sight lines to test <NUMBER>
 */
params ["_unit", "_state", "_maxRays"];

private _pending = _state get "pending";
if (count _pending == 0) exitWith {};
private _area = GVAR(areas) getOrDefault [_state getOrDefault ["clearArea", -1], createHashMap];
if (count _area == 0) exitWith {_state set ["pending", createHashMap]};

private _pos = _area get "pos";
private _eye = eyePos _unit;
private _feet = getPosASL _unit;
private _keys = keys _pending;
private _count = count _keys;
private _start = (_state getOrDefault ["seenOff", 0]) % _count;
private _rays = 0;
private _done = [];
private _k = 0;
while {_k < _count && {_rays < _maxRays}} do {
    private _node = _keys select ((_start + _k) % _count);
    private _p = _pos select _node;
    private _d = _p distance _feet;
    if (_d < 2) then {
        _done pushBack _node;
    } else {
        // Only spots on the unit's own level count as seen; other floors get visited.
        if (_d < 16 && {abs ((_p select 2) - (_feet select 2)) < 2.5}) then {
            _rays = _rays + 1;
            if (([_eye, _p vectorAdd [0, 0, 1]] call FUNC(rayHits)) isEqualTo []) then {_done pushBack _node};
        };
    };
    _k = _k + 1;
};
_state set ["seenOff", _start + _k];
{_pending deleteAt _x} forEach _done;
