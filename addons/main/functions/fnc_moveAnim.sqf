#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Animation for a smart unit's current weapon and skeleton.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Kind: "WALK", "RUN", "STOP", "VAULT", "LADDERUP" or "LADDERDOWN" <STRING>
 *
 * Return Value:
 * Animation name, lower case, "" if this skeleton has none <STRING>
 */
params ["_unit", "_kind"];

private _set = [_unit] call FUNC(skeleton);
if (count _set == 0) exitWith {""};
if (_kind in _set) exitWith {toLowerANSI (_set get _kind)};

// Built-in human moves by weapon
private _w = currentWeapon _unit;
private _type = switch (true) do {
    case (_w == ""): {2};
    case (_w == handgunWeapon _unit): {1};
    default {0};
};

// Crouched (enemies about): the same moves bent low, where this skeleton has them.
if (_kind in ["WALK", "RUN", "STOP"] && {_unit getVariable [QGVAR(crouch), false]}) then {
    private _a = switch (_kind) do {
        case "WALK": {["amovpknlmwlksraswrfldf", "amovpknlmwlksraswpstdf", "amovpknlmwlksnonwnondf"] select _type};
        case "RUN": {["amovpknlmrunsraswrfldf", "amovpknlmrunsraswpstdf", "amovpknlmrunsnonwnondf"] select _type};
        default {["amovpknlmstpsraswrfldnon", "amovpknlmstpsraswpstdnon", "amovpknlmstpsnonwnondnon"] select _type};
    };
    private _moves = getText (configOf _unit >> "moves");
    private _key = _moves + _a;
    private _ok = GVAR(animOk) getOrDefault [_key, -1];
    if (_ok isEqualTo -1) then {
        _ok = isClass (configFile >> _moves >> "States" >> _a);
        GVAR(animOk) set [_key, _ok];
    };
    if (_ok) then {_kind = _a};
};
if (_kind select [0, 4] == "amov") exitWith {_kind};

switch (_kind) do {
    case "WALK": {["amovpercmtacsraswrfldf", "amovpercmtacsraswpstdf", "amovpercmwlksnonwnondf"] select _type};
    case "RUN": {["amovpercmrunsraswrfldf", "amovpercmrunsraswpstdf", "amovpercmrunsnonwnondf"] select _type};
    case "LADDERUP": {
        private _a = ["ladderrifleuploop", "ladderciviluploop"] select (_type > 0);
        [_a, ""] select !(isClass (configFile >> getText (configOf _unit >> "moves") >> "States" >> _a))
    };
    case "LADDERDOWN": {
        private _a = ["ladderrifledownloop", "laddercivildownloop"] select (_type > 0);
        [_a, ""] select !(isClass (configFile >> getText (configOf _unit >> "moves") >> "States" >> _a))
    };
    case "VAULT": {["aovrpercmrunsraswrfldf", "aovrpercmrunsraswpstdf", "aovrpercmrunsnonwnondf"] select _type};
    default {["amovpercmstpsraswrfldnon", "amovpercmstpsraswpstdnon", "amovpercmstpsnonwnondnon"] select _type};
}
