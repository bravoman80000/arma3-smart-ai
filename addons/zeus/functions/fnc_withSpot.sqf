#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Runs an order at a spot. Right-clicked on the AI themselves? Then the next
 * left-click in the Zeus view picks the spot (right-click cancels).
 *
 * Arguments:
 * 0: Groups <ARRAY>
 * 1: Hovered entity from the context menu <ANY>
 * 2: Position from the context menu <ARRAY>
 * 3: Code, called with [groups, spot ASL, args] <CODE>
 * 4: Arguments <ANY> (default: [])
 * 5: Prompt <STRING> (default: "Click the spot")
 */
params ["_groups", "_hovered", "_position", "_code", ["_args", []], ["_prompt", "Click the spot"]];

private _onAI = switch (true) do {
    case (_hovered isEqualType objNull): {!isNull _hovered && {group _hovered in _groups}};
    case (_hovered isEqualType grpNull): {_hovered in _groups};
    default {false};
};
if (_onAI) exitWith {
    GVAR(pick) = [_groups, _code, _args];
    [objNull, _prompt + " (right-click to cancel)"] call BIS_fnc_showCuratorFeedbackMessage;
};
[_groups, [_position] call FUNC(clickPos), _args] call _code;
