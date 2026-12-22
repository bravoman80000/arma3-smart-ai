#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Makes a group smart. Runs where the group is local (server or headless client).
 *
 * Arguments:
 * 0: Group <GROUP>
 *
 * Return Value:
 * Group state, or nil <HASHMAP>
 */
params ["_group"];

if (!local _group) exitWith {
    [format ["%1 isn't run by this machine: the order goes where it is", groupId _group], 2] call FUNC(feedback);
    nil
};

private _state = _group getVariable QGVAR(state);
if (!isNil "_state") exitWith {_state};
if (GVAR(skipWebknight) && {[_group] call FUNC(isWebknight)}) exitWith {
    [format ["%1 is run by Webknight's AI: left alone (setting: Leave Webknight AI alone)", groupId _group], 2] call FUNC(feedback);
    nil
};

_state = createHashMapFromArray [
    ["task", "HOLD"],
    ["path", []],
    ["wp", 0],
    ["trail", [[getPosASL leader _group, EDGE_WALK, [], -1, -1]]],
    ["trailId", 0],
    ["planning", false],
    ["planFail", ""],
    ["needPlan", false],
    ["pace", GVAR(pace)],
    ["leader", objNull],
    ["replans", 0],
    ["pending", createHashMap],
    // Between orders its own AI picks where to go and TrueNavMesh walks it there (see
    // autoTick); back to normal AI once out of every walk network (unless forced).
    ["auto", true],
    ["group", _group],
    ["autoIn", CBA_missionTime]
];
_group setVariable [QGVAR(state), _state];
_group setVariable [QGVAR(smart), true, true];
_group setBehaviour "AWARE";
_group setVariable ["lambs_danger_disableGroupAI", true, true];

{
    if (alive _x && {!([_x] call FUNC(handsOff))}) then {[_x] call FUNC(prepareUnit)};
} forEach units _group;

GVAR(groups) pushBackUnique _group;
if (GVAR(pfh) < 0) then {
    GVAR(lastTick) = CBA_missionTime;
    GVAR(pfh) = [{["walking", FUNC(tick), _this] call FUNC(timed)}, 0, []] call CBA_fnc_addPerFrameHandler;
};
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Made smart: %2 (%3 men, %4)", CBA_missionTime toFixed 1, groupId _group, count units _group, side _group]};
[_group, "Standing by"] call FUNC(setStatus);
_state
