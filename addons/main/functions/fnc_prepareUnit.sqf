#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Hands a unit's movement over to TrueNavMesh. The engine no longer walks him anywhere;
 * he still aims, turns and shoots by himself when standing.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 */
params ["_unit"];

if (!isNil {_unit getVariable QGVAR(state)}) exitWith {};
_unit setVariable [QGVAR(state), createHashMapFromArray [["mode", "STAND"]]];
_unit setVariable [QGVAR(smartUnit), true, true];
{_unit disableAI _x} forEach ["PATH", "COVER", "AUTOCOMBAT", "SUPPRESSION"];
_unit setUnitPos "UP";
// Keep LAMBS Danger from moving smart units around.
_unit setVariable ["lambs_danger_disableAI", true, true];
// Gunfire nearby and hits tell him where the shooter is.
private _ehs = [
    _unit addEventHandler ["FiredNear", {
        params ["_unit", "_firer"];
        if ((side group _unit getFriend side group _firer) < 0.6 && {_firer isKindOf "CAManBase"}) then {
            // (Heard: that's where he is now.)
            if (CBA_missionTime >= (_unit getVariable [QGVAR(nextHeard), 0])) then {
                _unit setVariable [QGVAR(nextHeard), CBA_missionTime + 1];
                [group _unit, _firer, getPosASL _firer, false] call FUNC(noteEnemy);
            };
            if (_unit knowsAbout _firer < 1.5) then {
                _unit reveal [_firer, 1.5];
                [_unit, _firer, 1.5] call FUNC(shareContact);
            };
        };
    }],
    // Grenade limit: a throw counts for his team and his side at this contact.
    _unit addEventHandler ["Fired", {
        params ["_unit", "_weapon", "", "", "", "_mag"];
        private _pk = (_unit getVariable [QGVAR(state), createHashMap]) getOrDefault ["peek", []];
        if (_pk isNotEqualTo [] && {_weapon == currentWeapon _unit}) then {
            // A shot from a lean (peekTick).
            private _info = _pk select 6;
            _info set ["shots", (_info get "shots") + 1];
            _info set ["lastShot", CBA_missionTime];
        };
        if (_weapon != "Throw" || {!((toLowerANSI _mag) in (missionNamespace getVariable [QGVAR(nadeMags), createHashMap]))}) exitWith {};
        group _unit setVariable [QGVAR(nadeT), CBA_missionTime];
        group _unit setVariable [QGVAR(fragT), CBA_missionTime];
        GVAR(sideNades) pushBack [side group _unit, getPosASL _unit, CBA_missionTime, true];
        [_unit] call FUNC(nadeThrown);
        // (Next frame: the one just thrown is out of his inventory by then.)
        [{if (!isNull _this) then {[_this] call FUNC(nadeTick)}}, _unit] call CBA_fnc_execNextFrame;
    }],
    _unit addEventHandler ["Hit", {
        params ["_unit", "_source", "", "_instigator"];
        if (isNull _instigator) then {_instigator = _source};
        // Hit while leaning: he comes back in (peekTick).
        (_unit getVariable [QGVAR(state), createHashMap]) set ["leanHit", CBA_missionTime];
        if (!isNull _instigator) then {
            _unit reveal [_instigator, 4];
            if (_instigator != _unit) then {[group _unit, _instigator, getPosASL _instigator, false] call FUNC(noteEnemy)};
            [_unit, _instigator, 2] call FUNC(shareContact);
            if !(([_unit, "VIEW", _instigator] checkVisibility [eyePos _unit, eyePos _instigator]) > 0.3) then {
                // Shot by someone he can't see: the group gets into cover facing him.
                group _unit setVariable [QGVAR(hitBy), [getPosASL _instigator, CBA_missionTime]];
            };
        };
    }]
];
_unit setVariable [QGVAR(ehs), _ehs];
// (His grenades are ours to throw from now on.)
[_unit] call FUNC(nadeTick);
if (currentWeapon _unit == secondaryWeapon _unit && {primaryWeapon _unit != ""}) then {
    _unit selectWeapon primaryWeapon _unit;
};
