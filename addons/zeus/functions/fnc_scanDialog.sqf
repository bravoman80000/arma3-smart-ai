#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Zeus dialog to scan an area into a walk network.
 *
 * Arguments:
 * 0: Centre ASL <ARRAY>
 */
params ["_position"];

["Scan walk network (TrueNavMesh)", [
    ["SLIDER", ["Radius (m)", "Everything inside is scanned: buildings, tunnels, bunkers, rooftops. Bigger takes longer."], [5, EGVAR(main,maxRadius), EGVAR(main,defaultRadius), 0]],
    ["SLIDER", ["Spot size (m)", "How far apart the network's spots are. Smaller = tighter network for narrow walkways and thin corridors."], [1, 4, EGVAR(main,spotSize), 1]],
    ["SLIDER", ["Scan spacing (m)", "How far apart the scan's sample points are. Smaller finds narrow doorways and thin walkways but scans much slower."], [0.25, 1.5, EGVAR(main,spacing), 2]],
    ["CHECKBOX", ["Parkour area", "Narrow ledges, pipes and wall tops kept, jumps across gaps, men move scripted in single file. Uses 0.35 m spacing and 1 m spots unless you set spacing lower. Slow: keep the radius small."], false]
], {
    params ["_values", "_position"];
    _values params ["_radius", "_spot", "_spacing", "_parkour"];
    if (_parkour) then {_spacing = _spacing min 0.35};
    [QEGVAR(main,scan), [_position, _radius, _spot, _spacing, _parkour]] call CBA_fnc_serverEvent;
}, {}, _position] call zen_dialog_fnc_create;
