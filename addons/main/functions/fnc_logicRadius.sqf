#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The radius a Walk Network logic bakes, from its area circle in the editor (drag its
 * edge like a trigger's), capped at 150 m. Older logics kept their radius in a
 * TrueNavMesh attribute, read when the logic has no area set.
 *
 * Arguments:
 * 0: Walk Network logic (editor entity) <OBJECT>
 *
 * Return Value:
 * Radius (m) <NUMBER>
 */
params ["_logic"];

private _size = (_logic get3DENAttribute "size3") param [0, []];
private _r = if (_size isEqualType [] && {count _size >= 2}) then {(_size select 0) max (_size select 1)} else {0};
if (_r <= 0) then {_r = (_logic get3DENAttribute QGVAR(radius)) param [0, 30]};
if !(_r isEqualType 0) then {_r = 30};
_r max 5 min 150
