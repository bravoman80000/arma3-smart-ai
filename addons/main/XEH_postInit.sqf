#include "script_component.hpp"

if (!isServer) exitWith {};

[QGVAR(order), LINKFUNC(order)] call CBA_fnc_addEventHandler;

[QGVAR(scan), {
    params ["_center", "_radius"];
    [_center, _radius] call FUNC(scanArea);
}] call CBA_fnc_addEventHandler;

// Forget the networks at a spot (after Zeus moves things around), so the next order rescans.
[QGVAR(forget), {
    params ["_posASL"];
    private _ids = [];
    {
        if (_posASL distance2D (_y get "center") <= (_y get "radius")) then {_ids pushBack _x};
    } forEach GVAR(areas);
    {
        GVAR(areas) deleteAt _x;
        [QGVAR(netForget), [_x]] call CBA_fnc_globalEvent;
    } forEach _ids;
    [format ["Forgot %1 walk network(s)", count _ids]] call FUNC(feedback);
}] call CBA_fnc_addEventHandler;

// A Zeus turns the network view on or off.
[QGVAR(netRequest), {
    params ["_owner", "_on"];
    if (_on) then {
        GVAR(netClients) pushBackUnique _owner;
        {[_y, _owner] call FUNC(sendNetwork)} forEach GVAR(areas);
    } else {
        GVAR(netClients) = GVAR(netClients) - [_owner];
    };
}] call CBA_fnc_addEventHandler;

addMissionEventHandler ["PlayerDisconnected", {
    params ["", "", "", "", "_owner"];
    GVAR(netClients) = GVAR(netClients) - [_owner];
}];
