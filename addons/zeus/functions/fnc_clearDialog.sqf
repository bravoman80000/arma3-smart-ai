#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Zeus dialog for a clear order with a chosen radius.
 *
 * Arguments:
 * 0: Groups <ARRAY>
 * 1: Centre ASL <ARRAY>
 */
params ["_groups", "_position"];

["Clear area", [
    ["SLIDER", ["Radius (m)", "The group searches every spot it can reach inside this radius."], [3, 60, 15, 0]]
], {
    params ["_values", "_args"];
    _args params ["_groups", "_position"];
    [_groups, "CLEAR", [_position, _values select 0]] call EFUNC(main,sendOrder);
}, {}, [_groups, _position]] call zen_dialog_fnc_create;
