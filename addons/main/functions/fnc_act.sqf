#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Climb up, drop down or vault, one frame at a time. The unit plays a vault
 * animation and is carried along an arc from the start to the landing spot.
 *
 * Another mod can take the move over by setting sai_main_climbHandler:
 *   sai_main_climbHandler = {
 *       params ["_unit", "_fromASL", "_toASL", "_type"]; // type 2 climb, 3 drop, 4 vault
 *       // start your climb, return its duration in seconds, or -1 to let Smart AI do it
 *   };
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Landing spot ASL <ARRAY>
 * 3: Link type <NUMBER>
 *
 * Return Value:
 * Done <BOOL>
 */
params ["_unit", "_u", "_to", "_type"];

private _now = CBA_missionTime;
private _act = _u getOrDefault ["act", []];

if (_act isEqualTo []) then {
    private _from = getPosASL _unit;
    private _dur = [0, 0, 1.3, 0.7, 1.0] select _type;
    private _external = -1;
    if (!isNil QGVAR(climbHandler)) then {
        _external = [_unit, _from, _to, _type] call GVAR(climbHandler);
        if !(_external isEqualType 0) then {_external = -1};
    };
    if ((_u get "mode") == "MOVE" && {_u getOrDefault ["direct", false]}) then {_unit disableAI "PATH"};
    _unit disableAI "ANIM";
    if (_external < 0) then {
        [_unit, [_unit, "VAULT"] call FUNC(moveAnim)] remoteExec ["switchMove", 0];
    } else {
        _dur = _external;
    };
    _unit setDir (_from getDir _to);
    _act = [_from, _to, _type, _now, _dur, _external >= 0];
    _u set ["act", _act];
    _u set ["mode", "ACT"];
};

_act params ["_from", "_to", "_type", "_t0", "_dur", "_external"];
private _t = ((_now - _t0) / (_dur max 0.1)) min 1;

if (!_external) then {
    private _dz = (_to select 2) - (_from select 2);
    private _h = _t;
    private _z = 0;
    switch (_type) do {
        case EDGE_CLIMB: {
            // Rise first, then move over the edge.
            _h = (_t * 1.7 - 0.7) max 0 min 1;
            _z = (_from select 2) + _dz * ((_t * 1.6) min 1);
        };
        case EDGE_DROP: {
            _h = (_t * 2) min 1;
            _z = (_from select 2) + _dz * _t * _t;
        };
        default {
            _z = (_from select 2) + _dz * _t + 0.7 * sin (_t * 180);
        };
    };
    _unit setPosASL [
        (_from select 0) + ((_to select 0) - (_from select 0)) * _h,
        (_from select 1) + ((_to select 1) - (_from select 1)) * _h,
        _z
    ];
    _unit setVelocity [0, 0, 0];
};

if (_t < 1) exitWith {false};

if (!_external || {(getPosASL _unit) distance _to > 1.5}) then {_unit setPosASL _to};
_u set ["act", []];
_u set ["mode", "STAND"];
_u set ["anim", ""];
_unit enableAI "ANIM";
private _stop = [_unit, "STOP"] call FUNC(moveAnim);
if (_stop != "") then {[_unit, _stop] remoteExec ["switchMove", 0]};
true
