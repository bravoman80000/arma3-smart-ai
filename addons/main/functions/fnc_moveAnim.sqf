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
