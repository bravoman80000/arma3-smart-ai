#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Groups from a Zeus selection that have AI in them.
 *
 * Arguments:
 * 0: Selected objects <ARRAY>
 * 1: Selected groups <ARRAY>
 * 2: Only smart groups <BOOL> (default: false)
 *
 * Return Value:
 * Groups <ARRAY>
 */
params [["_objects", []], ["_groups", []], ["_smartOnly", false]];

private _all = +_groups;
{
    if (_x isKindOf "CAManBase") then {_all pushBack group _x};
} forEach _objects;
_all = _all arrayIntersect _all;

_all select {
    !isNull _x
    && {(units _x) findIf {alive _x && {!isPlayer _x}} != -1}
    && {!_smartOnly || {_x getVariable [QEGVAR(main,smart), false]}}
}
