#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The volume a Walk Network logic bakes: its editor area, like a trigger's (drag its
 * edges and top, or set it under Transformation). Half width, half length, turn, shape,
 * and the height above and below the logic. Up to 150 m each way.
 *
 * Arguments:
 * 0: Walk Network logic (editor entity) <OBJECT>
 *
 * Return Value:
 * [half size x, half size y, direction, rectangle, height above, depth below] <ARRAY>
 */
params ["_logic"];

private _size = (_logic get3DENAttribute "size3") param [0, []];
if !(_size isEqualType [] && {count _size >= 2}) then {_size = [30, 30, 20]};
_size params [["_a", 30], ["_b", 30], ["_c", 20]];
if !(_a isEqualType 0) then {_a = 30};
if !(_b isEqualType 0) then {_b = 30};
if (!(_c isEqualType 0) || {_c <= 0}) then {_c = 20};
private _rect = (_logic get3DENAttribute "isRectangle") param [0, true];
if !(_rect isEqualType true) then {_rect = true};
[_a max 2 min 150, _b max 2 min 150, getDir _logic, _rect, _c max 2 min 150, _c max 2 min 150]
