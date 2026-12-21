#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Corner peeks for a man holding a spot. AI can't use the player's lean keys, so the
 * peek is the side-peek (adjusted) stance: with an enemy known close by but out of sight,
 * he looks whether leaning out to one side would see him. A short lean (the stance
 * alone, like a normal lean) if that's enough, else a wider one (a small step out
 * plus the stance, like a far lean). While out he fights as usual (engageTick sees the
 * enemy now), then leans back in and waits a moment before the next peek. The AI's own
 * animation control is off while he is out, or it snaps him back at once.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Holding a spot right now <BOOL>
 * 3: Lean now while walking (corner or door pause): [side -1 left / 1 right, seconds,
 *    look at ASL] <ARRAY> (default: [])
 *
 * Also when the enemy is in sight already: a man standing at the edge of a wall or corner
 * whose body would be hidden if he leaned out to shoot leans out (less of him shows).
 */
params ["_unit", "_u", "_still", ["_walkLean", []]];

private _now = CBA_missionTime;
private _pk = _u getOrDefault ["peek", []];
if (_pk isNotEqualTo []) exitWith {
    _pk params ["_until", "_base", "_from", "_stepped", "_t", ["_lean", ""], ["_checkT", 0], ["_walking", false]];
    if (_now < _until && {alive _unit} && {_walking || {_still && {alive _t}}}) exitWith {
        // Still out. The AI's own animation control is off while he leans, but a move
        // can still be refused (mid-transition): force the lean pose if he isn't in it.
        if (_lean != "" && {_now >= _checkT}) then {
            _pk set [6, _now + 0.5];
            if (toLowerANSI animationState _unit != _lean) then {
                _unit switchMove _lean;
                if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Peek %2: lean forced (%3 instead)", _now toFixed 1, _unit, animationState _unit]};
            };
        };
    };
    // Back in.
    if (alive _unit) then {
        if (_stepped && {(getPosASL _unit) distance _from < 1.5}) then {_unit setPosASL _from};
        _unit playMoveNow _base;
        // (His own animation control back; pathing comes back with the next cover move.)
        _unit enableAI "ANIM";
        _unit setVariable [QGVAR(coverCool), _now + 2];
    };
    _u set ["peek", []];
    _u set ["nextPeek", _now + 3 + random 4];
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Peek %2 back in", _now toFixed 1, _unit]};
};

private _stance = ["perc", "pknl", "ppne"] select ((["STAND", "CROUCH", "PRONE"] find stance _unit) max 0);
private _base = format ["amov%1mstpsraswrfldnon", _stance];
private _moves = getText (configOf _unit >> "moves");
private _fnc_has = {
    params ["_a"];
    private _key = _moves + _a;
    private _ok = GVAR(animOk) getOrDefault [_key, -1];
    if (_ok isEqualTo -1) then {
        _ok = isClass (configFile >> _moves >> "States" >> _a);
        GVAR(animOk) set [_key, _ok];
    };
    _ok
};

// Lean while walking: around the corner he's about to turn, or into a doorway.
if (_walkLean isNotEqualTo []) exitWith {
    _walkLean params ["_side", "_secs", "_look"];
    if (!GVAR(peeks) || {!isNull objectParent _unit} || {currentWeapon _unit == ""} || {currentWeapon _unit != primaryWeapon _unit}) exitWith {};
    private _lean = format ["aadj%1mstpsraswrfld%2", _stance, ["left", "right"] select (_side > 0)];
    if (!([_lean] call _fnc_has) || {!([_base] call _fnc_has)}) exitWith {};
    _unit disableAI "ANIM";
    _unit playMoveNow _lean;
    _unit doWatch (ASLToAGL _look);
    _u set ["peek", [_now + _secs, _base, getPosASL _unit, false, objNull, toLowerANSI _lean, _now + 0.6, true]];
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Peek %2 %3 (lean at a corner or door while moving)", _now toFixed 1, _unit, ["left", "right"] select (_side > 0)]};
};

if (!_still || {!GVAR(peeks)} || {_now < (_u getOrDefault ["nextPeek", 0])} || {(_u getOrDefault ["mode", ""]) != "STAND"}) exitWith {};
_u set ["nextPeek", _now + 1.5 + random 0.5];
if (!isNull objectParent _unit || {currentWeapon _unit == ""} || {currentWeapon _unit != primaryWeapon _unit}) exitWith {};

private _t = _unit findNearestEnemy _unit;
if (isNull _t || {!alive _t} || {(_unit distance _t) > 60} || {(_unit knowsAbout _t) < 1}) exitWith {};
private _eye = eyePos _unit;
private _aim = aimPos _t;
private _dir = _eye getDir _aim;
private _found = [];
private _fnc_from = {
    params ["_side", "_off"];
    private _sd = _dir + 90 * _side;
    _eye vectorAdd [_off * sin _sd, _off * cos _sd, 0]
};
if (([_unit, "VIEW", _t] checkVisibility [_eye, _aim]) > 0.3) then {
    // In sight already: lean out from the edge of cover, if leaning out still sees him
    // and his body (half a metre the other way) would be behind it.
    {
        private _side = _x;
        if (_found isEqualTo []
            && {([_unit, "VIEW", _t] checkVisibility [[_side, 0.45] call _fnc_from, _aim]) > 0.3}
            && {([_unit, "VIEW", _t] checkVisibility [[-_side, 0.5] call _fnc_from, _aim]) < 0.1}
        ) then {_found = [_side, 0.45]};
    } forEach ([[-1, 1], [1, -1]] select (random 1 < 0.5));
    if (_found isEqualTo []) then {_found = [0, 0]};
};
if (_found isEqualTo [0, 0]) exitWith {};
{
    _x params ["_side", "_off"];
    private _sd = _dir + 90 * _side;
    private _e2 = _eye vectorAdd [_off * sin _sd, _off * cos _sd, 0];
    if (([_eye, _e2 vectorAdd [0.15 * _side * sin _sd, 0.15 * _side * cos _sd, 0]] call FUNC(rayHits)) isEqualTo []
        && {([_unit, "VIEW", _t] checkVisibility [_e2, _aim]) > 0.3}
    ) exitWith {_found = [_side, _off]};
} forEach ([[[-1, 0.45], [1, 0.45], [-1, 0.9], [1, 0.9]], [[1, 0.45], [-1, 0.45], [1, 0.9], [-1, 0.9]]] select (random 1 < 0.5) select [0, [4, 0] select (_found isNotEqualTo [])]);
if (_found isEqualTo []) exitWith {};
_found params ["_side", "_off"];

private _lean = format ["aadj%1mstpsraswrfld%2", _stance, ["left", "right"] select (_side > 0)];
if (!([_lean] call _fnc_has) || {!([_base] call _fnc_has)}) exitWith {};

// Out.
private _from = getPosASL _unit;
private _stepped = false;
_unit setDir _dir;
if (_off > 0.6) then {
    // Wide corner: a small step out first (only onto open floor).
    private _sd = _dir + 90 * _side;
    private _to = _from vectorAdd [0.45 * sin _sd, 0.45 * cos _sd, 0];
    if (([_from vectorAdd [0, 0, 0.9], _to vectorAdd [0, 0, 0.9]] call FUNC(rayHits)) isEqualTo []
        && {([_to vectorAdd [0, 0, 0.4], _to vectorAdd [0, 0, -0.4]] call FUNC(rayHits)) isNotEqualTo []}
    ) then {
        _unit setPosASL _to;
        _stepped = true;
    };
};
// The AI's own animation control would put him straight back into his normal stance
// (that was the "almost leaned"): off while he leans, so the pose holds. He still aims
// and fires. Pathing off too, so a cover move can't walk him out of it.
_unit disableAI "PATH";
_unit disableAI "ANIM";
doStop _unit;
_unit playMoveNow _lean;
_unit doWatch _t;
_unit doTarget _t;
_u set ["peek", [_now + 2.5 + random 1.5, _base, _from, _stepped, _t, toLowerANSI _lean, _now + 0.6]];
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Peek %2 %3 (%4) at %5, %6 m away", _now toFixed 1, _unit, ["left", "right"] select (_side > 0), ["lean", "step out + lean"] select _stepped, _t, round (_unit distance _t)]};
