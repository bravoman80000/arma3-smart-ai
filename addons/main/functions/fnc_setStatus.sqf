#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Label Zeus sees over the group's leader. Only sent when it changes.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Text <STRING>
 */
params ["_group", "_text"];
if (_group getVariable [QGVAR(status), ""] != _text) then {
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Label %2 (%3 men, leader %4 at %5): %6", CBA_missionTime toFixed 1, groupId _group, {alive _x} count units _group, typeOf leader _group, (getPosASL leader _group) apply {round _x}, _text]};
    _group setVariable [QGVAR(status), _text, true];
};
