#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Friendly men killed near a spot lately, and where the latest killer was.
 *
 * Arguments:
 * 0: Side <SIDE>
 * 1: Position ASL <ARRAY>
 *
 * Return Value:
 * [count, killer position ASL or []] <ARRAY>
 */
params ["_side", "_pos"];
private _now = CBA_missionTime;
GVAR(deaths) = GVAR(deaths) select {_now - (_x select 1) < 120};
private _n = 0;
private _killer = [];
{
    _x params ["_p", "_t", "_s", "_k"];
    if (_s == _side && {_now - _t < GVAR(defendMemory)} && {(_p distance _pos) < GVAR(defendRange)}) then {
        _n = _n + 1;
        if (_k isNotEqualTo []) then {_killer = _k};
    };
} forEach GVAR(deaths);
[_n, _killer]
