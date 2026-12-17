#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Group task "CLEAR": one frame. Called from groupTick and runs in its scope (uses its
 * _group, _state, _leader, _lu, _now, _pace, _reacting, _fighting, _fnc_walk,
 * _fnc_failed, _fnc_sweep, and sets its _status).
 */
private _total = (_state get "total") max 1;
private _searching = (_state getOrDefault ["searchPos", []]) isNotEqualTo [];
_status = format ["%1 %2%3", ["Clearing", "Searching"] select _searching, round (100 * (1 - count (_state get "pending") / _total)), "%"];
if ([] call _fnc_sweep) then {
    if (_searching) then {
        _state set ["searched", [_state get "searchPos", _now]];
        [format ["%1: search done, nothing found", groupId _group], 2] call FUNC(feedback);
    } else {
        [format ["%1: area clear", groupId _group], 2] call FUNC(feedback);
    };
    if (_reacting) then {
        [_group] call FUNC(returnToBase);
    } else {
        _state set ["task", "HOLD"];
    };
    _status = "Area clear";
};
