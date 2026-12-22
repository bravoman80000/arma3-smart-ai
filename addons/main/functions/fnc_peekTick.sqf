#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Leaning around corners. AI can't use the player's lean keys, so the lean is the
 * side-peek (adjusted) stance.
 *  - Holding a spot with an enemy known close by: he leans out if there's a real edge
 *    right by him (leanSide), or first walks the last steps up to one.
 *  - While out he keeps turning toward the enemy and fires when his gun is on him. The
 *    game's own AI may do both by itself; if it doesn't, this does.
 *  - He comes back in when hit, when his time is up, when there's nothing to see, or when
 *    his gun won't come onto the enemy (then he fights in his normal stance).
 * Leans on the move start in walkPath (leanCorner) and are run from here too.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Holding a spot right now <BOOL>
 * 3: Frame time <NUMBER>
 *
 * Return Value:
 * Busy walking up to a corner (skip other movement) <BOOL>
 */
params ["_unit", "_u", "_still", "_dt"];

private _now = CBA_missionTime;
private _pk = _u getOrDefault ["peek", []];
if (_pk isNotEqualTo []) exitWith {
    _pk params ["_until", "_base", "_from", "_stepped", "_t", "_lean", "_info"];
    private _start = _info get "start";
    private _down = lifeState _unit == "INCAPACITATED" || {_unit getVariable ["ACE_isUnconscious", false]};
    private _why = switch (true) do {
        case (!alive _unit || {_down}): {"down"};
        case (_u getOrDefault ["leanHit", -1] > _start): {"hit"};
        case ((_u getOrDefault ["mode", ""]) != "STAND"): {"moving on"};
        case (_now >= _until): {"time's up"};
        case (!isNull _t && {!alive _t}): {"enemy down"};
        default {""};
    };
    // Aim and fire, ten times a second.
    if (_why == "" && {_now >= (_info get "nextAim")}) then {
        _info set ["nextAim", _now + 0.1];
        private _head = (((eyePos _unit) vectorDiff (getPosASL _unit)) vectorDiff (_info get "eye0")) vectorDotProduct (_info get "out");
        _info set ["head", (_info get "head") max _head];
        // Whoever he sees now goes first.
        private _seen = _u getOrDefault ["target", objNull];
        if (!isNull _seen && {alive _seen} && {_seen != _t}) then {
            // (Checking a corner and there he is: time to shoot him.)
            if (isNull _t) then {_pk set [0, _until max (_now + 2.5)]};
            _t = _seen;
            _pk set [4, _t];
        };
        if (isNull _t) exitWith {};
        private _eye = eyePos _unit;
        private _aim = aimPos _t;
        if (([_unit, "VIEW", _t] checkVisibility [_eye, _aim]) < 0.25) exitWith {
            if (_now - ((_info get "seenT") max (_start + 0.4)) > 1.2) then {_why = "nothing to see"};
        };
        if ((_info get "seenT") < 0) then {_info set ["firstSeen", _now]};
        _info set ["seenT", _now];
        // Turn with him: with his animation control off he may not turn by himself.
        private _turn = (((_unit getDir _t) - getDir _unit + 540) % 360) - 180;
        if (abs _turn > 8) then {_unit setDir (getDir _unit + (_turn max -12 min 12))};
        private _gun = _unit weaponDirection currentWeapon _unit;
        private _off = acos ((_gun vectorCos (_eye vectorFromTo _aim)) max -1 min 1);
        _info set ["bestOff", (_info get "bestOff") min _off];
        private _onIt = _off < 1.2 + atan (0.35 / ((_unit distance _t) max 1));
        if (!_onIt) then {_info set ["onT", -1]} else {
            if ((_info get "onT") < 0) then {_info set ["onT", _now]};
            // Gun on him for a moment and the AI isn't shooting by itself: fire for it.
            if (_now - ((_info get "onT") max (_info get "lastShot")) > (_info getOrDefault ["gap", 0.6])
                && {currentMuzzle _unit == currentWeapon _unit}
                && {isNil {_unit getVariable QGVAR(fireHeld)}}
                && {isNull ([_unit, _aim, 0.5] call FUNC(friendsOnLine))}
            ) then {
                _info set ["gap", 0.35 + random 0.4];
                _info set ["pushed", (_info get "pushed") + 1];
                _unit forceWeaponFire [currentMuzzle _unit, currentWeaponMode _unit];
            };
        };
        if ((_info get "bestOff") > 8 && {_now - (_info get "firstSeen") > 1.5} && {(_info get "shots") == 0}) then {_why = "gun won't come onto him"};
    };
    // Not in the pose (a move can be refused mid-transition): put him in it once, then
    // leave it. The way into the pose is an animation of its own, ending in its name.
    if (_why == "" && {_now > _start + 0.7} && {_now >= (_info getOrDefault ["nextPose", 0])}) then {
        _info set ["nextPose", _now + 0.4];
        private _was = toLowerANSI animationState _unit;
        if (_was find "hit" == 0) exitWith {_why = "hit"};
        if (_was != _lean && {(_was find _lean) < 1 || {_now > _start + 1.6}}) then {
            if ((_info get "forced") > 0) exitWith {_why = format ["pose won't hold, he's in %1", _was]};
            _info set ["forced", 1];
            _unit switchMove _lean;
            ["lean", ["%1: lean forced (he was in %2)", _unit, _was]] call FUNC(debugLog);
        };
    };
    if (_why == "") exitWith {false};

    // Back in.
    if (alive _unit) then {
        if (_why in ["time's up", "nothing to see", "enemy down"] && {_stepped} && {(getPosASL _unit) distance _from < 1.5}) then {_unit setPosASL _from};
        // (Hit or down: that animation plays on.)
        if !(_why in ["hit", "down", "moving on"]) then {_unit playMoveNow _base};
        // His own animation control back; pathing comes back with the next cover move.
        // (Scripted walking keeps it off itself.)
        if (_why != "moving on") then {_unit enableAI "ANIM"};
        _unit setVariable [QGVAR(coverCool), _now + 2];
    };
    _u set ["peek", []];
    _u set ["nextPeek", _now + ([3 + random 4, 12] select (_why == "gun won't come onto him"))];
    private _saw = (_info get "seenT") > 0;
    // What this lean really does, for the next one (a full one, not cut short).
    private _head = _info get "head";
    if (_now - _start > 1.4 && {_why in ["time's up", "nothing to see", "enemy down"]}) then {
        private _key = _info get "reachKey";
        private _was = GVAR(leanReach) getOrDefault [_key, _head];
        GVAR(leanReach) set [_key, ((_was + _head) / 2) max 0.1 min 0.8];
    };
    ["lean", ["%1 back in after %2 s (%3): %4, %5 shot(s) of which %6 made by us, head moved %7 m out", _unit, (_now - _start) toFixed 1, _why,
        if (_saw) then {format ["saw %1, gun at best %2 deg off", _t, (_info get "bestOff") toFixed 1]} else {"saw nobody"},
        _info get "shots", _info get "pushed", _head toFixed 2]] call FUNC(debugLog);
    {
        _x params ["_key", "_n"];
        GVAR(stats) set [_key, (GVAR(stats) getOrDefault [_key, 0]) + _n];
    } forEach [["leans", 1], ["leans-saw-enemy", parseNumber _saw], ["leans-fired", parseNumber ((_info get "shots") > 0)], ["lean-shots", _info get "shots"]];
    false
};

// ---------- Walking up to a corner ----------
private _edge = _u getOrDefault ["edge", []];
if (_edge isNotEqualTo []) exitWith {
    _edge params ["_to", "_end"];
    private _target = _u getOrDefault ["target", objNull];
    private _go = _still && {_now < _end} && {isNull _target} && {(_u getOrDefault ["mode", ""]) in ["STAND", "MOVE"]};
    if (_go && {([_unit, _u, _to, "WALK", _dt] call FUNC(moveToward)) == 0}) exitWith {true};
    _u set ["edge", []];
    [_unit, _u] call FUNC(stand);
    _u set ["nextPeek", _now + 0.4];
    false
};

if (!_still || {!GVAR(peeks)} || {_now < (_u getOrDefault ["nextPeek", 0])} || {(_u getOrDefault ["mode", ""]) != "STAND"} || {_u getOrDefault ["planning", false]} || {_now < (_u getOrDefault ["pauseUntil", 0])}) exitWith {false};
_u set ["nextPeek", _now + 1.5 + random 0.5];
if (!isNull objectParent _unit || {currentWeapon _unit == ""} || {currentWeapon _unit != primaryWeapon _unit}) exitWith {false};
// Still on the way to his own spot.
if ((_u getOrDefault ["path", []]) isNotEqualTo [] && {(_u getOrDefault ["fmode", ""]) == "SPREAD"}) exitWith {false};

private _t = _unit findNearestEnemy _unit;
if (isNull _t || {!alive _t} || {(_unit distance _t) > 60} || {(_unit knowsAbout _t) < 1}) exitWith {false};
private _eye = eyePos _unit;
private _aim = aimPos _t;
if (([_unit, "VIEW", _t] checkVisibility [_eye, _aim]) <= 0.3) then {
    // Out of sight: where he was last seen, if that's only seconds ago (an older spot isn't
    // worth leaning out for: he's gone).
    private _kp = [_unit, _t] call FUNC(knownPos);
    private _note = (_t getVariable [QGVAR(notes), createHashMap]) getOrDefault [str group _unit, []];
    if (time - (_note param [2, -1e9]) > 8) then {_kp = []};
    _aim = if (_kp isEqualTo []) then {[]} else {_kp vectorAdd [0, 0, 1.2]};
};
if (_aim isEqualTo []) exitWith {false};
private _lean = [_unit, _aim, _t] call FUNC(leanSide);
if (_lean isNotEqualTo []) exitWith {
    [_unit, _u, _lean, _aim, _t, 2.5 + random 1.5] call FUNC(leanOut);
    false
};

// No edge in reach of a lean, and he can't see him: one a few steps to the side? Then he
// walks up to it, stopping where his body is still behind it. (Not a leader with men: they'd
// all come along.)
if (_unit == leader group _unit && {({alive _x} count units group _unit) > 1}) exitWith {false};
if (_now < (_u getOrDefault ["nextEdge", 0]) || {([_unit, "VIEW", _t] checkVisibility [_eye, _aim]) > 0.3}) exitWith {false};
_u set ["nextEdge", _now + 5 + random 2];
if (([_eye, _eye vectorAdd ((_eye vectorFromTo _aim) vectorMultiply (3 min (_eye distance _aim))), 1] call FUNC(rayHits)) isEqualTo []) exitWith {false};
private _feet = getPosASL _unit;
private _dir = _eye getDir _aim;
private _across = [cos _dir, -sin _dir, 0];
private _to = [];
{
    private _off = _x;
    {
        private _s = _x * _off;
        if (_to isEqualTo [] && {([_unit, "VIEW", _t] checkVisibility [_eye vectorAdd (_across vectorMultiply _s), _aim]) > 0.3}) then {
            private _p = _feet vectorAdd (_across vectorMultiply (_s - _x * 0.1));
            private _floor = [_p vectorAdd [0, 0, 0.8], _p vectorAdd [0, 0, -0.8], 1] call FUNC(rayHits);
            if (_floor isEqualTo []) exitWith {};
            _p = (_floor select 0) select 0;
            if (((ASLToAGL _p) nearEntities ["CAManBase", 0.9]) findIf {_x != _unit && {alive _x}} == -1 && {[_feet, _p] call FUNC(canWalk)}) then {_to = _p};
        };
    } forEach [-1, 1];
} forEach [1.3, 1.8, 2.3, 2.8];
if (_to isEqualTo []) exitWith {false};
_u set ["edge", [_to, _now + 4]];
["lean", ["%1 walks %2 m up to a corner to lean", _unit, (_feet distance _to) toFixed 1]] call FUNC(debugLog);
true
