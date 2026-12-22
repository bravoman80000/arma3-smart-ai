#include "script_component.hpp"

if (isServer) then {
    // A Zeus makes a lift: [pad ASL, exit ASL, facing at the exit, radius, lift time, vehicles, effects, beam height, players can use it]
    [QGVAR(create), {
        params ["_pad", "_exit", ["_dir", 0], ["_radius", 2], ["_time", 3], ["_vehicles", false], ["_fx", [true, true, true, true]], ["_height", 0], ["_players", false]];
        if ((_pad distance _exit) < 2) exitWith {["Grav lift: the exit is too close to the beam"] call EFUNC(main,feedback)};
        [_pad, _exit, _dir, _radius, _time, _vehicles, true, objNull, _fx, _height, _players] call FUNC(add);
        [format ["Grav lift made (%1)", ["going down", "going up"] select ((_exit select 2) > (_pad select 2))]] call EFUNC(main,feedback);
    }] call CBA_fnc_addEventHandler;
    // A Zeus removes the lift nearest a spot (its beam or its exit)
    [QGVAR(removeNear), {
        params ["_pos"];
        private _id = [_pos] call FUNC(nearest);
        if (_id < 0) exitWith {["Grav lift: none within 20 m"] call EFUNC(main,feedback)};
        private _owner = (GVAR(lifts) get _id) get "owner";
        [_id] call FUNC(remove);
        // An editor-placed module would bring it back nowhere, but delete it so it's gone for good
        if (!isNull _owner) then {deleteVehicle _owner};
        ["Grav lift removed"] call EFUNC(main,feedback);
    }] call CBA_fnc_addEventHandler;
    // A Zeus lets players use a lift, or not
    [QGVAR(togglePlayers), {
        params ["_id"];
        private _lift = GVAR(lifts) getOrDefault [_id, createHashMap];
        if (count _lift == 0) exitWith {};
        _lift set ["players", !(_lift get "players")];
        [_id] call FUNC(refresh);
        [format ["Grav lift: players %1", ["can't use it", "can use it"] select (_lift get "players")]] call EFUNC(main,feedback);
    }] call CBA_fnc_addEventHandler;
    // A Zeus lets AI use a lift, or not (routes through it and being carried)
    [QGVAR(toggleAI), {
        params ["_id"];
        private _lift = GVAR(lifts) getOrDefault [_id, createHashMap];
        if (count _lift == 0) exitWith {};
        _lift set ["ai", !(_lift get "ai")];
        [_id] call FUNC(refresh);
        [format ["Grav lift: AI %1", ["can't use it", "can use it"] select (_lift get "ai")]] call EFUNC(main,feedback);
    }] call CBA_fnc_addEventHandler;
    [QGVAR(reinforce), LINKFUNC(reinforce)] call CBA_fnc_addEventHandler;
    // A Zeus switches the lift nearest a spot on or off
    [QGVAR(toggleNear), {
        params ["_pos"];
        private _id = [_pos] call FUNC(nearest);
        if (_id < 0) exitWith {["Grav lift: none within 20 m"] call EFUNC(main,feedback)};
        private _lift = GVAR(lifts) get _id;
        _lift set ["on", !(_lift get "on")];
        [_id] call FUNC(refresh);
        [format ["Grav lift %1", ["off", "on"] select (_lift get "on")]] call EFUNC(main,feedback);
    }] call CBA_fnc_addEventHandler;
};

if (!hasInterface) exitWith {};
if (isNil "zen_custom_modules_fnc_register" || {isNil QEFUNC(zeus,clickPos)}) exitWith {};

#define CATEGORY "TrueNavMesh"
#define ICON "\a3\ui_f\data\igui\cfg\simpletasks\types\upload_ca.paa"

// Place it where the beam starts, then left-click where people come out.
// Exit above the beam = up lift, exit below = down lift.
[CATEGORY, "Grav Lift", {
    params ["_position"];
    private _pad = [_position, 0] call EFUNC(zeus,clickPos);
    [
        "Grav Lift",
        [
            ["SLIDER", ["Beam radius (m)", "Anyone standing this close to the middle is taken."], [0.5, 6, 2, 1]],
            ["SLIDER", ["Lift time (s)", "How long they float before arriving."], [0.5, 10, 3, 1]],
            ["CHECKBOX", ["Carries vehicles too", "Ground vehicles driven into the beam are lifted as well."], false],
            ["CHECKBOX", ["Players can use it", "Off: the lift ignores players (AI still use it). Switch it later with Grav Lift: Toggle State."], false],
            ["CHECKBOX", ["Beam", "The see-through purple tube with rings of light flowing along it, and heat shimmer (a purple haze for players without the mod)."], true],
            ["CHECKBOX", ["Sparks", "Sparks moving along the beam. Good over a beam prop of your own."], true],
            ["CHECKBOX", ["Lights", "Purple light around the beam."], true],
            ["CHECKBOX", ["Hum", "Sound of the beam (players with the mod only)."], true],
            ["SLIDER", ["Beam height (m)", "How tall the effects are. 0 = up to the exit (150 m at most)."], [0, 150, 0, 0]]
        ],
        {
            params ["_values", "_pad"];
            _values params ["_radius", "_time", "_vehicles", "_players", "_haze", "_sparks", "_lights", "_hum", "_height"];
            EGVAR(zeus,pick) = [[], {
                params ["", "_exit", "_args"];
                _args params ["_pad", "_radius", "_time", "_vehicles", "_fx", "_height", "_players"];
                private _dir = (getPosASL curatorCamera) getDir _exit;
                [QGVAR(create), [_pad, _exit, _dir, _radius, _time, _vehicles, _fx, _height, _players]] call CBA_fnc_serverEvent;
            }, [_pad, _radius, _time, _vehicles, [_haze, _sparks, _lights, _hum], _height, _players]];
            [objNull, "Now left-click where people come out (right-click to cancel)"] call BIS_fnc_showCuratorFeedbackMessage;
        },
        {},
        _pad
    ] call zen_dialog_fnc_create;
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Grav Lift on / off", {
    params ["_position"];
    [QGVAR(toggleNear), [[_position, 0] call EFUNC(zeus,clickPos)]] call CBA_fnc_serverEvent;
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Remove Grav Lift", {
    params ["_position"];
    [QGVAR(removeNear), [[_position, 0] call EFUNC(zeus,clickPos)]] call CBA_fnc_serverEvent;
}, ICON] call zen_custom_modules_fnc_register;

// The lift nearest a spot, from what the server shares (-1 if none within 20 m)
GVAR(fnc_nearestInfo) = {
    params ["_pos"];
    private _best = -1;
    private _bd = 20;
    {
        _x params ["_id", "_pad", "_exit"];
        private _d = (_pad distance _pos) min (_exit distance _pos);
        if (_d < _bd) then {_bd = _d; _best = _id};
    } forEach (missionNamespace getVariable [QGVAR(info), []]);
    _best
};

[CATEGORY, "Grav Lift: Toggle State (players)", {
    params ["_position"];
    private _id = [[_position, 0] call EFUNC(zeus,clickPos)] call GVAR(fnc_nearestInfo);
    if (_id < 0) exitWith {[objNull, "Place this on a grav lift (its beam or its exit)"] call BIS_fnc_showCuratorFeedbackMessage};
    [QGVAR(togglePlayers), [_id]] call CBA_fnc_serverEvent;
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Grav Lift: Toggle State (AI)", {
    params ["_position"];
    private _id = [[_position, 0] call EFUNC(zeus,clickPos)] call GVAR(fnc_nearestInfo);
    if (_id < 0) exitWith {[objNull, "Place this on a grav lift (its beam or its exit)"] call BIS_fnc_showCuratorFeedbackMessage};
    [QGVAR(toggleAI), [_id]] call CBA_fnc_serverEvent;
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Grav Lift: Send down Reinforcements", {
    params ["_position"];
    private _id = [[_position, 0] call EFUNC(zeus,clickPos)] call GVAR(fnc_nearestInfo);
    if (_id < 0) exitWith {[objNull, "Place this on a grav lift (its beam or its exit)"] call BIS_fnc_showCuratorFeedbackMessage};
    [_id] call FUNC(reinforceDialog);
}, ICON] call zen_custom_modules_fnc_register;

// In the Zeus view: a label on each lift saying whether players can use it
addMissionEventHandler ["Draw3D", {
    if (isNull findDisplay 312) exitWith {};
    {
        _x params ["_id", "_pad", "_exit", "_on", "_players", "", "", ["_ai", true]];
        private _at = ASLToAGL (_pad vectorAdd [0, 0, 2.2]);
        if ((positionCameraToWorld [0, 0, 0]) distance _at > 300) then {continue};
        drawIcon3D ["\a3\ui_f\data\igui\cfg\simpletasks\types\upload_ca.paa", [[0.75, 0.45, 1, 1], [0.5, 0.5, 0.5, 1]] select !_on, _at, 0.8, 0.8, 0,
            format ["Grav lift%1: players %2, AI %3", ["", " (off)"] select !_on, ["no", "yes"] select _players, ["no", "yes"] select _ai], 2, 0.035, "PuristaMedium"];
    } forEach (missionNamespace getVariable [QGVAR(info), []]);
}];

// Right-click near a lift in Zeus: Grav lift menu
private _fnc_lift = {[[_position] call EFUNC(zeus,clickPos)] call GVAR(fnc_nearestInfo)};
private _fnc_info = {
    private _id = call _fnc_lift;
    (missionNamespace getVariable [QGVAR(info), []]) param [(missionNamespace getVariable [QGVAR(info), []]) findIf {(_x select 0) == _id}, []]
};
GVAR(ctxLift) = _fnc_lift;
GVAR(ctxInfo) = _fnc_info;
[
    [QGVAR(ctx), "Grav lift", ICON, {}, {(call GVAR(ctxLift)) >= 0}] call zen_context_menu_fnc_createAction,
    [], 53
] call zen_context_menu_fnc_addAction;
{
    _x params ["_name", "_label", "_code", "_cond"];
    [
        [_name, _label, "", _code, _cond] call zen_context_menu_fnc_createAction,
        [QGVAR(ctx)], 100 - _forEachIndex
    ] call zen_context_menu_fnc_addAction;
} forEach [
    [QGVAR(ctxReinforce), "Send down Reinforcements...", {[call GVAR(ctxLift)] call FUNC(reinforceDialog)}, {true}],
    [QGVAR(ctxAllow), "Let players use it", {[QGVAR(togglePlayers), [call GVAR(ctxLift)]] call CBA_fnc_serverEvent}, {!((call GVAR(ctxInfo)) param [4, true])}],
    [QGVAR(ctxBlock), "Stop players using it", {[QGVAR(togglePlayers), [call GVAR(ctxLift)]] call CBA_fnc_serverEvent}, {(call GVAR(ctxInfo)) param [4, false]}],
    [QGVAR(ctxAllowAI), "Let AI use it", {[QGVAR(toggleAI), [call GVAR(ctxLift)]] call CBA_fnc_serverEvent}, {!((call GVAR(ctxInfo)) param [7, true])}],
    [QGVAR(ctxBlockAI), "Stop AI using it", {[QGVAR(toggleAI), [call GVAR(ctxLift)]] call CBA_fnc_serverEvent}, {(call GVAR(ctxInfo)) param [7, false]}],
    [QGVAR(ctxOnOff), "Switch on / off", {[QGVAR(toggleNear), [[_position] call EFUNC(zeus,clickPos)]] call CBA_fnc_serverEvent}, {true}],
    [QGVAR(ctxRemove), "Remove", {[QGVAR(removeNear), [[_position] call EFUNC(zeus,clickPos)]] call CBA_fnc_serverEvent}, {true}]
];
