#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Picks the clear order's next spot: the unseen spot nearest by actual route (not in a
 * straight line through walls), so the group finishes a room before moving on, and
 * plans the route there. Runs in the background like planPath.
 *
 * Arguments:
 * 0: Group state <HASHMAP>
 * 1: Leader position ASL <ARRAY>
 */
params ["_state", "_from"];

private _id = (_state getOrDefault ["planId", 0]) + 1;
_state set ["planId", _id];
_state set ["planning", true];
_state set ["planFail", ""];

[_state, _from, _id] spawn {
    params ["_state", "_from", "_id"];
    private _area = GVAR(areas) getOrDefault [_state getOrDefault ["clearArea", -1], createHashMap];
    private _route = [];
    private _fail = "";
    if (count _area == 0) then {
        // The network was rescanned (something changed): list the spots again.
        _state set ["needSetup", true];
    } else {
        private _pending = _state get "pending";
        private _s = [_area, _from] call FUNC(nearestNode);
        if (_s < 0) exitWith {_fail = "lost the walk network"};
        private _nodes = [_area, _s, _pending, _state getOrDefault ["skip", []]] call FUNC(findPath);
        if (_nodes isEqualTo []) exitWith {
            // Whatever is left can't be reached from here.
            _state set ["pending", createHashMap];
        };
        _pending deleteAt ((_nodes select -1) select 0);
        _route = [_area, _nodes, _from] call FUNC(buildRoute);
    };
    if ((_state get "planId") == _id) then {
        _state set ["path", _route];
        _state set ["wp", 0];
        _state set ["areaId", _area getOrDefault ["id", -1]];
        _state set ["planFail", _fail];
        _state set ["planning", false];
    };
};
