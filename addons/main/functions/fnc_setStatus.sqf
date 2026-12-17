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
    _group setVariable [QGVAR(status), _text, true];
};
