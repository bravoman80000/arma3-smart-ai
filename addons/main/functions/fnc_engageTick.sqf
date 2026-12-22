#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Looks for threats a few times a second. With an enemy in sight the unit stops
 * and fights; when the enemy is down or gone for a moment he carries on.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 *
 * Return Value:
 * Fighting (skip movement) <BOOL>
 */
params ["_unit", "_u"];

private _now = CBA_missionTime;

// Body to body with an enemy (scripted walking doesn't stop men walking into each other,
// and shots fired from inside someone miss). Give the man back to the game's own AI for
// a few seconds, so a melee mod (IMS, IMS 2) can make him bash or bayonet, and hop back
// to get room to shoot.
if (_now >= (_u getOrDefault ["nextClose", 0])) then {
    _u set ["nextClose", _now + 0.3];
    private _side = side group _unit;
    private _foe = (_unit nearEntities [["CAManBase"], 1.8]) select {
        _x != _unit && {alive _x} && {[_side, side group _x] call BIS_fnc_sideIsEnemy}
    };
    if (_foe isNotEqualTo []) then {
        private _e = _foe select 0;
        if (_now > (_u getOrDefault ["closeUntil", -1])) then {
            [_unit, _u] call FUNC(stand);
            _unit enableAI "ANIM";
            _unit enableAI "PATH";
            _u set ["mode", "CLOSE"];
            if (!isNil "IMS_AI_MakeAiGoBayonetScript") then {_unit spawn IMS_AI_MakeAiGoBayonetScript};
        };
        _u set ["closeUntil", _now + 4];
        _u set ["target", _e];
        _unit doWatch _e;
        _unit doTarget _e;
        if ((_unit distance _e) < 1 && {_now > (_u getOrDefault ["nextHop", 0])}) then {
            _u set ["nextHop", _now + 2];
            _unit setDir (_unit getDir _e);
            _unit setVelocityModelSpace [0, -2.5, 0.4];
        } else {
            if (_now > (_u getOrDefault ["nextFire", 0])) then {
                _u set ["nextFire", _now + 0.6];
                if (isNil {_unit getVariable QGVAR(fireHeld)} && {!GVAR(checkFire) || {isNull ([_unit, aimPos _e, 0.45] call FUNC(friendsOnLine))}}) then {_unit doFire _e};
            };
        };
    };
};
if ((_u getOrDefault ["mode", ""]) == "CLOSE") exitWith {
    if (_now <= (_u getOrDefault ["closeUntil", -1])) exitWith {true};
    // Back to smart moving.
    _unit disableAI "PATH";
    doStop _unit;
    _u set ["mode", "STAND"];
    _u set ["anim", ""];
    false
};

// Webknight AI (Covenant): TrueNavMesh walks them while their target is out of sight;
// with it in sight (or close enough for melee) their own AI fights: strafing, dodges,
// sword lunges, charges. Pathing comes back on for that, and goes off again 3 s after
// they lose sight of it.
if (!isNil {_unit getVariable "WBK_AI_AttachedHandlers"} || {!isNil {_unit getVariable "WBK_CovieAI"}}) exitWith {
    if (_now >= (_u getOrDefault ["nextLook", 0])) then {
        _u set ["nextLook", _now + 0.3];
        private _en = if (!isNil "WBK_Covie_FindTarget") then {_unit call WBK_Covie_FindTarget} else {_unit findNearestEnemy _unit};
        if (!isNil "_en" && {_en isEqualType objNull} && {!isNull _en} && {alive _en} && {
            (_unit distance _en) < 4
            || {(_unit distance _en) < 400 && {([_en, "FIRE", _unit] checkVisibility [aimPos _unit, eyePos _en]) >= 0.5}}
        }) then {
            _u set ["wbkUntil", _now + 3];
            _u set ["target", _en];
        };
    };
    if (_now <= (_u getOrDefault ["wbkUntil", -1])) exitWith {
        if ((_u get "mode") != "WBK") then {
            if ((_u get "mode") == "ACT") exitWith {};
            [_unit, _u] call FUNC(stand);
            _unit enableAI "ANIM";
            _unit enableAI "PATH";
            _u set ["mode", "WBK"];
            if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 %2 (Webknight) sees %3: its own AI fights", _now toFixed 1, _unit, _u get "target"]};
        };
        (_u get "mode") == "WBK"
    };
    if ((_u get "mode") == "WBK") then {
        _unit disableAI "PATH";
        doStop _unit;
        _u set ["mode", "STAND"];
        _u set ["anim", ""];
        _u set ["target", objNull];
    };
    false
};

if (_now >= (_u getOrDefault ["nextLook", 0])) then {
    _u set ["nextLook", _now + 0.25 + random 0.1];
    private _t = [_unit] call FUNC(findThreat);
    if (!isNull _t) then {
        _u set ["target", _t];
        _u set ["engageUntil", _now + 2];
    };
};

private _t = _u getOrDefault ["target", objNull];
// Running for a defensive position (see teamTick): only stops for an enemy close by.
if (_now < ((group _unit getVariable [QGVAR(state), createHashMap]) getOrDefault ["dashUntil", -1]) && {isNull _t || {(_unit distance _t) > 8}}) exitWith {
    if (!isNull _t) then {
        _u set ["target", objNull];
        _unit doWatch objNull;
    };
    false
};
if (isNull _t || {!alive _t} || {_now > (_u getOrDefault ["engageUntil", 0])}) exitWith {
    if (!isNull _t) then {
        _u set ["target", objNull];
        _unit doWatch objNull;
    };
    false
};
if ((_u get "mode") == "ACT") exitWith {false};

[_unit, _u] call FUNC(stand);
if (_now >= (_u getOrDefault ["nextFire", 0])) then {
    _u set ["nextFire", _now + 0.6];
    _unit doWatch _t;
    _unit doTarget _t;
    // (Not with a friendly in the way: he aims, and fires once it's clear.)
    if (isNil {_unit getVariable QGVAR(fireHeld)} && {!GVAR(checkFire) || {isNull ([_unit, aimPos _t, 0.45] call FUNC(friendsOnLine))}}) then {_unit doFire _t};
};
true
