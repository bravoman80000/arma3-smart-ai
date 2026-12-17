#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Guides units run by Webknight's scripted AI (Covenant, Flood...) through walk networks.
 * Their own AI keeps doing everything else (fighting, dodging, melee, animations): it
 * only sends them toward the enemy with the game's pathfinding (doMove every 4 s), which
 * gets lost inside compositions. When the enemy is out of sight and either end is in a
 * walk network, Smart AI plans the real way there and hands them the next stretch of it
 * as their move point, opening doors on the way. Server PFH, every half second.
 */
if (!GVAR(guideWebknight)) exitWith {};
private _now = CBA_missionTime;
private _noJump = [EDGE_CLIMB, EDGE_DROP, EDGE_VAULT, EDGE_LADDER, EDGE_JUMP];
{
    private _unit = _x;
    if (local _unit && {alive _unit} && {!isPlayer _unit} && {isNull objectParent _unit}
        && {!isNil {_unit getVariable "WBK_AI_AttachedHandlers"}}
        && {_unit checkAIFeature "PATH"} && {_unit checkAIFeature "MOVE"}
        && {isNil {_unit getVariable QGVAR(state)}}
    ) then {
        private _g = _unit getVariable QGVAR(guide);
        if (isNil "_g") then {
            _g = createHashMapFromArray [["path", []], ["wp", 0], ["planning", false], ["tgtPos", []], ["planT", -1e9]];
            _unit setVariable [QGVAR(guide), _g];
        };
        private _en = if (!isNil "WBK_Covie_FindTarget") then {_unit call WBK_Covie_FindTarget} else {_unit findNearestEnemy _unit};
        if (isNil "_en" || {isNull _en} || {!alive _en} || {(_unit distance _en) >= 200}) then {
            _g set ["path", []];
            continue;
        };
        private _me = getPosASL _unit;
        private _tp = getPosASL _en;
        // In sight: their own AI fights.
        if (([_unit, "VIEW", _en] checkVisibility [eyePos _unit, eyePos _en]) > 0.5) then {continue};
        if ((count ([[_me]] call FUNC(findArea)) == 0) && {count ([[_tp]] call FUNC(findArea)) == 0}) then {continue};

        if (!(_g get "planning") && {(_g get "path") isEqualTo [] || {_tp distance (_g get "tgtPos") > 4} || {_now > (_g get "planT") + 8}}) then {
            _g set ["tgtPos", _tp];
            _g set ["planT", _now];
            [_g, _me, _tp, _noJump] call FUNC(planPath);
        };
        private _path = _g get "path";
        if (_path isEqualTo []) then {continue};
        private _wp = _g get "wp";
        while {_wp < count _path && {
            private _p = (_path select _wp) select 0;
            (_p distance2D _me) < 2 && {abs ((_p select 2) - (_me select 2)) < 1.5}
        }} do {_wp = _wp + 1};
        _g set ["wp", _wp];
        if (_wp >= count _path) then {_g set ["path", []]; continue};

        // Doors close ahead: open them.
        for "_j" from _wp to ((_wp + 2) min (count _path - 1)) do {
            (_path select _j) params ["_p", "_type", "_extra"];
            if (_type == EDGE_DOOR && {(_p distance _me) < 4}) then {
                _extra params [["_bld", objNull], ["_n", 0]];
                [_bld, _n] call FUNC(openDoor);
            };
        };
        // The farthest of the next few route points he can walk straight to.
        private _dest = (_path select _wp) select 0;
        private _engine = ((_path select _wp) param [5, 0]) == 2;
        if (!_engine) then {
            for "_j" from (_wp + 1) to ((_wp + 6) min (count _path - 1)) do {
                (_path select _j) params ["_p", "_type"];
                if (_type in [EDGE_WALK, EDGE_DOOR] && {(_p distance _me) < 15} && {[_me, _p] call FUNC(canWalk)}) then {_dest = _p};
            };
        };
        if (((expectedDestination _unit) select 0) distance2D (ASLToAGL _dest) > 1.5) then {
            _unit doMove (ASLToAGL _dest);
        };
    };
} forEach allUnits;
