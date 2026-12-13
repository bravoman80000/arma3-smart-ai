#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Tells every Zeus a short message.
 *
 * Arguments:
 * 0: Message <STRING>
 */
params ["_text"];
if (is3DEN) exitWith {[_text, 0, 4] call BIS_fnc_3DENNotification};
[QGVAR(feedback), [_text]] call CBA_fnc_globalEvent;
