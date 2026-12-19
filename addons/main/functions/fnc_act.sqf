#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Climb up, drop down, vault, go up or down a ladder or jump a gap, one frame at a time.
 *
 * Ladders are fully scripted (the game's ladder action can't be driven for AI): the man
 * plays the ladder animation and is carried up or down the ladder's own line, read from
 * the ladder object each time so moved compositions still work.
 *
 * Climbs and vaults use Advanced Vault System when it's loaded and has animations for
 * the unit's skeleton: the unit is faced at the obstacle and AVS does the move. If AVS
 * doesn't get him to the landing spot, or for drops, TrueNavMesh plays the vanilla vault
 * and carries him along an arc instead.
 *
 * Another mod can also take the move over with sai_main_climbHandler:
 *   sai_main_climbHandler = {
 *       params ["_unit", "_fromASL", "_toASL", "_type"]; // type 2 climb, 3 drop, 4 vault
 *       // start your climb, return its duration in seconds, or -1 to let TrueNavMesh do it
 *   };
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Landing spot ASL <ARRAY>
 * 3: Link type <NUMBER>
 * 4: Link extra (ladders: [object, ladder index]) <ARRAY> (default: [])
 *
 * Return Value:
 * Done <BOOL>
 */
params ["_unit", "_u", "_to", "_type", ["_extra", []]];

#define KIND_OWN 0
#define KIND_HANDLER 1
#define KIND_AVS 2

private _now = CBA_missionTime;
private _act = _u getOrDefault ["act", []];

if (_act isEqualTo []) then {
    private _from = getPosASL _unit;
    private _dur = [0, 0, 1.3, 0.7, 1.0, 0, 0.9] select _type;
    private _kind = KIND_OWN;

    if ((_u get "mode") == "MOVE" && {_u getOrDefault ["direct", false]}) then {_unit disableAI "PATH"};
    _unit disableAI "ANIM";
    // LAMBS paused for the move itself only (it would try to send him into cover mid-climb).
    _unit setVariable ["lambs_danger_disableAI", true];
    _unit setDir (_from getDir _to);

    // Ladder: walk to its foot, up or down its line, then step off onto the landing.
    private _line = [];
    if (_type == EDGE_LADDER) then {
        _extra params [["_obj", objNull], ["_idx", 0]];
        private _ends = [_obj, _idx] call FUNC(ladderEnds);
        if (_ends isEqualTo []) exitWith {};
        _ends params ["_bottom", "_top"];
        private _up = (_to select 2) > (_from select 2);
        private _a = [_top, _bottom] select _up;    // the end he gets on at
        private _b = [_bottom, _top] select _up;    // the end he gets off at
        // On at his own floor's height, off at the landing's (a ladder's top point is often its rail top).
        _a = [_a select 0, _a select 1, _from select 2];
        _b = [_b select 0, _b select 1, _to select 2];
        _line = [_from, _a, _b, _to];
        _dur = 0.6 + ((_a distance _b) / 1.1) + 0.6;
        _unit setDir ([(_to getDir _a), (_from getDir _a)] select _up);
        private _anim = [_unit, ["LADDERDOWN", "LADDERUP"] select _up] call FUNC(moveAnim);
        if (_anim != "") then {[_unit, _anim] remoteExec ["switchMove", 0]};
    };
    private _avs = "";
    if (_type in [EDGE_CLIMB, EDGE_VAULT] && {!(_u getOrDefault ["avsFailed", false])}) then {
        _avs = [_unit] call FUNC(avsFunction);
    };
    if (_avs != "") then {
        _kind = KIND_AVS;
        _dur = 6; // longest wait; finishes as soon as AVS's animation ends
        _unit call (missionNamespace getVariable _avs);
    } else {
        if (!isNil QGVAR(climbHandler)) then {
            private _external = [_unit, _from, _to, _type] call GVAR(climbHandler);
            if (_external isEqualType 0 && {_external >= 0}) then {
                _kind = KIND_HANDLER;
                _dur = _external;
            };
        };
    };
    if (_kind == KIND_OWN && {_type != EDGE_LADDER}) then {
        private _anim = [_unit, "VAULT"] call FUNC(moveAnim);
        if (_anim != "") then {[_unit, _anim] remoteExec ["switchMove", 0]};
    };
    _act = [_from, _to, _type, _now, _dur, _kind, _line];
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 %2 %3 from %4 to %5 (%6)", CBA_missionTime toFixed 1, _unit,
        ["walk", "door", "climb", "drop", "vault", "ladder", "jump", "lift"] param [_type, str _type], _from apply {round _x}, _to apply {round _x},
        ["own animation", "climb handler", "Advanced Vault System"] param [_kind, str _kind]]};
    _u set ["act", _act];
    _u set ["mode", "ACT"];
    // The wall guard leaves him alone: a climb or vault crosses the ledge on purpose.
    _unit setVariable [QGVAR(acting), true];
};

_act params ["_from", "_to", "_type", "_t0", "_dur", "_kind", ["_line", []]];
private _elapsed = _now - _t0;
private _t = (_elapsed / (_dur max 0.1)) min 1;

switch (_kind) do {
    case KIND_OWN: {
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
            case EDGE_JUMP: {
                _z = (_from select 2) + _dz * _t + 0.6 * sin (_t * 180);
            };
            case EDGE_LADDER: {
                // Along the line: a short step on, the climb, a short step off.
                if (_line isEqualTo []) exitWith {_z = (_from select 2) + _dz * _t};
                _line params ["_p0", "_p1", "_p2", "_p3"];
                private _on = 0.6 / _dur;
                private _off = 1 - 0.6 / _dur;
                private _q = switch (true) do {
                    case (_t < _on): {_p0 vectorAdd ((_p1 vectorDiff _p0) vectorMultiply (_t / _on))};
                    case (_t < _off): {_p1 vectorAdd ((_p2 vectorDiff _p1) vectorMultiply ((_t - _on) / ((_off - _on) max 0.01)))};
                    default {_p2 vectorAdd ((_p3 vectorDiff _p2) vectorMultiply ((_t - _off) / (1 - _off)))};
                };
                _unit setPosASL _q;
                _unit setVelocity [0, 0, 0];
                _z = -1e9;
            };
            default {
                _z = (_from select 2) + _dz * _t + 0.7 * sin (_t * 180);
            };
        };
        if (_z > -1e8) then {_unit setPosASL [
            (_from select 0) + ((_to select 0) - (_from select 0)) * _h,
            (_from select 1) + ((_to select 1) - (_from select 1)) * _h,
            _z
        ]};
        _unit setVelocity [0, 0, 0];
    };
    case KIND_AVS: {
        // Done once AVS's animation has ended (its animations start with these names).
        private _state = animationState _unit;
        private _inAvs = _state find "mainweapon_" == 0 || {_state find "pistol_" == 0} || {_state find "unarmed_" == 0};
        if (_elapsed > 0.4 && {!_inAvs}) then {_t = 1};
    };
};

if (_t < 1) exitWith {false};

private _pos = getPosASL _unit;
private _landed = (_pos distance2D _to) < 1 && {abs ((_pos select 2) - (_to select 2)) < 0.8};

if (_kind == KIND_AVS && {!_landed}) exitWith {
    // AVS refused or went elsewhere: do it the TrueNavMesh way from here.
    _u set ["act", []];
    _u set ["avsFailed", true];
    _unit setVariable [QGVAR(acting), nil];
    _unit setVariable [QGVAR(lastGood), nil];
    false
};

if (!_landed) then {_unit setPosASL _to};
_u set ["act", []];
_unit setVariable [QGVAR(acting), nil];
_unit setVariable [QGVAR(lastGood), nil];
_u set ["avsFailed", false];
_unit setVariable ["lambs_danger_disableAI", nil];
_u set ["mode", "STAND"];
_u set ["anim", ""];
_unit enableAI "ANIM";
private _stop = [_unit, "STOP"] call FUNC(moveAnim);
// Always end in a plain standing pose; some climb animations have no way back to walking.
if (_stop != "") then {[_unit, _stop] remoteExec ["switchMove", 0]};
true
