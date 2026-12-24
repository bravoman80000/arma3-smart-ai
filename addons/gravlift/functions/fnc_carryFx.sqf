/*
 * Author: TrueNavMesh
 * Every player's machine: a purple glow on someone a grav lift carries, and a whoosh
 * (the whoosh only with the mod loaded). Sent along by the server, so it uses nothing
 * else from the mod.
 *
 * Arguments:
 * 0: Man or vehicle <OBJECT>
 * 1: Lift time (s) <NUMBER>
 * 2: Going up <BOOL>
 */
params ["_e", "_time", "_up"];
if (!hasInterface || {isNull _e}) exitWith {};

private _light = "#lightpoint" createVehicleLocal [0, 0, 0];
_light setLightColor [0.65, 0.3, 1];
_light setLightAmbient [0.35, 0.12, 0.6];
_light setLightBrightness 0.6;
_light setLightDayLight true;
_light attachTo [_e, [0, 0, 1]];
if (isClass (configFile >> "CfgSounds" >> "sai_gravlift_whoosh")) then {
    _e say3D ["sai_gravlift_whoosh", 120, [0.9, 1.1] select _up];
};
[{deleteVehicle _this}, _light, ([0.8, _time] select _up) + 2] call CBA_fnc_waitAndExecute;
