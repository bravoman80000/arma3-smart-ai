#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Forgets the scanned walk networks covering a spot, so the next plan there scans
 * afresh (things were built, moved or blown up). Server only.
 *
 * Arguments:
 * 0: Position ASL <ARRAY>
 * 1: Forget baked networks too <BOOL> (default: false)
 *
 * Return Value:
 * How many were forgotten <NUMBER>
 */
params ["_posASL", ["_baked", false]];

private _ids = [];
{
    if ((_baked || {!(_y getOrDefault ["baked", false])}) && {_posASL distance2D (_y get "center") <= (_y get "radius")}) then {_ids pushBack _x};
} forEach GVAR(areas);
{
    GVAR(areas) deleteAt _x;
    [QGVAR(netForget), [_x]] call CBA_fnc_globalEvent;
} forEach _ids;
count _ids
