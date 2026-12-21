#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Debug log line with a tag, so one test log can be searched per feature (#breach, #jam...).
 * Also counted per tag: the counts are in the status line every minute.
 *
 * Arguments:
 * 0: Tag <STRING>
 * 1: Text, or an array for format <STRING, ARRAY>
 */
params ["_tag", "_text"];
if (!GVAR(debug)) exitWith {};
if (_text isEqualType []) then {_text = format _text};
GVAR(stats) set [_tag, (GVAR(stats) getOrDefault [_tag, 0]) + 1];
diag_log format ["[TrueNavMesh] %1 #%2 %3", CBA_missionTime toFixed 1, _tag, _text];
