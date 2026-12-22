#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Ten times a second: AI men a Zeus starts or stops remote controlling.
 *  - Taken: TrueNavMesh lets go of him at once (walking, turning, aiming, holding fire,
 *    grenades). If he leads, the next man leads meanwhile, so the team carries on.
 *  - Given back: he leads again if he did, and if his group is still walked he's walked
 *    again from where the Zeus left him (groupTick picks him up).
 */
private _was = GVAR(controlled); // [[unit, group he led or grpNull], ...]
private _now = allUnits select {!isNull (_x getVariable ["bis_fnc_moduleRemoteControl_owner", objNull])};
if (_was isEqualTo [] && {_now isEqualTo []}) exitWith {};

// Given back (or dead).
{
    _x params ["_unit", "_led"];
    if (!isNull _unit) then {
        _unit setVariable [QGVAR(zeusMoved), CBA_missionTime];
        _unit setVariable [QGVAR(lastGood), nil];
        _unit setVariable [QGVAR(fallSafe), nil];
        if (isNil {_unit getVariable QGVAR(state)}) then {_unit setVariable ["lambs_danger_disableAI", nil, true]};
        if (alive _unit && {!isNull _led} && {group _unit == _led} && {local _led} && {leader _led != _unit}) then {_led selectLeader _unit};
        ["control", ["%1 isn't controlled by Zeus any more", _unit]] call FUNC(debugLog);
    };
} forEach (_was select {!((_x select 0) in _now)});

private _list = _was select {(_x select 0) in _now};
{
    private _unit = _x;
    private _group = group _unit;
    private _walked = !isNil {_unit getVariable QGVAR(state)};
    if (_list findIf {(_x select 0) == _unit} == -1) then {
        private _led = grpNull;
        private _state = _group getVariable QGVAR(state);
        if (!isNil "_state") then {
            // (A stack-up counts on every man: it's called off.)
            _state deleteAt "entry";
            if (local _group && {leader _group == _unit}) then {
                private _next = (units _group) select {alive _x && {!([_x] call FUNC(handsOff))} && {lifeState _x != "INCAPACITATED"}};
                if (_next isNotEqualTo []) then {
                    _led = _group;
                    _group selectLeader (_next select 0);
                };
            };
        };
        _list pushBack [_unit, _led];
        ["control", ["%1 is controlled by a Zeus now: %2%3", _unit, ["wasn't walked", "let go"] select _walked, ["", ", the next man leads meanwhile"] select (!isNull _led)]] call FUNC(debugLog);
    };
    if (_walked) then {
        [_unit] call FUNC(restoreUnit);
        // (LAMBS stays off him too while he's controlled.)
        _unit setVariable ["lambs_danger_disableAI", true, true];
    };
    if (_unit in GVAR(capMen)) then {
        GVAR(capMen) = GVAR(capMen) - [_unit];
        _unit enableAI "PATH";
    };
} forEach _now;
GVAR(controlled) = _list;
