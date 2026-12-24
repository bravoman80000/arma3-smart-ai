/*
 * Author: TrueNavMesh
 * Every player's machine: makes (or takes away) a grav lift's beam. Sent along by the
 * server, so it uses nothing else from the mod, and players without the mod still get
 * the particles and lights.
 *
 * The look, bottom to top:
 *  - Beam: a see-through glowing purple tube (the mod's own model, in stacked pieces that
 *    turn slowly together), with a faint purple glow pooling at its bottom. Without the
 *    mod (or with the "Solid grav lift beam" setting off) a purple haze column stands in
 *    for the tube. Going for Halo CE's lifts: a soft column, nothing busy.
 *  - Sparks: Halo CE's lift "rain", thin bright streaks rushing along the beam (glowing
 *    specks without the mod).
 *  - Lights: purple light at the floor and part way up (kept few: lights are costly).
 *  - Hum (mod only).
 * Going up, everything flows up from the pad. Going down, a short column marks the pad
 * and the beam flows down onto the exit.
 *
 * Arguments:
 * 0: Lift id <NUMBER>
 * 1: [pad ASL, exit ASL, radius, [beam, sparks, lights, hum] shown, beam height (0 = up
 *    to the exit, 150 m at most)], or [] to take it away <ARRAY>
 */
params ["_id", "_data"];
if (!hasInterface) exitWith {};

private _all = missionNamespace getVariable ["sai_gravlift_beams", createHashMap];
missionNamespace setVariable ["sai_gravlift_beams", _all];
(_all getOrDefault [_id, [[], -1]]) params ["_old", "_oldPfh"];
{deleteVehicle _x} forEach _old;
if (_oldPfh >= 0) then {[_oldPfh] call CBA_fnc_removePerFrameHandler};
_all deleteAt _id;
if (_data isEqualTo []) exitWith {};
_data params ["_pad", "_exit", "_radius", ["_fx", [true, true, true, true]], ["_tall", 0]];
_fx params [["_doBeam", true], ["_doSparks", true], ["_doLights", true], ["_doHum", true]];

private _up = (_exit select 2) > (_pad select 2);
private _objs = [];
if (_tall <= 0) then {_tall = (abs ((_exit select 2) - (_pad select 2))) max 3};
_tall = _tall min 150;
private _mod = isClass (configFile >> "CfgPatches" >> "sai_gravlift");
private _solid = _mod && {missionNamespace getVariable ["sai_gravlift_solidBeam", true]};
private _tubes = [];   // [object, centre ASL, turn speed (deg/s)]

// One column: _height tall from _base, flowing up (or down from the top).
private _fnc_column = {
    params ["_base", "_height", "_rising", "_r"];
    private _speed = 2.2;
    private _life = (_height / _speed) max 0.6;
    private _from = [_base, _base vectorAdd [0, 0, _height]] select !_rising;
    private _v = [_speed, -_speed] select !_rising;

    if (_doBeam) then {
        if (_solid) then {
            // As few tube pieces as possible (each is its own see-through object, and where
            // two meet the game can draw them in the wrong order). The models are 1 m
            // across and 2, 8, 32 or 128 m tall at scale 1.
            private _z = 0;
            while {_z < _height - 0.05} do {
                private _left = _height - _z;
                private _h = 2;
                {if (_x * _r <= _left + 0.01) exitWith {_h = _x}} forEach [128, 32, 8];
                private _c = _base vectorAdd [0, 0, _z + _h * _r / 2];
                private _t = createSimpleObject [format ["\z\sai\addons\gravlift\data\tube%1.p3d", ["", _h] select (_h > 2)], _c, true];
                _t setObjectScale _r;
                _objs pushBack _t;
                _tubes pushBack [_t, _c, 12];
                _z = _z + _h * _r;
            };
        } else {
            // No mod (or the setting off): a soft haze column stands in for the tube
            private _haze = "#particlesource" createVehicleLocal ASLToAGL _from;
            _haze setPosASL _from;
            _haze setParticleParams [
                ["\A3\data_f\ParticleEffects\Universal\Universal", 16, 12, 8, 0], "", "Billboard", 1, _life,
                [0, 0, 0], [0, 0, _v], 0, 10, 7.9, 0, [_r * 1.1, _r * 1.4],
                [[0.55, 0.2, 1, 0], [0.55, 0.2, 1, 0.16], [0.55, 0.2, 1, 0.12], [0.55, 0.2, 1, 0]],
                [1], 0, 0, "", "", _haze, 0, false, -1, [[30, 10, 60, 0]]
            ];
            _haze setParticleRandom [0.3, [_r * 0.4, _r * 0.4, 0.2], [0.05, 0.05, 0.2], 0, 0.3, [0, 0, 0, 0.03], 0, 0];
            _haze setDropInterval (0.05 max (_life / 150));
            _objs pushBack _haze;
        };
        // A faint purple glow pooling at the bottom of the beam (brightest where it starts,
        // like Halo CE's lifts). Few, slow, soft puffs: cheap to draw.
        private _glow = "#particlesource" createVehicleLocal ASLToAGL _base;
        _glow setPosASL _base;
        _glow setParticleParams [
            ["\A3\data_f\ParticleEffects\Universal\Universal", 16, 12, 8, 0], "", "Billboard", 1, 4,
            [0, 0, 0.3], [0, 0, 0.9], 0, 10, 7.9, 0, [_r * 1.2, _r * 1.6],
            [[0.6, 0.25, 1, 0], [0.6, 0.25, 1, 0.07], [0.6, 0.25, 1, 0]],
            [1], 0, 0, "", "", _glow, 0, false, -1, [[20, 8, 45, 0]]
        ];
        _glow setParticleRandom [1, [_r * 0.4, _r * 0.4, 0.2], [0.05, 0.05, 0.2], 0, 0.2, [0, 0, 0, 0.02], 0, 0];
        _glow setDropInterval 0.25;
        _objs pushBack _glow;
    };

    if (_doSparks) then {
        // Halo CE's lift "rain": thin bright streaks rushing along the beam (the mod's own
        // streak model), or glowing specks without the mod.
        private _sparks = "#particlesource" createVehicleLocal ASLToAGL _from;
        _sparks setPosASL _from;
        private _fast = _v * 2.4;
        private _sLife = (_height / (abs _fast)) max 0.6;
        if (_mod) then {
            _sparks setParticleParams [
                ["\z\sai\addons\gravlift\data\streak.p3d", 1, 0, 1], "", "SpaceObject", 1, _sLife,
                [0, 0, 0], [0, 0, _fast], 0, 10, 7.9, 0, [1, 1.3, 0.8],
                [[1, 1, 1, 0], [1, 1, 1, 0.9], [1, 1, 1, 0.7], [1, 1, 1, 0]],
                [1], 0, 0, "", "", _sparks, 0, false, -1
            ];
            _sparks setParticleRandom [0.2, [_r * 0.85, _r * 0.85, 0.5], [0, 0, 0.8], 0, 0.3, [0, 0, 0, 0], 0, 0];
        } else {
            _sparks setParticleParams [
                ["\A3\data_f\kouleSvetlo", 1, 0, 1], "", "Billboard", 1, _sLife,
                [0, 0, 0], [0, 0, _fast], 0, 10, 7.9, 0, [0.07, 0.11, 0.05],
                [[0.75, 0.55, 1, 0], [0.8, 0.6, 1, 1], [0.6, 0.35, 1, 0.9], [0.5, 0.2, 1, 0]],
                [1], 0, 0, "", "", _sparks, 0, false, -1, [[90, 60, 140, 0]]
            ];
            _sparks setParticleRandom [0.2, [_r * 0.85, _r * 0.85, 0.3], [0.05, 0.05, 0.8], 0, 0.04, [0, 0, 0, 0], 0, 0];
        };
        // About 250 at once at most, whatever the beam's size
        _sparks setDropInterval ((0.03 / (_r max 0.5)) max (_sLife / 250));
        _objs pushBack _sparks;
    };

    if (_doLights) then {
        // Lights are costly in a fight (every one lights every man and muzzle flash near
        // it): one at the floor, one part way up.
        {
            private _l = "#lightpoint" createVehicleLocal [0, 0, 0];
            _l setPosASL (_base vectorAdd [0, 0, _x]);
            _l setLightColor [0.6, 0.25, 1];
            _l setLightAmbient [0.3, 0.1, 0.55];
            _l setLightBrightness 0.9;
            _l setLightDayLight true;
            _objs pushBack _l;
        } forEach ([[0.5], [0.5, (_height * 0.5) min 20]] select (_height > 5));
    };
};

if (_up) then {
    [_pad, _tall, true, _radius] call _fnc_column;
} else {
    [_pad, (2 * _radius) max 1.5, true, _radius * 0.8] call _fnc_column;
    [_exit, _tall, false, _radius] call _fnc_column;
};

if (_doHum && {_mod}) then {
    _objs pushBack (createSoundSourceLocal ["sai_gravlift_hum", ASLToAGL _pad, [], 0]);
    if (!_up) then {_objs pushBack (createSoundSourceLocal ["sai_gravlift_hum", ASLToAGL _exit, [], 0])};
};

// Motion: the tube pieces turn slowly together.
private _pfh = -1;
if (_tubes isNotEqualTo []) then {
    _pfh = [{
        params ["_args"];
        _args params ["_tubes", "_r"];
        // Far away: not worth moving
        if (((_tubes select 0) select 0) distance positionCameraToWorld [0, 0, 0] > 600) exitWith {};
        private _t = diag_tickTime;
        {
            _x params ["_o", "_c", "_w"];
            _o setDir ((_t * _w) % 360);
            _o setObjectScale _r; // (turning resets the scale)
        } forEach _tubes;
    }, 0.05, [_tubes, _radius]] call CBA_fnc_addPerFrameHandler;
};
diag_log format ["[TrueNavMesh] Grav lift %1 beam: %2 m tall, %3, tube pieces %4 (%5 failed), mod %6",
    _id, round _tall, ["going down", "going up"] select _up, count _tubes, {isNull (_x select 0)} count _tubes, _mod];
_all set [_id, [_objs, _pfh]];
