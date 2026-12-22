#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Sends an area's walk network to every Zeus who has "Show walk network" on, and the
 * whole network to every headless client. Server only.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Only to this client (owner id), -1 for all watchers <NUMBER> (default: -1)
 */
params ["_area", ["_to", -1]];

// Headless clients get the whole network (they run AI that walk it).
if (_to < 0 && {GVAR(hcClients) isNotEqualTo []} && {_area get "ready"}) then {
    {[_area, _x] call FUNC(sendToHC)} forEach GVAR(hcClients);
};

private _targets = [GVAR(netClients), [_to]] select (_to >= 0);
if (_targets isEqualTo [] || {!(_area get "ready")}) exitWith {};

([_area get "pos", _area get "edges"] call FUNC(netLines)) params ["_pos", "_lines"];
{
    [QGVAR(netData), [_area get "id", _pos, _lines], _x] call CBA_fnc_ownerEvent;
} forEach _targets;
