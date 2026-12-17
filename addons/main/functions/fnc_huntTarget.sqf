#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The enemy a hunting group goes after, and where it thinks he is.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Leader <OBJECT>
 * 2: Knows where every enemy is (a Zeus hunt order) <BOOL> (default: false)
 *
 * Return Value:
 * [target or objNull, position ASL to go to] <ARRAY>
 */
params ["_group", "_leader", ["_omni", false]];

private _state = _group getVariable QGVAR(state);
private _leash = _state getOrDefault ["leash", []];
private _side = side _group;
private _best = objNull;
private _bestPos = [];
private _bestD = GVAR(huntRange);
{
    if (alive _x && {!captive _x} && {(_side getFriend side group _x) < 0.6}) then {
        private _pos = [];
        if (_omni || {GVAR(huntKnows)}) then {
            _pos = getPosASL _x;
        } else {
            // Where the group believes he is, not where he really is.
            if ((_leader knowsAbout _x) > 1) then {
                _pos = (_leader targetKnowledge _x) select 6;
                if (_pos isNotEqualTo []) then {
                    // The height format isn't documented: take whichever reading matches his level.
                    private _realZ = (getPosASL _x) select 2;
                    private _asAGL = AGLToASL _pos;
                    if (abs ((_asAGL select 2) - _realZ) < abs ((_pos select 2) - _realZ)) then {_pos = _asAGL};
                };
            };
        };
        if (_pos isNotEqualTo []) then {
            private _d = _leader distance _pos;
            if (_d < _bestD && {_leash isEqualTo [] || {(_pos distance2D (_leash select 0)) <= (_leash select 1) + 10}}) then {
                _best = _x;
                _bestPos = _pos;
                _bestD = _d;
            };
        };
    };
} forEach (allUnits select {!(_x isKindOf "VirtualMan_F")});
[_best, _bestPos]
