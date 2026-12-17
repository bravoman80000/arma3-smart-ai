#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Group task "HUNT": one frame. Called from groupTick and runs in its scope (uses its
 * _group, _state, _leader, _lu, _now, _pace, _reacting, _fighting, _fnc_walk,
 * _fnc_failed, _fnc_sweep, and sets its _status).
 */
if (_now >= (_state get "nextHunt")) then {
    _state set ["nextHunt", _now + 2];
    ([_group, _leader, !_reacting] call FUNC(huntTarget)) params ["_target", "_tp"];
    private _last = _state get "huntPos";
    private _arrived = (_state get "wp") >= count (_state get "path") && {_last isNotEqualTo []} && {_leader distance _last < 4};
    switch (true) do {
        // Got to where we thought he was and he's not in sight: search around there.
        case (_arrived && {_reacting}): {
            [_group, "CLEAR", [_last, 12], true] call FUNC(order);
        };
        case (isNull _target): {
            _state set ["path", []];
            _state set ["huntPos", []];
            if (_reacting && {_now > (_state get "lastTarget") + 20}) then {[_group] call FUNC(returnToBase)};
        };
        // Both out in the open: let the game run the chase.
        case (GVAR(normalOutside) && {_state getOrDefault ["leaderOut", false]} && {[_tp] call FUNC(outdoors)}): {
            _state set ["lastTarget", _now];
            _state set ["huntOut", true];
            _state set ["engineDest", []];
            _state set ["path", []];
        };
        default {
            _state set ["lastTarget", _now];
            if (_last isEqualTo [] || {_tp distance _last > 3} || {(_state get "wp") >= count (_state get "path")}) then {
                _state set ["huntPos", _tp];
                [_state, getPosASL _leader, _tp, _state get "skip", true, true] call FUNC(planPath);
            };
        };
    };
};
if ((_state get "task") == "HUNT") then {
    if ((_state get "huntPos") isEqualTo []) then {
        [_leader, _lu] call FUNC(stand);
        _status = "Hunting: no enemies";
    } else {
        if (([] call _fnc_walk) == "DONE" && {_state getOrDefault ["partial", false]} && {!(_state get "planning")}
            && {_fighting isEqualTo []} && {_now > (_state getOrDefault ["nextBreachTry", 0])}) then {
            _state set ["nextBreachTry", _now + 10];
            [_group, _state, _leader, _state get "huntPos"] call FUNC(startBreach);
        };
        _status = ["Hunting", "Reacting to contact"] select _reacting;
    };
};
