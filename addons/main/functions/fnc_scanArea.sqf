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
 * 2: Baking in the editor: no frame handler, the caller steps the scan <BOOL> (default: false)
 * 3: Height above the centre to scan (m) <NUMBER> (default: setting)
 * 4: Depth below the centre to scan (m) <NUMBER> (default: setting)
 *
 * Return Value:
 * Area <HASHMAP>
 */
params ["_center", ["_radius", GVAR(defaultRadius)], ["_eden", false], ["_up", GVAR(scanUp)], ["_down", GVAR(scanDown)]];

_radius = _radius min ([GVAR(maxRadius), 150] select _eden) max 5;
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
    ["eden", _eden],
    ["up", _up],
    ["down", _down],
    // While scanning these hold the dense sample points; when done they are replaced by
    // the light network: one spot per open patch of floor ("room spot"), linked through
    // doorways, gaps, climbs, drops and vaults.
    ["pos", []],        // spot positions ASL
    ["col", []],        // dense only: grid column [ix, iy]
    ["ter", []],        // dense only: floor is the terrain
    ["edges", []],      // per spot: [[to, cost, type, extra, via], ...]
    ["fcells", createHashMap], // dense only: [ix, iy] -> point indices
    ["cells", createHashMap],  // done: 1 m cell [x, y] -> [[x, y, z, spot], ...] floor under each spot
    ["info", []],       // per spot: [on terrain, open floor, under a roof]
    ["blocked", createHashMap], // [from, to] -> true, found while moving (locked doors...)
    ["dead", createHashMap],    // dense only: points dropped as unwalkable (wall tops, thin ledges)
    ["phase", "FLOORS"],
    ["columns", _columns],
    ["i", 0],
    ["started", diag_tickTime]
];
if (_eden) exitWith {_area};
GVAR(areas) set [_id, _area];

[LINKFUNC(scanStep), 0, [_area]] call CBA_fnc_addPerFrameHandler;
[format ["Scanning %1 m area (%2 columns)...", round _radius, count _columns]] call FUNC(feedback);

_area
