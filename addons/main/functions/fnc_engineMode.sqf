#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Out in the open a smart group is just normal Arma AI (and LAMBS, if loaded): it moves,
 * takes cover and fights on its own. TrueNavMesh takes over again for orders, and when the
 * fight or the group goes inside a structure.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Group state <HASHMAP>
 * 2: Normal AI on <BOOL>
 */
params ["_group", "_state", "_on"];

if ((_state getOrDefault ["engine", false]) isEqualTo _on) exitWith {};
_state set ["engine", _on];
_group setVariable ["lambs_danger_disableGroupAI", [true, nil] select _on, true];
{
    private _u = _x getVariable QGVAR(state);
    if (!isNil "_u") then {
        [_x, _u] call FUNC(stand);
        _u set ["direct", false];
        _u set ["fmode", ""];
        _u set ["watching", false];
        _x doWatch objNull;
        _x forceSpeed -1;
        if (_on) then {
            _x enableAI "PATH";
            _x enableAI "COVER";
            _x enableAI "AUTOCOMBAT";
            _x enableAI "SUPPRESSION";
            _x enableAI "ANIM";
            _x setUnitPos "AUTO";
            _x setVariable ["lambs_danger_disableAI", nil, true];
            _x doFollow leader _group;
        } else {
            _x disableAI "PATH";
            _x disableAI "COVER";
            _x disableAI "AUTOCOMBAT";
            _x disableAI "SUPPRESSION";
            _x setUnitPos "UP";
            _x setVariable ["lambs_danger_disableAI", true, true];
            doStop _x;
        };
    };
} forEach units _group;
if (!_on) then {
    // Followers find their way back onto the leader's (fresh) footsteps.
    private _leader = leader _group;
    _state set ["trailId", (_state get "trailId") + 1];
    _state set ["trail", [[getPosASL _leader, EDGE_WALK, [], -1, -1]]];
};
