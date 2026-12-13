#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Nearest enemy a hunting group goes after.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Leader <OBJECT>
 *
 * Return Value:
 * Target, or objNull <OBJECT>
 */
params ["_group", "_leader"];

private _side = side _group;
private _best = objNull;
private _bestD = GVAR(huntRange);
{
    private _d = _leader distance _x;
    if (_d < _bestD && {alive _x} && {!captive _x} && {(_side getFriend side group _x) < 0.6}
        && {GVAR(huntKnows) || {(_leader knowsAbout _x) > 1.4}}) then {
        _best = _x;
        _bestD = _d;
    };
} forEach allUnits;
_best
