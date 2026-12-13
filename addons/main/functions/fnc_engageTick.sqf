#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Looks for threats a few times a second. With an enemy in sight the unit stops
 * and fights; when the enemy is down or gone for a moment he carries on.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 *
 * Return Value:
 * Fighting (skip movement) <BOOL>
 */
params ["_unit", "_u"];

private _now = CBA_missionTime;
if (_now >= (_u getOrDefault ["nextLook", 0])) then {
    _u set ["nextLook", _now + 0.25 + random 0.1];
    private _t = [_unit] call FUNC(findThreat);
    if (!isNull _t) then {
        _u set ["target", _t];
        _u set ["engageUntil", _now + 2];
    };
};

private _t = _u getOrDefault ["target", objNull];
if (isNull _t || {!alive _t} || {_now > (_u getOrDefault ["engageUntil", 0])}) exitWith {
    if (!isNull _t) then {
        _u set ["target", objNull];
        _unit doWatch objNull;
    };
    false
};
if ((_u get "mode") == "ACT") exitWith {false};

[_unit, _u] call FUNC(stand);
if (_now >= (_u getOrDefault ["nextFire", 0])) then {
    _u set ["nextFire", _now + 0.6];
    _unit doWatch _t;
    _unit doTarget _t;
    _unit doFire _t;
};
true
