#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * An area covering both positions: an existing one, or a new scan.
 *
 * Arguments:
 * 0: From ASL <ARRAY>
 * 1: To ASL <ARRAY>
 *
 * Return Value:
 * Area (may still be scanning), or an empty hashmap if too far apart <HASHMAP>
 */
params ["_from", "_to"];

private _area = [[_from, _to]] call FUNC(findArea);
if (count _area > 0) exitWith {_area};

private _needed = (_from distance2D _to) / 2 + 12;
if (_needed > GVAR(maxRadius)) exitWith {createHashMap};

private _mid = (_from vectorAdd _to) vectorMultiply 0.5;
[_mid, _needed max GVAR(defaultRadius)] call FUNC(scanArea)
