#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Zeus dialog to scan an area into a walk network.
 *
 * Arguments:
 * 0: Centre ASL <ARRAY>
 */
params ["_position"];

["Scan area for Smart AI", [
    ["SLIDER", ["Radius (m)", "Everything inside is scanned: buildings, tunnels, bunkers, rooftops. Bigger takes longer."], [5, EGVAR(main,maxRadius), EGVAR(main,defaultRadius), 0]],
    ["SLIDER", ["Spot size (m)", "How far apart the network's spots are. Smaller = tighter network for narrow walkways and thin corridors."], [1, 4, EGVAR(main,spotSize), 1]]
], {
    params ["_values", "_position"];
    [QEGVAR(main,scan), [_position, _values select 0, _values select 1]] call CBA_fnc_serverEvent;
}, {}, _position] call zen_dialog_fnc_create;
