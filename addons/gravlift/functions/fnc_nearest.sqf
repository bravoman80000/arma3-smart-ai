#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Server: the lift whose pad or exit is nearest a position.
 *
 * Arguments:
 * 0: Position ASL <ARRAY>
 * 1: Farthest (m) <NUMBER> (default: 15)
 *
 * Return Value:
 * Lift id, -1 if none <NUMBER>
 */
params ["_pos", ["_max", 15]];

private _best = -1;
private _bd = _max;
{
    private _d = ((_y get "pad") distance _pos) min ((_y get "exit") distance _pos);
    if (_d < _bd) then {_bd = _d; _best = _x};
} forEach GVAR(lifts);
_best
