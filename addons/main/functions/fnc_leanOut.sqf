#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Puts a man into a lean (the side-peek stance). peekTick aims, fires and ends it.
 * The AI's own animation control would put him straight back into his normal stance, so
 * it's off while he leans, and pathing too, so a cover move can't walk him out of it.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: [side, how far out, a step out first] from leanSide <ARRAY>
 * 3: What he looks at ASL <ARRAY>
 * 4: The enemy he leans out for <OBJECT> (default: objNull = checking a corner)
 * 5: For how long (s) <NUMBER> (default: 3)
 *
 * Return Value:
 * Leaning <BOOL>
 */
params ["_unit", "_u", "_leanTo", "_look", ["_t", objNull], ["_secs", 3]];
_leanTo params ["_side", "_off", ["_wide", false]];

private _weapon = currentWeapon _unit;
if (!isNull objectParent _unit || {_weapon == ""} || {_weapon != primaryWeapon _unit}) exitWith {false};
private _stance = ["perc", "pknl", "ppne"] select ((["STAND", "CROUCH", "PRONE"] find stance _unit) max 0);
private _base = format ["amov%1mstpsraswrfldnon", _stance];
private _lean = format ["aadj%1mstpsraswrfld%2", _stance, ["left", "right"] select (_side > 0)];
private _moves = getText (configOf _unit >> "moves");
if ([_lean, _base] findIf {
    private _key = _moves + _x;
    private _ok = GVAR(animOk) getOrDefault [_key, -1];
    if (_ok isEqualTo -1) then {
        _ok = isClass (configFile >> _moves >> "States" >> _x);
        GVAR(animOk) set [_key, _ok];
    };
    !_ok
} != -1) exitWith {false};

private _now = CBA_missionTime;
private _from = getPosASL _unit;
private _dir = _from getDir _look;
private _stepped = false;
// Left and right are as seen facing the spot.
_unit setDir _dir;
if (_wide) then {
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
_unit disableAI "PATH";
_unit disableAI "ANIM";
doStop _unit;
_unit playMoveNow _lean;
if (isNull _t) then {_unit doWatch (ASLToAGL _look)} else {_unit doWatch _t; _unit doTarget _t};
private _info = createHashMapFromArray [["start", _now], ["forced", 0], ["nextAim", _now + 0.4], ["seenT", -1], ["onT", -1], ["bestOff", 180], ["shots", 0], ["pushed", 0], ["lastShot", -1],
    // (For measuring how far his head goes.)
    ["eye0", (eyePos _unit) vectorDiff (getPosASL _unit)], ["out", [_side * cos _dir, -_side * sin _dir, 0]], ["head", 0], ["reachKey", format ["%1%2", stance _unit, _side]], ["want", _off]];
// [until, stance to go back to, where he stood, stepped out, enemy, lean pose, details]
_u set ["peek", [_now + _secs, _base, _from, _stepped, _t, _lean, _info]];
["lean", ["%1 leans %2%3 (%4)", _unit, ["left", "right"] select (_side > 0), ["", " after a step out"] select _stepped,
    if (isNull _t) then {"checking a corner"} else {format ["for %1, %2 m away", _t, round (_unit distance _t)]}]] call FUNC(debugLog);
true
