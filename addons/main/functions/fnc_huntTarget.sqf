#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Nearest enemy a hunting group goes after.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Leader <OBJECT>
 * 2: Knows where every enemy is (a Zeus order) <BOOL> (default: false)
 *
 * Return Value:
 * Target, or objNull <OBJECT>
 */
params ["_group", "_leader", ["_omni", false]];

private _side = side _group;
private _best = objNull;
private _bestD = GVAR(huntRange);
{
    private _d = _leader distance _x;
    if (_d < _bestD && {alive _x} && {!captive _x} && {(_side getFriend side group _x) < 0.6}
        && {_omni || {GVAR(huntKnows)} || {(_leader knowsAbout _x) > 1}}) then {
        _best = _x;
        _bestD = _d;
    };
} forEach (allUnits select {!(_x isKindOf "VirtualMan_F")});
_best
