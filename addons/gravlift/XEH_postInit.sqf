#include "script_component.hpp"

if (isServer) then {
    // A Zeus makes a lift: [pad ASL, exit ASL, facing at the exit, radius, lift time, vehicles, effects, beam height]
    [QGVAR(create), {
        params ["_pad", "_exit", ["_dir", 0], ["_radius", 2], ["_time", 3], ["_vehicles", false], ["_fx", [true, true, true, true]], ["_height", 0]];
        if ((_pad distance _exit) < 2) exitWith {["Grav lift: the exit is too close to the beam"] call EFUNC(main,feedback)};
        [_pad, _exit, _dir, _radius, _time, _vehicles, true, objNull, _fx, _height] call FUNC(add);
        [format ["Grav lift made (%1)", ["going down", "going up"] select ((_exit select 2) > (_pad select 2))]] call EFUNC(main,feedback);
    }] call CBA_fnc_addEventHandler;
    // A Zeus removes the lift nearest a spot (its beam or its exit)
    [QGVAR(removeNear), {
        params ["_pos"];
        private _id = [_pos] call FUNC(nearest);
        if (_id < 0) exitWith {["Grav lift: none within 15 m"] call EFUNC(main,feedback)};
        private _owner = (GVAR(lifts) get _id) get "owner";
        [_id] call FUNC(remove);
        // An editor-placed module would bring it back nowhere, but delete it so it's gone for good
        if (!isNull _owner) then {deleteVehicle _owner};
        ["Grav lift removed"] call EFUNC(main,feedback);
    }] call CBA_fnc_addEventHandler;
    // A Zeus switches the lift nearest a spot on or off
    [QGVAR(toggleNear), {
        params ["_pos"];
        private _id = [_pos] call FUNC(nearest);
        if (_id < 0) exitWith {["Grav lift: none within 15 m"] call EFUNC(main,feedback)};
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
            ["CHECKBOX", ["Haze", "The purple column."], true],
            ["CHECKBOX", ["Sparks", "Sparks moving along the beam. Good over a beam prop of your own."], true],
            ["CHECKBOX", ["Lights", "Purple light around the beam."], true],
            ["CHECKBOX", ["Hum", "Sound of the beam (players with the mod only)."], true],
            ["SLIDER", ["Beam height (m)", "How tall the effects are. 0 = up to the exit."], [0, 30, 0, 1]]
        ],
        {
            params ["_values", "_pad"];
            _values params ["_radius", "_time", "_vehicles", "_haze", "_sparks", "_lights", "_hum", "_height"];
            EGVAR(zeus,pick) = [[], {
                params ["", "_exit", "_args"];
                _args params ["_pad", "_radius", "_time", "_vehicles", "_fx", "_height"];
                private _dir = (getPosASL curatorCamera) getDir _exit;
                [QGVAR(create), [_pad, _exit, _dir, _radius, _time, _vehicles, _fx, _height]] call CBA_fnc_serverEvent;
            }, [_pad, _radius, _time, _vehicles, [_haze, _sparks, _lights, _hum], _height]];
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
