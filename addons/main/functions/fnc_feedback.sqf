#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Tells every Zeus a short message.
 *
 * Arguments:
 * 0: Message <STRING>
 * 1: 1 important (loading, scans, failures), 2 detail (each group's reactions) <NUMBER> (default: 1)
 */
params ["_text", ["_level", 1]];
if (is3DEN) exitWith {diag_log ("[TrueNavMesh] Eden: " + _text); [_text, 0, 4] call BIS_fnc_3DENNotification};
if (GVAR(debug)) then {diag_log ("[TrueNavMesh] " + _text)};
if (_level > GVAR(zeusChat)) exitWith {};
[QGVAR(feedback), [_text]] call CBA_fnc_globalEvent;
