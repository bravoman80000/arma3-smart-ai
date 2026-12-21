#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Where a unit's group last saw or heard an enemy: what the game's own AI knows, not where
 * he really is.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Enemy <OBJECT>
 *
 * Return Value:
 * Position ASL, [] if it has no idea <ARRAY>
 */
params ["_unit", "_enemy"];
private _pos = (_unit targetKnowledge _enemy) param [6, []];
if (count _pos < 3 || {(_pos distance [0, 0, 0]) < 1}) exitWith {[]};
// The height format isn't documented: take whichever reading matches his level.
private _realZ = (getPosASL _enemy) select 2;
private _asAGL = AGLToASL _pos;
[_pos, _asAGL] select (abs ((_asAGL select 2) - _realZ) < abs ((_pos select 2) - _realZ))
