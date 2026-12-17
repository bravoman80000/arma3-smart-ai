#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Solid surfaces (geometry LOD) along a line, ignoring men and vehicles so they
 * never end up baked into the walk network. Terrain hits have a null object.
 *
 * Arguments:
 * 0: From ASL <ARRAY>
 * 1: To ASL <ARRAY>
 * 2: Max results before filtering <NUMBER> (default: 4)
 * 3: Only one hit per object <BOOL> (default: true)
 *
 * Return Value:
 * lineIntersectsSurfaces results, nearest first <ARRAY>
 */
params ["_from", "_to", ["_max", 4], ["_unique", true]];

(lineIntersectsSurfaces [_from, _to, objNull, objNull, true, _max, "GEOM", "NONE", _unique]) select {
    private _obj = _x select 3;
    if (isNull _obj) then {_obj = _x select 2};
    isNull _obj || {!(_obj isKindOf "AllVehicles") && {!(_obj in GVAR(rayIgnore))} && {!((_x select 2) in GVAR(rayIgnore))}}
}
