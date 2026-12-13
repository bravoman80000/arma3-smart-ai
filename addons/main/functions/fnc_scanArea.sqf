#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Starts scanning an area into a walk network. Server only. The network is pooled:
 * every smart group whose route lies inside the area uses the same one.
 * The scan runs a few milliseconds each frame; the area is usable once "ready".
 *
 * Arguments:
 * 0: Centre ASL <ARRAY>
 * 1: Radius (m) <NUMBER> (default: setting)
 *
 * Return Value:
 * Area <HASHMAP>
 */
params ["_center", ["_radius", GVAR(defaultRadius)]];

_radius = _radius min GVAR(maxRadius) max 5;
private _spacing = GVAR(spacing);
private _n = ceil (_radius / _spacing);
private _columns = [];
for "_ix" from -_n to _n do {
    for "_iy" from -_n to _n do {
        if (_ix * _ix + _iy * _iy <= _n * _n) then {_columns pushBack [_ix, _iy]};
    };
};

private _id = GVAR(nextAreaId);
GVAR(nextAreaId) = _id + 1;

private _area = createHashMapFromArray [
    ["id", _id],
    ["center", _center],
    ["radius", _radius],
    ["spacing", _spacing],
    ["ready", false],
    ["pos", []],        // node positions ASL
    ["col", []],        // node grid column [ix, iy]
    ["edges", []],      // per node: [[to, cost, type, extra], ...]
    ["cells", createHashMap], // [ix, iy] -> node indices
    ["blocked", createHashMap], // [from, to] -> true, found while moving (locked doors...)
    ["dead", createHashMap],    // points dropped as unwalkable (wall tops, thin ledges)
    ["phase", "FLOORS"],
    ["columns", _columns],
    ["i", 0],
    ["started", diag_tickTime]
];
GVAR(areas) set [_id, _area];

[LINKFUNC(scanStep), 0, [_area]] call CBA_fnc_addPerFrameHandler;
[format ["Scanning %1 m area (%2 columns)...", round _radius, count _columns]] call FUNC(feedback);

_area
