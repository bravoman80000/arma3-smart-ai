#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Adds the mission's Walk Links (pairs of synced Walk Link modules placed in Eden) to a
 * finished network. Not baked: found again from the modules each time a network is
 * loaded, joined or scanned, like ladders.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 *
 * Return Value:
 * Links added <NUMBER>
 */
params ["_area"];

if (is3DEN || {!(_area getOrDefault ["ready", false])}) exitWith {0};
private _parts = _area getOrDefault ["parts", [[_area get "center", _area get "radius"]]];
private _added = 0;
{
    _x params ["_from", "_to", "_kind"];
    private _in = _parts findIf {(((_x select 0) distance2D _from) < (_x select 1) + 2) && {((_x select 0) distance2D _to) < (_x select 1) + 2}} != -1;
    if (_in) then {
        private _res = [_area, _from, _to, _kind] call FUNC(addLink);
        if (_res isEqualType 0) then {_added = _added + 1} else {
            diag_log format ["[TrueNavMesh] Walk Link %1 -> %2 not added: %3", _from apply {round _x}, _to apply {round _x}, _res];
        };
    };
} forEach (missionNamespace getVariable [QGVAR(manualLinks), []]);
if (_added > 0) then {diag_log format ["[TrueNavMesh] Network %1: %2 Walk Link(s)", _area get "id", _added]};
_added
