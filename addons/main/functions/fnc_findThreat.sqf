#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The enemy the unit's own AI is fighting, if it has a line of sight to him. Spotting is
 * the game's (or LAMBS'): darkness, distance, camouflage and reaction time all count, and
 * nothing is spotted that the unit's own AI hasn't spotted.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * Enemy, or objNull <OBJECT>
 */
params ["_unit"];

private _t = getAttackTarget _unit;
if (isNull _t) then {_t = assignedTarget _unit};
if (isNull _t || {!alive _t} || {(side group _unit getFriend side group _t) >= 0.6}) exitWith {objNull};
if ((_unit knowsAbout _t) < 1.5) exitWith {objNull};
if (([_unit, "VIEW", _t] checkVisibility [eyePos _unit, aimPos _t]) < 0.25) exitWith {objNull};
_t
