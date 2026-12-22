#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Stores a walk network for drawing, ready made lines in blocks of 8 m.
 *
 * Arguments:
 * 0: Area id <NUMBER>
 * 1: Node positions ASL <ARRAY>
 * 2: Lines, flat [from, to, type, ...] <ARRAY>
 */
params ["_id", "_pos", "_lines"];

if (!GVAR(showNet)) exitWith {};
private _colors = [[0.2, 1, 0.2, 0.55], [1, 0.85, 0, 1], [0, 1, 1, 1], [0.25, 0.45, 1, 1], [1, 0.2, 1, 1], [1, 1, 1, 1], [1, 0.5, 0, 1], [0.6, 0.2, 1, 1]];
GVAR(net) set [_id, [_pos, _lines, _colors] call EFUNC(main,lineBuckets)];
GVAR(netAt) = []; // (work out afresh what to draw)
