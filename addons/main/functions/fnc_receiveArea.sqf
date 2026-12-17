#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A headless client receives a walk network from the server (see sendToHC).
 *
 * Arguments: the data sendToHC sends
 */
params ["_id", "_center", "_radius", "_parts", "_baked", "_pos", "_edges", "_keys", "_values", "_info", "_spacing"];

private _area = createHashMapFromArray [
    ["id", _id],
    ["center", _center],
    ["radius", _radius],
    ["spacing", _spacing],
    ["ready", true],
    ["eden", false],
    ["baked", _baked],
    ["pos", _pos],
    ["edges", _edges],
    ["cells", _keys createHashMapFromArray _values],
    ["info", _info],
    ["blocked", createHashMap],
    ["dead", createHashMap]
];
if (_parts isNotEqualTo []) then {_area set ["parts", _parts]};
GVAR(areas) set [_id, _area];
diag_log format ["[TrueNavMesh] Headless client: walk network %1 received, %2 spots", _id, count _pos];
