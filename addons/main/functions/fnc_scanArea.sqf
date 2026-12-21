#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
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
 * 5: Scan spacing (m), 0 for the setting (or 0.35 in a parkour area) <NUMBER> (default: 0)
 * 6: Parkour area: fine scan, thin ledges kept, jump links, fully scripted single file <BOOL> (default: false)
 *
 * Return Value:
 * Area <HASHMAP>
 */
params ["_center", ["_radius", GVAR(defaultRadius)], ["_eden", false], ["_up", GVAR(scanUp)], ["_down", GVAR(scanDown)], ["_spacing", 0], ["_parkour", false], ["_box", []]];

_radius = _radius min ([GVAR(maxRadius), 213] select _eden) max 5;
if (_spacing <= 0) then {_spacing = [1, 0.35] select _parkour};
_spacing = _spacing max 0.25 min 2;
private _n = ceil (_radius / _spacing);
private _columns = [];
for "_ix" from -_n to _n do {
    for "_iy" from -_n to _n do {
        if (_box isEqualTo []) then {
            if (_ix * _ix + _iy * _iy <= _n * _n) then {_columns pushBack [_ix, _iy]};
        } else {
            // A Walk Network logic's box (or oval), turned with the logic.
            _box params ["_ba", "_bb", "_bdir", "_brect"];
            private _wx = _ix * _spacing;
            private _wy = _iy * _spacing;
            private _lx = _wx * cos _bdir - _wy * sin _bdir;
            private _ly = _wx * sin _bdir + _wy * cos _bdir;
            if ([((_lx / _ba) ^ 2) + ((_ly / _bb) ^ 2) <= 1, abs _lx <= _ba && {abs _ly <= _bb}] select _brect) then {_columns pushBack [_ix, _iy]};
        };
    };
};

private _id = GVAR(nextAreaId);
GVAR(nextAreaId) = _id + 1;

private _area = createHashMapFromArray [
    ["id", _id],
    ["center", _center],
    ["radius", _radius],
    ["spacing", _spacing],
    ["parkour", _parkour],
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
    ["phase", "DOORS"],
    ["columns", _columns],
    ["i", 0],
    ["started", diag_tickTime]
];
if (_parkour) then {_area set ["spotSize", 1]; _area set ["edgePts", createHashMap]};
if (_eden) exitWith {_area};
GVAR(areas) set [_id, _area];

[LINKFUNC(scanStep), 0, [_area]] call CBA_fnc_addPerFrameHandler;
[format ["Scanning %1 m area (%2 columns, %3 m spacing%4)...", round _radius, count _columns, _spacing, [", parkour", ""] select !_parkour]] call FUNC(feedback);

_area
