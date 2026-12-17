#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Sends a whole walk network to a headless client, which replaces its copy. Server only.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Client owner id <NUMBER>
 */
params ["_area", "_owner"];

private _cells = _area get "cells";
private _data = [
    _area get "id", _area get "center", _area get "radius",
    _area getOrDefault ["parts", []], _area getOrDefault ["baked", false],
    _area get "pos", _area get "edges", keys _cells, values _cells, _area get "info", _area get "spacing"
];
[QGVAR(areaData), _data, _owner] call CBA_fnc_ownerEvent;
