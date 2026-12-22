/*
 * Author: TrueNavMesh
 * Every player's machine: makes (or takes away) a grav lift's beam: a column of glowing
 * purple haze and sparks, a purple light, and a hum (the hum only with the mod loaded).
 * Going up, the beam rises from the pad. Going down, a small glow marks the pad and the
 * beam comes down onto the exit. Sent along by the server, so it uses nothing else from
 * the mod.
 *
 * Arguments:
 * 0: Lift id <NUMBER>
 * 1: [pad ASL, exit ASL, radius, [haze, sparks, lights, hum] shown, beam height (0 = up to
 *    the exit, 30 m at most)], or [] to take it away <ARRAY>
 */
params ["_id", "_data"];
if (!hasInterface) exitWith {};

private _all = missionNamespace getVariable ["sai_gravlift_beams", createHashMap];
missionNamespace setVariable ["sai_gravlift_beams", _all];
{deleteVehicle _x} forEach (_all getOrDefault [_id, []]);
_all deleteAt _id;
if (_data isEqualTo []) exitWith {};
_data params ["_pad", "_exit", "_radius", ["_fx", [true, true, true, true]], ["_tall", 0]];
_fx params [["_doHaze", true], ["_doSparks", true], ["_doLights", true], ["_doHum", true]];

private _up = (_exit select 2) > (_pad select 2);
private _objs = [];
if (_tall <= 0) then {_tall = (abs ((_exit select 2) - (_pad select 2))) max 3};
_tall = _tall min 30;

// A column of haze and sparks from _base, _height tall, moving up (or down from the top).
private _fnc_column = {
    params ["_base", "_height", "_rising", "_r"];
    private _speed = 2.2;
    private _life = (_height / _speed) max 0.6;
    private _from = [_base, _base vectorAdd [0, 0, _height]] select !_rising;
    private _v = [_speed, -_speed] select !_rising;

    if (_doHaze) then {
        private _haze = "#particlesource" createVehicleLocal ASLToAGL _from;
        _haze setPosASL _from;
        _haze setParticleParams [
            ["\A3\data_f\ParticleEffects\Universal\Universal", 16, 12, 8, 0], "", "Billboard", 1, _life,
            [0, 0, 0], [0, 0, _v], 0, 10, 7.9, 0, [_r * 1.1, _r * 1.4],
            [[0.55, 0.2, 1, 0], [0.55, 0.2, 1, 0.14], [0.55, 0.2, 1, 0.1], [0.55, 0.2, 1, 0]],
            [1], 0, 0, "", "", _haze, 0, false, 0, [[0.45, 0.15, 0.9, 0.5]]
        ];
        _haze setParticleRandom [0.3, [_r * 0.4, _r * 0.4, 0.2], [0.05, 0.05, 0.2], 0, 0.3, [0, 0, 0, 0.03], 0, 0];
        _haze setDropInterval 0.06;
        _objs pushBack _haze;
    };

    if (_doSparks) then {
        private _sparks = "#particlesource" createVehicleLocal ASLToAGL _from;
        _sparks setPosASL _from;
        _sparks setParticleParams [
            ["\A3\data_f\kouleSvetlo", 1, 0, 1], "", "Billboard", 1, _life,
            [0, 0, 0], [0, 0, _v * 1.2], 0, 10, 7.9, 0, [0.09, 0.06],
            [[0.85, 0.55, 1, 1], [0.6, 0.3, 1, 0.8], [0.5, 0.2, 1, 0]],
            [1], 0.4, 0.15, "", "", _sparks, 0, false, 0, [[1, 0.6, 1, 1]]
        ];
        _sparks setParticleRandom [0.3, [_r * 0.8, _r * 0.8, 0.3], [0.1, 0.1, 0.4], 0, 0.04, [0, 0, 0, 0], 0, 0];
        _sparks setDropInterval 0.025;
        _objs pushBack _sparks;
    };

    if (_doLights) then {{
        private _l = "#lightpoint" createVehicleLocal [0, 0, 0];
        _l setPosASL (_base vectorAdd [0, 0, _x]);
        _l setLightColor [0.6, 0.25, 1];
        _l setLightAmbient [0.3, 0.1, 0.55];
        _l setLightBrightness 0.9;
        _l setLightDayLight true;
        _objs pushBack _l;
    } forEach ([[0.5], [0.5, _height * 0.6]] select (_height > 5))};
};

if (_up) then {
    [_pad, _tall, true, _radius] call _fnc_column;
} else {
    [_pad, 1.2, true, _radius * 0.8] call _fnc_column;
    [_exit, _tall, false, _radius] call _fnc_column;
};

if (_doHum && {isClass (configFile >> "CfgVehicles" >> "sai_gravlift_hum")}) then {
    _objs pushBack (createSoundSourceLocal ["sai_gravlift_hum", ASLToAGL _pad, [], 0]);
    if (!_up) then {_objs pushBack (createSoundSourceLocal ["sai_gravlift_hum", ASLToAGL _exit, [], 0])};
};
_all set [_id, _objs];
