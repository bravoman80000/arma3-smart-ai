#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Gets a walk network ready to be drawn: every line as drawLine3D takes it, sorted into
 * blocks of 8 m. Done once when the network arrives, so drawing it costs next to nothing.
 *
 * Arguments:
 * 0: Points ASL <ARRAY>
 * 1: Lines, flat [from, to, type, ...] <ARRAY>
 * 2: Colour of each type <ARRAY>
 *
 * Return Value:
 * Block [x, y, z] -> lines [from AGL, to AGL, colour] <HASHMAP>
 */
params ["_pos", "_lines", "_colors"];

private _buckets = createHashMap;
for "_k" from 0 to (count _lines - 1) step 3 do {
    private _a = _pos select (_lines select _k);
    private _b = _pos select (_lines select (_k + 1));
    private _key = _a apply {floor (_x / 8)};
    private _list = _buckets getOrDefault [_key, []];
    if (_list isEqualTo []) then {_buckets set [_key, _list]};
    _list pushBack [ASLToAGL (_a vectorAdd [0, 0, 0.08]), ASLToAGL (_b vectorAdd [0, 0, 0.08]), _colors select (_lines select (_k + 2))];
};
_buckets
