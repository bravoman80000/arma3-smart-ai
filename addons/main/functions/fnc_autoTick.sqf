#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Auto smart AI (setting): every couple of seconds, AI groups nobody made smart are
 * checked. A group whose enemy is inside a structure, or that is stuck on its way
 * somewhere, goes smart for the job and back to normal AI afterwards. Server only.
 */
if (!GVAR(autoSmart)) exitWith {};

private _now = CBA_missionTime;
private _count = {(_x getVariable [QGVAR(state), createHashMap]) getOrDefault ["auto", false]} count GVAR(groups);
if (_count >= GVAR(autoMax)) exitWith {};

{
    private _group = _x;
    private _leader = leader _group;
    if (_count < GVAR(autoMax) && {local _group} && {alive _leader} && {!isPlayer _leader}
        && {isNil {_group getVariable QGVAR(state)}} && {side _group != civilian}
        && {isNull objectParent _leader} && {_leader isKindOf "CAManBase"}
        && {_leader checkAIFeature "PATH"}   // garrison scripts switch this off: leave those alone
        && {!(_group getVariable [QGVAR(noAuto), false])}
        && {_now > (_group getVariable [QGVAR(autoCooldown), 0])}
        && {(units _group) findIf {isPlayer _x} == -1}
        && {!GVAR(skipWebknight) || {!([_group] call FUNC(isWebknight))}}
    ) then {
        private _why = "";
        private _dest = [];

        // Its enemy is close and inside a structure.
        private _enemy = _leader findNearestEnemy _leader;
        if (!isNull _enemy && {_leader distance _enemy < 120} && {!([getPosASL _enemy] call FUNC(outdoors))}) then {
            _why = "HUNT";
        };

        // Stuck: a move order and no progress for 20 s.
        if (_why == "") then {
            private _p = getPosASL _leader;
            private _last = _group getVariable [QGVAR(autoLast), []];
            if (unitReady _leader || {_last isEqualTo []} || {_p distance (_last select 0) > 1.5}) then {
                _group setVariable [QGVAR(autoLast), [_p, _now]];
            } else {
                if (_now - (_last select 1) > 20) then {
                    _group setVariable [QGVAR(autoLast), [_p, _now]];
                    private _ed = (expectedDestination _leader) select 0;
                    if (_ed distance2D _p > 5) then {_why = "MOVE"; _dest = AGLToASL _ed};
                };
            };
        };

        if (_why != "") then {
            private _state = [_group] call FUNC(makeSmart);
            if (!isNil "_state") then {
                _state set ["auto", true];
                _count = _count + 1;
                if (_why == "HUNT") then {
                    [_group, "HUNT", [], true] call FUNC(order);
                    [format ["%1: auto smart, enemy inside a structure", groupId _group], 2] call FUNC(feedback);
                } else {
                    [_group, "MOVE", [_dest, "RUN"], true] call FUNC(order);
                    [format ["%1: auto smart, stuck", groupId _group], 2] call FUNC(feedback);
                };
            };
        };
    };
} forEach allGroups;
