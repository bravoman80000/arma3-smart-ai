#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Zeus dialog for an order with a radius (clear, patrol, leash).
 *
 * Arguments:
 * 0: Title <STRING>
 * 1: Tooltip <STRING>
 * 2: Default radius <NUMBER>
 * 3: Groups <ARRAY>
 * 4: Centre ASL <ARRAY>
 * 5: Order <STRING>
 */
params ["_title", "_tip", "_default", "_groups", "_position", "_task"];

[_title, [
    ["SLIDER", ["Radius (m)", _tip], [3, 100, _default, 0]]
], {
    params ["_values", "_args"];
    _args params ["_groups", "_position", "_task"];
    [_groups, _task, [_position, _values select 0]] call EFUNC(main,sendOrder);
}, {}, [_groups, _position, _task]] call zen_dialog_fnc_create;
