#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Zeus dialog: make every AI group with a man inside a radius smart.
 *
 * Arguments:
 * 0: Centre ASL <ARRAY>
 */
params ["_position"];

["Take over in radius", [
    ["SLIDER", ["Radius (m)", "Every AI group with a man inside this radius is taken over (walked by TrueNavMesh everywhere until handed back)."], [5, 500, 50, 0]],
    ["COMBO", ["Side", "Only groups of this side."], [[0, 1, 2, 3, 4], ["All sides", "BLUFOR", "OPFOR", "Independent", "Civilian"], 0]]
], {
    params ["_values", "_position"];
    _values params ["_radius", "_sideIdx"];
    private _side = [sideUnknown, west, east, independent, civilian] select _sideIdx;
    private _groups = allGroups select {
        private _g = _x;
        !(_g getVariable [QEGVAR(main,smart), false])
        && {(units _g) findIf {isPlayer _x} == -1}
        && {_sideIdx == 0 || {side _g == _side}}
        && {(units _g) findIf {alive _x && {_x isKindOf "CAManBase"} && {(_x distance2D _position) <= _radius}} != -1}
    };
    if (_groups isEqualTo []) exitWith {[objNull, "No AI groups in that radius"] call BIS_fnc_showCuratorFeedbackMessage};
    [_groups, "SMART", []] call EFUNC(main,sendOrder);
    [objNull, format ["%1 group(s) taken over", count _groups]] call BIS_fnc_showCuratorFeedbackMessage;
}, {}, _position] call zen_dialog_fnc_create;
