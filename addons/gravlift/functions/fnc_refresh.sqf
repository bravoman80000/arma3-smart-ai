#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Server: shows or hides a lift's beam on every machine (players joining later too) and
 * updates the list of lifts the AI may route through (sai_main_navLinks).
 * The beam code is sent along, so players don't need the mod to see it.
 *
 * Arguments:
 * 0: Lift id <NUMBER>
 */
params ["_id"];

private _lift = GVAR(lifts) getOrDefault [_id, createHashMap];
private _jip = format ["%1_%2", QGVAR(beam), _id];
if (count _lift > 0 && {_lift get "on"}) then {
    [[_id, [_lift get "pad", _lift get "exit", _lift get "radius", _lift get "fx", _lift get "height"]], FUNC(beam)] remoteExec ["call", 0, _jip];
} else {
    remoteExec ["", _jip];
    [[_id, []], FUNC(beam)] remoteExec ["call", 0];
};

private _links = [];
{
    if ((_y get "on") && {_y get "ai"} && {!isNull (_y get "owner")}) then {
        _links pushBack [_y get "pad", _y get "exit", _y get "owner", _y get "radius"];
    };
} forEach GVAR(lifts);
missionNamespace setVariable [QEGVAR(main,navLinks), _links, true];

// For Zeus: where the lifts are and what state they're in (labels, nearest-lift modules)
private _info = [];
{
    _info pushBack [_x, _y get "pad", _y get "exit", _y get "on", _y get "players", _y get "radius", _y get "height", _y get "ai"];
} forEach GVAR(lifts);
missionNamespace setVariable [QGVAR(info), _info, true];
