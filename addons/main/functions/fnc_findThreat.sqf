#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Nearest enemy the unit can see right now: anyone in plain sight close by
 * (even behind him, he hears them), or a known enemy further out.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * Enemy, or objNull <OBJECT>
 */
params ["_unit"];

// Their own AI's spotting only (setting off): the enemy it is fighting, if in sight.
if (!GVAR(ownSpotting)) exitWith {
    private _t = getAttackTarget _unit;
    if (isNull _t) then {_t = assignedTarget _unit};
    if (isNull _t || {!alive _t} || {(side group _unit getFriend side group _t) >= 0.6}) exitWith {objNull};
    if ((_unit knowsAbout _t) < 1.5) exitWith {objNull};
    if (([_unit, "VIEW", _t] checkVisibility [eyePos _unit, aimPos _t]) < 0.25) exitWith {objNull};
    _t
};

// An enemy he couldn't fire at for friendlies in the way (fireLineTick): not him for now.
((_unit getVariable [QGVAR(state), createHashMap]) getOrDefault ["avoid", [objNull, -1]]) params ["_avoid", "_avoidEnd"];
if (CBA_missionTime > _avoidEnd) then {_avoid = objNull};

private _eye = eyePos _unit;
private _side = side group _unit;
private _best = objNull;
private _bestD = 1e9;

{
    private _d = _unit distance _x;
    if (_d < _bestD && {_x != _avoid} && {alive _x} && {!captive _x} && {(_side getFriend side group _x) < 0.6}) then {
        private _rel = _unit getRelDir _x;
        if (_rel > 180) then {_rel = 360 - _rel};
        if (_d < 10 || {_rel < 100} || {_unit knowsAbout _x > 1}) then {
            if (([_unit, "VIEW", _x] checkVisibility [_eye, aimPos _x]) > 0.25) then {
                _best = _x;
                _bestD = _d;
            };
        };
    };
} forEach (_unit nearEntities ["CAManBase", GVAR(spotRange)]);

if (isNull _best) then {
    private _known = _unit findNearestEnemy _unit;
    if (!isNull _known && {_known != _avoid} && {alive _known} && {_unit distance _known < GVAR(engageRange)}
        && {([_unit, "VIEW", _known] checkVisibility [_eye, aimPos _known]) > 0.25}) then {
        _best = _known;
    };
};

if (!isNull _best) then {
    _unit reveal [_best, 4];
    [group _unit, _best, getPosASL _best] call FUNC(noteEnemy);
};
_best
