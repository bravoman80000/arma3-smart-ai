#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grav lifts (the gravlift add-on) whose pad and exit are both on the same walk network
 * become one-way links of it, so routes may go by lift from one deck to another. (Lifts
 * between two networks, or to open ground, are handled by planPath.) Not baked. Run again
 * when a lift is made, removed or switched, or networks are joined (see blockTick).
 *
 * Arguments:
 * 0: Area <HASHMAP>
 */
params ["_area"];

private _links = missionNamespace getVariable [QGVAR(navLinks), []];
_area set ["liftsFor", +_links];
private _pos = _area get "pos";
private _edges = _area get "edges";
private _changed = false;
{
    private _left = _x select {(_x select 2) != EDGE_LIFT};
    if (count _left != count _x) then {_edges set [_forEachIndex, _left]; _changed = true};
} forEach _edges;
private _added = 0;
{
    _x params ["_in", "_out", "_obj", ["_radius", 1.5]];
    if (isNull _obj) then {continue};
    private _a = [_area, _in] call FUNC(nearestNode);
    private _b = [_area, _out] call FUNC(nearestNode);
    if (_a < 0 || {_b < 0} || {_a == _b}) then {continue};
    // (The ride counts as 10 m of walking.)
    private _cost = ((_pos select _a) distance _in) + 10 + (_out distance (_pos select _b));
    (_edges select _a) pushBack [_b, _cost, EDGE_LIFT, [_out, _radius, _obj], [_in, _out]];
    _added = _added + 1;
} forEach _links;
if (!_changed && {_added == 0}) exitWith {};
_area set ["reachCache", []];
["lift", ["network %1: %2 grav lift(s) with both ends on it, AI may go by them", _area get "id", _added]] call FUNC(debugLog);
