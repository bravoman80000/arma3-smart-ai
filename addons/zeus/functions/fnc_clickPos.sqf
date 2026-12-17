#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Where Zeus actually clicked: the surface under the cursor at the last right-click
 * (or left-click for modules), falling back to the position Zeus gave.
 *
 * Arguments:
 * 0: Position Zeus gave <ARRAY>
 * 1: Button: 1 right (context menu), 0 left (module placement) <NUMBER> (default: 1)
 *
 * Return Value:
 * Position ASL <ARRAY>
 */
params ["_position", ["_button", 1]];

GVAR(clicks) params ["_left", "_right"];
private _click = [_right, _left] select (_button == 0);
_click params [["_pos", []], ["_time", -1e9]];
if (_pos isNotEqualTo [] && {diag_tickTime - _time < 120}) exitWith {_pos};
_position
