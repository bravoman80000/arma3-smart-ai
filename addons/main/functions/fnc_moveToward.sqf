#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Walks a smart unit one frame toward a point in a straight line.
 *
 * Animation method: the engine's own walking is off; the unit plays a walk loop and is
 * turned toward the point each frame, so he goes exactly where the route says, indoors too.
 * Engine direct (open floor, the setting, or skeletons without an animation set): the
 * game walks the leg in a straight line with no path planning of its own.
 * Engine path (long trips): the game's own pathfinding takes him there.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Point ASL <ARRAY>
 * 3: Pace "WALK" or "RUN" <STRING>
 * 4: Frame time <NUMBER>
 * 5: How: 0 scripted, 1 game walks straight, 2 game's pathfinding <NUMBER> (default: 0)
 * 6: With the game's pathfinding, close enough at (m) <NUMBER> (default: 15)
 *
 * Return Value:
 * 0 moving, 1 arrived, 2 stuck <NUMBER>
 */
params ["_unit", "_u", "_target", "_pace", "_dt", ["_how", 0], ["_arrive", 15]];
// The game couldn't walk this leg straight (snagged on a frame): TrueNavMesh steers it instead.
if (_how == 1 && {(_u getOrDefault ["scriptLeg", []]) isEqualTo _target}) then {_how = 0};

private _pos = getPosASL _unit;
private _d = _pos distance2D _target;
if (_how == 2 && {_d < _arrive} && {abs ((_target select 2) - (_pos select 2)) < 3}) exitWith {1};
if (_d < 0.55 && {abs ((_target select 2) - (_pos select 2)) < 1.6}) exitWith {1};

private _now = CBA_missionTime;
private _direct = _how > 0 || {([_unit, "STOP"] call FUNC(moveAnim)) == ""};

// Switching between scripted and game walking mid-move
if ((_u get "mode") == "MOVE" && {(_u getOrDefault ["direct", false]) != _direct || {(_u getOrDefault ["how", 0]) != _how}}) then {
    [_unit, _u] call FUNC(stand);
};

if ((_u get "mode") != "MOVE") then {
    _u set ["how", _how];
    _u set ["mode", "MOVE"];
    _u set ["direct", _direct];
    _u set ["bestD", _d];
    _u set ["progT", _now];
    _u set ["nudges", 0];
    _u set ["destPos", []];
    _unit doWatch objNull;
    if (_direct) then {
        _unit enableAI "PATH";
    } else {
        // (Pathing may be on from a cover move while he stood: the game mustn't walk him too.)
        _unit disableAI "PATH";
        _unit disableAI "ANIM";
    };
    // Coming out of a peek.
    if ((_u getOrDefault ["peek", []]) isNotEqualTo []) then {
        _u set ["peek", []];
        _u set ["nextPeek", _now + 3 + random 4];
        if (_direct) then {_unit enableAI "ANIM"};
    };
    _unit setVariable [QGVAR(coverAnchor), nil];
};

// Progress check
private _stuck = false;
if (_d < (_u get "bestD") - 0.25) then {
    _u set ["bestD", _d];
    _u set ["progT", _now];
} else {
    if (_now - (_u get "progT") > ([2.5, 8] select (_how == 2))) then {
        private _nudges = (_u get "nudges") + 1;
        _u set ["nudges", _nudges];
        _u set ["progT", _now];
        _u set ["bestD", _d];
        if (_how == 1) then {
            // Hand the leg to scripted steering rather than hopping about.
            _u set ["scriptLeg", _target];
        } else { if (_nudges > 2) then {
            _stuck = true;
        } else { if (_how != 2) then {
            // A small hop forward frees most snags on furniture and door frames.
            _unit setDir (_pos getDir _target);
            _unit setVelocityModelSpace [0, 2, 1.2];
        }; }; };
    };
};
if (_stuck) exitWith {2};

if (_direct) then {
    // (Some AI scripts, like Webknight's, keep giving their men move orders of their own:
    // the leg wins.)
    if ((_u get "destPos") isNotEqualTo _target || {_how == 1 && {_now > (_u getOrDefault ["destCheck", 0])} && {
        _u set ["destCheck", _now + 0.5];
        ((expectedDestination _unit) select 0) distance2D (ASLToAGL _target) > 1.5
    }}) then {
        _u set ["destPos", _target];
        _unit forceSpeed ([2, 4.5] select (_pace == "RUN"));
        if (_how == 2) then {
            _unit forceSpeed -1;
            _unit doMove ASLToAGL _target;
        } else {
            _unit setDestination [ASLToAGL _target, "LEADER DIRECT", true];
        };
    };
} else {
    // Two men walking into the same spot: step aside (scripted walking has no collision).
    if (_now > (_u getOrDefault ["nextShove", 0])) then {
        _u set ["nextShove", _now + 0.5];
        private _near = (_unit nearEntities [["CAManBase"], 0.6]) select {_x != _unit && {alive _x}};
        if (_near isNotEqualTo []) then {
            private _o = _near select 0;
            private _rel = (_unit getRelDir _o);
            _unit setVelocityModelSpace [[1.4, -1.4] select (_rel < 180), 0, 0.2];
        };
    };
    // Fell through something (or got shoved off a ledge): put him back where he last stood.
    private _vz = (velocity _unit) select 2;
    private _safe = _u getOrDefault ["safePos", []];
    if (_safe isNotEqualTo [] && {CBA_missionTime - (_unit getVariable [QGVAR(zeusMoved), -1e9]) > 3} && {!GVAR(parkourFalls) || {!(_u getOrDefault ["parkour", false])}} && {(_pos select 2) < (_safe select 2) - 2.5} && {(_target select 2) > (_pos select 2) + 1.5}) exitWith {
        _unit setVelocity [0, 0, 0];
        _unit setPosASL _safe;
        _unit setVariable [QGVAR(lastGood), _safe];
        _u set ["safePos", []];
        0
    };
    if (abs _vz < 1 && {_now > (_u getOrDefault ["safeT", 0])}) then {
        _u set ["safeT", _now + 0.5];
        _u set ["safePos", _pos];
    };
    private _cur = getDir _unit;
    // A wall right in front (scripted walking ignores walls): don't walk into it.
    private _fwd = [sin _cur, cos _cur, 0];
    if (_d > 0.6 && {
        ([_pos vectorAdd [0, 0, 0.9], (_pos vectorAdd [0, 0, 0.9]) vectorAdd (_fwd vectorMultiply 0.45), 1] call FUNC(rayHits)) isNotEqualTo []
    }) exitWith {
        private _diff = (((_pos getDir _target) - _cur + 540) % 360) - 180;
        _unit setDir (_cur + (_diff max (-GVAR(turnRate) * _dt) min (GVAR(turnRate) * _dt)));
        private _stop = [_unit, "STOP"] call FUNC(moveAnim);
        if ((_u getOrDefault ["anim", ""]) != _stop) then {_unit playMoveNow _stop; _u set ["anim", _stop]};
        0
    };
    private _diff = (((_pos getDir _target) - _cur + 540) % 360) - 180;
    private _step = GVAR(turnRate) * _dt;
    if (abs _diff > 1) then {_unit setDir (_cur + (_diff max -_step min _step))};
    // Turn on the spot first if the point is well off to the side.
    private _anim = [_unit, [_pace, "STOP"] select (abs _diff > 75)] call FUNC(moveAnim);
    // Ask once, and again only if the unit still isn't in it a second later (transitions take a moment).
    if ((_u getOrDefault ["anim", ""]) != _anim) then {
        _unit playMoveNow _anim;
        _u set ["anim", _anim];
        _u set ["animT", _now + 1];
        _u set ["animTries", 0];
    } else {
        if (animationState _unit != _anim && {_now > (_u getOrDefault ["animT", 0])}) then {
            // Still not in it a second later: the current pose has no way into it. Force it.
            private _tries = (_u getOrDefault ["animTries", 0]) + 1;
            _u set ["animTries", _tries];
            _u set ["animT", _now + 1];
            if (_tries >= 2) then {
                [_unit, _anim] remoteExec ["switchMove", 0];
            } else {
                _unit playMoveNow _anim;
            };
        };
    };
};
0
