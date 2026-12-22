/*
 * Author: TrueNavMesh
 * Carries a man (or vehicle) through a grav lift. Runs where he is local; the server
 * sends this code along, so it uses nothing from the mod (players needn't have it).
 *
 * He's attached to an invisible helper that the lift moves, so nothing fights the ride:
 * not the ground or the prop he stood on, not his animations, not other mods' physics.
 * Going up: he floats straight up from where he stood in the beam (as far as there's
 * headroom), the screen fades, and he's at the exit. A player can look around and
 * shoot on the way, and drift around inside the beam with the move keys (never through
 * walls, ledges or ceilings: a drift that would hit one, or leave him less headroom than
 * the ride needs, doesn't happen). Going down: he lifts off the pad, the screen fades, and he floats
 * down onto the exit.
 *
 * Arguments:
 * 0: Man or vehicle <OBJECT>
 * 1: Pad ASL <ARRAY>
 * 2: Exit ASL <ARRAY>
 * 3: Facing at the exit <NUMBER>
 * 4: Lift time (s) <NUMBER>
 * 5: Beam radius (m) <NUMBER>
 */
params ["_e", "_pad", "_exit", "_dir", "_time", ["_radius", 2]];
if (!local _e || {!alive _e}) exitWith {};

private _up = (_exit select 2) > (_pad select 2);
private _me = _e == vehicle player || {_e == player};
private _start = getPosASL _e;
// Free headroom above a point (stops short of ceilings and the ship's hull)
private _fnc_room = {
    params ["_p", "_max"];
    private _hits = lineIntersectsSurfaces [_p vectorAdd [0, 0, 1.9], _p vectorAdd [0, 0, _max + 2.5], _e, objNull, true, 1, "GEOM", "NONE"];
    if (_hits isEqualTo []) then {_max} else {(((_hits select 0) select 0) select 2) - (_p select 2) - 2.3 max 0 min _max}
};
private _floorZ = (_start select 2) max (_pad select 2);
private _base = [_start select 0, _start select 1, _floorZ];
// Going up: float as far up the beam as there is room (up to the exit's height)
private _maxRise = 150 min ((_exit select 2) - _floorZ - 1) max 0;
private _rise = if (_up) then {[_base, _maxRise] call _fnc_room} else {0.8};
private _drop = if (_up) then {0} else {[_exit, 6 min ((_pad select 2) - (_exit select 2))] call _fnc_room};
private _upTime = [0.7, _time max (_rise / 9)] select _up;
private _downTime = [0, (_time max 1) * (_drop / 6) max 0.6] select (!_up && {_drop > 0.3});
diag_log format ["[TrueNavMesh] Grav lift carries %1 %2: from ASL %3 to exit ASL %4, floats %5 m in %6 s", _e, ["down", "up"] select _up, _start apply {round _x}, _exit apply {round _x}, round _rise, round _upTime];
// TrueNavMesh's wall guard, fall guard and guiding leave him alone meanwhile.
_e setVariable ["sai_main_teleportUntil", CBA_missionTime + _upTime + _downTime + 3, true];

private _helper = "Land_HelipadEmpty_F" createVehicleLocal [0, 0, 0];
_helper setPosASL _start;
_helper setDir getDir _e;
_e attachTo [_helper, [0, 0, 0]];

private _pp = -1;
if (_me) then {
    _pp = ppEffectCreate ["ColorCorrections", 1501];
    _pp ppEffectEnable true;
    _pp ppEffectAdjust [1, 1, 0, [0.35, 0.1, 0.6, 0.25], [1, 0.85, 1.2, 1], [0.3, 0.3, 0.3, 0]];
    _pp ppEffectCommit 0.6;
};

[{
    params ["_args", "_handle"];
    _args params ["_e", "_helper", "_exit", "_dir", "_me", "_pp", "_start", "_base", "_rise", "_drop", "_upTime", "_downTime", "_t0", "_state", "_pad", "_r", "_tLast", "_fnc_room", "_maxRise"];
    private _dt = (diag_tickTime - _tLast) min 0.1;
    _args set [16, diag_tickTime];
    private _t = CBA_missionTime - _t0;
    private _fnc_end = {
        [_handle] call CBA_fnc_removePerFrameHandler;
        if (!isNull attachedTo _e) then {detach _e};
        deleteVehicle _helper;
        if (_pp >= 0) then {
            _pp ppEffectAdjust [1, 1, 0, [0, 0, 0, 0], [1, 1, 1, 1], [0.3, 0.3, 0.3, 0]];
            _pp ppEffectCommit 1;
            [{ppEffectDestroy _this}, _pp, 1.2] call CBA_fnc_waitAndExecute;
        };
        _e setVariable ["sai_main_teleportUntil", CBA_missionTime + 2, true];
    };
    if (!alive _e || {isNull _helper}) exitWith {call _fnc_end; if (_me) then {cutText ["", "BLACK IN", 0.5]}};

    if ((_state select 0) == 0) then {
        // In the beam: floating straight up from where he stood.
        private _k = (_t / _upTime) min 1;
        if (_me) then {
            // The move keys drift him around inside the beam (relative to where he faces).
            private _fwd = (inputAction "MoveForward") - (inputAction "MoveBack") min 1 max -1;
            private _side = (inputAction "TurnRight") - (inputAction "TurnLeft") min 1 max -1;
            if (_fwd != 0 || {_side != 0}) then {
                private _a = getDir _helper;
                private _step = 2.5 * _dt;
                private _xy = [
                    (_base select 0) + _step * (_fwd * sin _a + _side * cos _a),
                    (_base select 1) + _step * (_fwd * cos _a - _side * sin _a),
                    _base select 2
                ];
                // Stays inside the beam
                private _off = _xy vectorDiff [_pad select 0, _pad select 1, _base select 2];
                if (vectorMagnitude _off > _r) then {_xy = [_pad select 0, _pad select 1, _base select 2] vectorAdd (_off vectorMultiply (_r / vectorMagnitude _off))};
                // Not into walls, ledges or ceilings: blocked sideways at feet, waist or head,
                // or less headroom there than this ride needs, and he stays where he is.
                private _here = getPosASL _helper;
                private _there = [_xy select 0, _xy select 1, _here select 2];
                private _dirV = vectorNormalized (_there vectorDiff _here);
                private _blocked = [0.3, 1.0, 1.7] findIf {
                    lineIntersectsSurfaces [_here vectorAdd [0, 0, _x], _there vectorAdd [0, 0, _x] vectorAdd (_dirV vectorMultiply 0.35), _e, _helper, true, 1, "GEOM", "NONE"] isNotEqualTo []
                } != -1;
                if (!_blocked && {_rise > 0.5}) then {
                    _blocked = ([_xy, _maxRise] call _fnc_room) < _rise - 0.3;
                };
                if (!_blocked) then {
                    _base set [0, _xy select 0];
                    _base set [1, _xy select 1];
                };
            };
        };
        _helper setPosASL [_base select 0, _base select 1, (_base select 2) + 0.1 + _rise * (_k * _k * (3 - 2 * _k))];
        if (_me && {!(_state select 1)} && {_t > _upTime - 0.5}) then {
            _state set [1, true];
            cutText ["", "BLACK OUT", 0.45];
        };
        if (_k >= 1) then {
            // Through: at the exit (going down: above it, then float down)
            _helper setDir _dir;
            _helper setPosASL (_exit vectorAdd [0, 0, _drop + 0.05]);
            _e setDir 0; // (relative to the helper, which faces the exit's way)
            if (_me) then {cutText ["", "BLACK IN", 0.8]};
            _state set [0, 1];
            _args set [12, CBA_missionTime];
            if (_downTime <= 0) then {
                detach _e;
                _e setDir _dir;
                _e setPosASL (_exit vectorAdd [0, 0, 0.05]);
                _e setVelocity [0, 0, 0];
                diag_log format ["[TrueNavMesh] Grav lift put %1 at ASL %2", _e, (getPosASL _e) apply {round _x}];
                call _fnc_end;
            };
        };
    } else {
        private _k = (_t / _downTime) min 1;
        _helper setPosASL (_exit vectorAdd [0, 0, 0.05 + _drop * (1 - _k * _k * (3 - 2 * _k))]);
        if (_k >= 1) then {
            detach _e;
            _e setDir _dir;
            _e setPosASL (_exit vectorAdd [0, 0, 0.05]);
            _e setVelocity [0, 0, 0];
            diag_log format ["[TrueNavMesh] Grav lift put %1 at ASL %2", _e, (getPosASL _e) apply {round _x}];
            call _fnc_end;
        };
    };
}, 0, [_e, _helper, _exit, _dir, _me, _pp, _start, _base, _rise, _drop, _upTime, _downTime, CBA_missionTime, [0, false], _pad, _radius max 0.5, diag_tickTime, _fnc_room, _maxRise]] call CBA_fnc_addPerFrameHandler;
