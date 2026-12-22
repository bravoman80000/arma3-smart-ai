#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Which way to lean, if at all. Only at a real edge: something solid within 3 m of him
 * hides the spot he wants to see, and leaning out past it shows it. Or the spot is in
 * sight already, and leaning keeps his body behind the edge. With both sides open, the one
 * that shows more of what's around the spot wins.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: What he wants to see ASL <ARRAY>
 * 2: The enemy there, if any <OBJECT> (default: objNull)
 *
 * Return Value:
 * [side (-1 left, 1 right, facing the spot), how far out (m), a step out first], [] for
 * no lean <ARRAY>
 */
params ["_unit", "_aim", ["_t", objNull]];

private _eye = eyePos _unit;
private _dir = _eye getDir _aim;
private _fwd = _eye vectorFromTo _aim;
private _across = [cos _dir, -sin _dir, 0]; // to his right
private _fnc_sees = {
    params ["_from", "_to"];
    ([_unit, "VIEW", _t] checkVisibility [_from, _to]) > 0.3
};
// Something solid close in front of this eye position?
private _fnc_edge = {
    params ["_from"];
    ([_from, _from vectorAdd (_fwd vectorMultiply (3 min (_from distance _aim))), 1] call FUNC(rayHits)) isNotEqualTo []
};
private _seen = [_eye, _aim] call _fnc_sees;
if (!_seen && {!([_eye] call _fnc_edge)}) exitWith {[]};

private _best = [];
private _bestS = 0;
private _stance = stance _unit;
{
    private _step = _x;
    if (_best isEqualTo []) then {
        {
            private _side = _x;
            // How far his head really goes in this lean, measured on earlier ones (peekTick).
            private _off = _step + (GVAR(leanReach) getOrDefault [format ["%1%2", _stance, _side], 0.45]);
            private _out = _eye vectorAdd (_across vectorMultiply (_side * _off));
            // Room for his head there, and the spot in view from there?
            if (([_eye, _eye vectorAdd (_across vectorMultiply (_side * (_off + 0.15)))] call FUNC(rayHits)) isEqualTo []
                && {[_out, _aim] call _fnc_sees}
                && {!_seen || {
                    private _body = _eye vectorAdd (_across vectorMultiply (-_side * 0.5));
                    !([_body, _aim] call _fnc_sees) && {[_body] call _fnc_edge}
                }}
            ) then {
                private _s = 1 + ({[_out, _aim vectorAdd (_across vectorMultiply _x)] call _fnc_sees} count [-3, -1.5, 1.5, 3]);
                if (_s > _bestS) then {_bestS = _s; _best = [_side, _off, _step > 0]};
            };
        } forEach [-1, 1];
    };
} forEach ([[0, 0.45], [0]] select _seen);
_best
