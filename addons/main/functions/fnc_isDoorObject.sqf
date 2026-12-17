#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Is this object a door by itself (a modded door prop)? A fairly small object with a
 * door, hatch or gate animation, or an "open" action. Cached per class.
 *
 * Arguments:
 * 0: Object <OBJECT>
 *
 * Return Value:
 * Door prop <BOOL>
 */
params ["_o"];

// Marked by hand (Zeus "Mark as door", or synced to a Door module): that whole class.
if (_o getVariable [QGVAR(isDoor), false]) exitWith {true};
if (_o isKindOf "AllVehicles") exitWith {false};

private _cls = typeOf _o;
private _known = GVAR(doorClasses) getOrDefault [_cls, -1];
if (_known isEqualType true) exitWith {_known};
private _cfg = configOf _o;
// Crates, lockers and anything else with an inventory open too, but they aren't doors.
if (_o isKindOf "ReammoBox_F" || {_o isKindOf "ReammoBox"}
    || {getNumber (_cfg >> "maximumLoad") > 0} || {getNumber (_cfg >> "transportMaxWeapons") > 0}
    || {getNumber (_cfg >> "transportMaxMagazines") > 0} || {getNumber (_cfg >> "transportMaxBackpacks") > 0}
) exitWith {
    GVAR(doorClasses) set [_cls, false];
    false
};
private _anim = (configProperties [_cfg >> "AnimationSources", "isClass _x"]) findIf {
    private _n = toLowerANSI configName _x;
    _n find "door" >= 0 || {_n find "hatch" >= 0} || {_n find "gate" >= 0}
} != -1;
if (!_anim) then {
    private _names = animationNames _o;
    if (isNil "_names") then {_names = []};
    _anim = _names findIf {private _n = toLowerANSI _x; _n find "door" >= 0 || {_n find "hatch" >= 0}} != -1;
};
if (!_anim) then {
    _anim = (configProperties [_cfg >> "UserActions", "isClass _x"]) findIf {
        (toLowerANSI (getText (_x >> "displayName") + " " + configName _x)) find "open" >= 0
    } != -1;
};
if (!_anim) then {
    // Named as a door
    private _name = toLowerANSI (_cls + " " + getText (_cfg >> "displayName"));
    // ...but not doorways and frames, which are walls with a hole
    _anim = (_name find "door" >= 0 || {_name find "hatch" >= 0}) && {_name find "doorway" < 0} && {_name find "frame" < 0}
        // Locked or sealed props named as doors can't be opened at all: they're walls.
        && {_name find "lock" < 0} && {_name find "seal" < 0};
};
if (!_anim) then {
    // An "open" action added by a script
    private _ids = actionIDs _o;
    if (isNil "_ids") then {_ids = []};
    _anim = _ids findIf {
        private _p = _o actionParams _x;
        !isNil "_p" && {_p isEqualType []} && {_p isNotEqualTo []} && {(_p select 0) isEqualType ""} && {(toLowerANSI (_p select 0)) find "open" >= 0}
    } != -1;
};
// Some objects (simple objects, odd terrain objects) answer nothing to these checks.
if (isNil "_anim") then {_anim = false};
// Not whole houses: their walls would count as doors.
private _res = _anim && {((boundingBoxReal _o) select 2) < 12};
GVAR(doorClasses) set [_cls, _res];
_res
