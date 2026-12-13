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

// Zeus links two spots by hand (an opening the scan missed).
[QGVAR(addLink), {
    params ["_from", "_to"];
    private _area = [[_from, _to]] call FUNC(findArea);
    if (count _area == 0 || {!(_area get "ready")}) exitWith {["Link: both ends must be inside one scanned area"] call FUNC(feedback)};
    private _a = [_area, _from, 3] call FUNC(nearestNode);
    private _b = [_area, _to, 3] call FUNC(nearestNode);
    if (_a < 0 || {_b < 0} || {_a == _b}) exitWith {["Link: no walk network at one of the ends"] call FUNC(feedback)};
    private _pos = _area get "pos";
    private _pa = _pos select _a;
    private _pb = _pos select _b;
    // A door in the way becomes a door link, so the AI open it.
    private _hits = ([_pa vectorAdd [0, 0, 1], _pb vectorAdd [0, 0, 1], 8] call FUNC(rayHits));
    private _door = [_hits] call FUNC(doorFromHits);
    if (_door isEqualTo [] && {_hits isNotEqualTo []}) then {
        // Something else in the way (modded door with odd names): open whatever it is.
        private _obj = (_hits select 0) select 3;
        if (isNull _obj) then {_obj = (_hits select 0) select 2};
        if (!isNull _obj) then {_door = [_obj, 1]};
    };
    private _type = [EDGE_WALK, EDGE_DOOR] select (_door isNotEqualTo []);
    private _cost = (_pa distance _pb) + 0.5;
    ((_area get "edges") select _a) pushBack [_b, _cost, _type, _door];
    ((_area get "edges") select _b) pushBack [_a, _cost, _type, _door];
    {(_area get "dead") deleteAt _x} forEach [_a, _b];
    (_area get "blocked") deleteAt [_a, _b];
    (_area get "blocked") deleteAt [_b, _a];
    [format ["Linked (%1)", ["walk", "door"] select (_type == EDGE_DOOR)]] call FUNC(feedback);
    [_area] call FUNC(sendNetwork);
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
