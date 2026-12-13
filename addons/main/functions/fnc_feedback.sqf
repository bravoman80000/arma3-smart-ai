#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Tells every Zeus a short message.
 *
 * Arguments:
 * 0: Message <STRING>
 */
params ["_text"];
[QGVAR(feedback), [_text]] call CBA_fnc_globalEvent;
