/*
 * Author: TrueNavMesh
 * Every player's machine: makes (or takes away) a grav lift's beam. Sent along by the
 * server, so it uses nothing else from the mod, and players without the mod still get
 * the particles and lights.
 *
 * The look, bottom to top:
 *  - Beam: a see-through glowing purple tube (the mod's own model, in stacked pieces that
 *    turn slowly together so the streaks line up with no seams), bright rings of light
 *    flowing along it, and heat shimmer inside. Without the mod (or with the "Solid grav
 *    lift beam" setting off) a purple haze column stands in for the tube.
 *  - Sparks: Halo-style glowing specks drifting along the beam.
 *  - Lights: purple light at the floor and up the beam.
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
private _rings = [];   // [object, base ASL, height, phase, rising]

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
            // Rings of light flowing along it, about one every 2.5 m
            private _n = 2 max (round (_height / 2.5)) min 24;
            for "_k" from 0 to (_n - 1) do {
                private _ring = createSimpleObject ["\z\sai\addons\gravlift\data\ring.p3d", _base, true];
                _ring setObjectScale (_r * 1.15);
                _objs pushBack _ring;
                _rings pushBack [_ring, _base, _height, _k / _n, _rising];
            };
        } else {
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
        // Heat shimmer inside the beam
        private _shim = "#particlesource" createVehicleLocal ASLToAGL _from;
        _shim setPosASL _from;
        _shim setParticleParams [
            ["\A3\data_f\ParticleEffects\Universal\Refract", 1, 0, 1], "", "Billboard", 1, _life,
            [0, 0, 0], [0, 0, _v * 0.8], 0, 10, 7.9, 0, [_r * 0.9, _r * 1.2],
            [[1, 1, 1, 0], [1, 1, 1, 0.12], [1, 1, 1, 0]],
            [1], 0, 0, "", "", _shim, 0, false, -1
        ];
        _shim setParticleRandom [0.3, [_r * 0.35, _r * 0.35, 0.2], [0.05, 0.05, 0.2], 0, 0.2, [0, 0, 0, 0], 0, 0];
        _shim setDropInterval (0.12 max (_life / 100));
        _objs pushBack _shim;
    };

    if (_doSparks) then {
        // Halo-style specks: bright, small, wobbling a little as they drift along the beam
        private _sparks = "#particlesource" createVehicleLocal ASLToAGL _from;
        _sparks setPosASL _from;
        _sparks setParticleParams [
            ["\A3\data_f\kouleSvetlo", 1, 0, 1], "", "Billboard", 1, _life,
            [0, 0, 0], [0, 0, _v * 1.15], 0, 10, 7.9, 0, [0.07, 0.11, 0.05],
            [[0.75, 0.55, 1, 0], [0.8, 0.6, 1, 1], [0.6, 0.35, 1, 0.9], [0.5, 0.2, 1, 0]],
            [1], 0.35, 0.25, "", "", _sparks, 0, false, -1, [[90, 60, 140, 0]]
        ];
        _sparks setParticleRandom [0.4, [_r * 0.85, _r * 0.85, 0.3], [0.1, 0.1, 0.5], 0, 0.04, [0, 0, 0, 0], 0, 0];
        _sparks setDropInterval ((0.035 / (_r max 0.5)) max (_life / 600));
        _objs pushBack _sparks;
    };

    if (_doLights) then {
        // At the floor, and every 25 m up (just one more up the beam when it's short)
        private _at = [0.5];
        if (_height > 5 && {_height <= 30}) then {_at pushBack (_height * 0.6)};
        if (_height > 30) then {for "_z" from 25 to (_height - 5) step 25 do {_at pushBack _z}};
        {
            private _l = "#lightpoint" createVehicleLocal [0, 0, 0];
            _l setPosASL (_base vectorAdd [0, 0, _x]);
            _l setLightColor [0.6, 0.25, 1];
            _l setLightAmbient [0.3, 0.1, 0.55];
            _l setLightBrightness 0.9;
            _l setLightDayLight true;
            _objs pushBack _l;
        } forEach _at;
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

// Motion: tube pieces turn, rings flow along the beam (and grow in and out at the ends).
private _pfh = -1;
if (_tubes isNotEqualTo [] || {_rings isNotEqualTo []}) then {
    _pfh = [{
        params ["_args"];
        _args params ["_tubes", "_rings", "_r"];
        private _t = diag_tickTime;
        // Far away: not worth moving
        if (((_tubes param [0, _rings param [0, []]]) param [0, objNull]) distance positionCameraToWorld [0, 0, 0] > 600) exitWith {};
        {
            _x params ["_o", "_c", "_w"];
            _o setDir ((_t * _w) % 360);
            _o setObjectScale _r; // (turning resets the scale)
        } forEach _tubes;
        {
            _x params ["_o", "_base", "_h", "_ph", "_rising"];
            private _k = ((_t * 2.2 / _h) + _ph) % 1;
            if (!_rising) then {_k = 1 - _k};
            private _edge = ((_k min (1 - _k)) / 0.12) min 1;
            // Always a little outside the tube, so the two never cut through each other
            _o setObjectScale ((_r * (1.08 + 0.1 * _edge)) max 0.05);
            _o setPosASL (_base vectorAdd [0, 0, _h * _k]);
        } forEach _rings;
    }, 0, [_tubes, _rings, _radius]] call CBA_fnc_addPerFrameHandler;
};
diag_log format ["[TrueNavMesh] Grav lift %1 beam: %2 m tall, %3, tube pieces %4 (%5 failed), rings %6, mod %7",
    _id, round _tall, ["going down", "going up"] select _up, count _tubes, {isNull (_x select 0)} count _tubes, count _rings, _mod];
_all set [_id, [_objs, _pfh]];
