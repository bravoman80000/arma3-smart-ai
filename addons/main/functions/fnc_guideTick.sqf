#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Every half second (a fifth of the men every tenth) where AI are local (server, headless clients): any AI group
 * (vanilla, LAMBS, Webknight's Covenant...) whose leader is inside a walk network is taken
 * over. From then on TrueNavMesh walks it (see autoTick, groupTick) up to a number of men,
 * and hands it back to its own AI 8 s after it leaves every network. AI in players'
 * squads and garrisoned AI (pathing off) are left alone.
 *
 * Also the fall guard: an AI man who drops through a floor or out of a structure's hull
 * (scripted strafes and dodges, like Webknight's, can push AI through thin walls) and
 * lands where there's no walk network is put back where he last stood on one. Walking off
 * the network (out of an entrance, down a slope) isn't a fall; dropping fast is, also when
 * he'd been off it for a while (on a hull's outside, say).
 */
// Men whose pathing TrueNavMesh switched off get it back once it has no say over them any
// more: those held by the cap, and walked men now in a group that isn't walked (a player's
// squad, or one that left the walk networks).
GVAR(guideSlice) = (GVAR(guideSlice) + 1) % 5;
if (GVAR(guideSlice) == 0) then {
if (GVAR(capMen) isNotEqualTo []) then {[] call FUNC(capRelease)};
{
    if (!isNil {_x getVariable QGVAR(state)} && {isNil {group _x getVariable QGVAR(state)}}) then {
        ["frozen", ["%1 is in a group that isn't walked now (%2%3): pathing on, %4 grenade(s) back", _x, groupId group _x, ["", ", a player's"] select (((units group _x) findIf {isPlayer _x}) != -1), count (_x getVariable [QGVAR(nadesHeld), []])]] call FUNC(debugLog);
        [_x] call FUNC(restoreUnit);
    };
} forEach allUnits;
};

if (count GVAR(areas) == 0) exitWith {};

private _now = CBA_missionTime;

// The cap is split evenly between the sides with AI in walk networks (seen in the last
// 30 s): one side gets all of it, three sides a third each.
private _walked = createHashMap; // side -> men walked
{
    private _st = _x getVariable QGVAR(state);
    if (!isNil "_st" && {_st getOrDefault ["auto", false]}) then {_walked set [side _x, (_walked getOrDefault [side _x, 0]) + ({alive _x} count units _x)]};
} forEach GVAR(groups);
private _seen = missionNamespace getVariable [QGVAR(sidesSeen), createHashMap];
GVAR(sidesSeen) = _seen;
{_seen set [_x, _now]} forEach keys _walked;
private _sides = {_now - (_seen get _x) < 30} count (keys _seen);
private _capSide = floor (GVAR(takeOverMax) / (_sides max 1));

{
    if (_forEachIndex % 5 != GVAR(guideSlice)) then {continue};
    private _unit = _x;
    if (!isNull objectParent _unit) then {_unit setVariable [QGVAR(fallSafe), nil]; continue};
    if (!alive _unit || {[_unit] call FUNC(handsOff)} || {!local _unit} || {!(_unit isKindOf "CAManBase")}) then {continue};
    private _group = group _unit;
    if ((units _group) findIf {isPlayer _x} != -1) then {continue};
    private _me = getPosASL _unit;
    // Carried by a grav lift (or another teleport) right now: hands off until he's out.
    if ((_unit getVariable [QGVAR(teleportUntil), -1e9]) > _now) then {_unit setVariable [QGVAR(fallSafe), nil]; continue};

    // Fall guard
    if (GVAR(catchFalls) && {!(_unit getVariable [QGVAR(acting), false])}) then {
        private _safe = _unit getVariable [QGVAR(fallSafe), []];
        private _before = _unit getVariable [QGVAR(fallLast), [_me select 2, _now]]; // height, time
        _unit setVariable [QGVAR(fallLast), [_me select 2, _now]];
        private _fast = ((velocity _unit) select 2) < -4 || {(_before select 0) - (_me select 2) > 3 * ((_now - (_before select 1)) max 0.3)};
        if (_safe isNotEqualTo [] && {(_me select 2) < ((_safe select 0) select 2) - 2.5} && {_now - (_safe select 1) < ([4, 60] select _fast)}
            && {_now - (_unit getVariable [QGVAR(zeusMoved), -1e9]) > 3}
        ) then {
            private _a = [[_me]] call FUNC(findArea);
            if (count _a == 0 || {([_a, _me, 3] call FUNC(nearestNode)) < 0}) then {
                private _to = _safe select 0;
                // Again within 10 s: that spot is no good (at a gap, or outside the hull).
                // Onto the network's own floor close by instead.
                private _again = _now - (_unit getVariable [QGVAR(fallBack), -1e9]) < 10;
                _unit setVariable [QGVAR(fallBack), _now];
                if (_again) then {
                    private _cells = ([[_to]] call FUNC(findArea)) getOrDefault ["cells", createHashMap];
                    private _cands = [];
                    for "_dx" from -4 to 4 do {
                        for "_dy" from -4 to 4 do {
                            {
                                private _q = _x select [0, 3];
                                private _d = _q distance2D _to;
                                if (abs ((_q select 2) - (_to select 2)) < 1.2 && {_d > 1}) then {_cands pushBack [_d, _q]};
                            } forEach (_cells getOrDefault [[floor (_to select 0) + _dx, floor (_to select 1) + _dy], []]);
                        };
                    };
                    _cands sort true;
                    if (_cands isNotEqualTo []) then {_to = (_cands select 0) select 1} else {_again = false};
                };
                _unit setVelocity [0, 0, 0];
                _unit setPosASL _to;
                _unit setVariable [QGVAR(lastGood), _to];
                _unit setVariable [QGVAR(fallLast), nil];
                diag_log format ["[TrueNavMesh] %1 (%2) fell out of a walk network at %3, %4 s after he was last on it: %5", _unit, typeOf _unit, _me apply {round _x}, (_now - (_safe select 1)) toFixed 1, ["put back", "again, moved to the network's floor close by"] select _again];
                _me = _to;
            };
        };
        if (isTouchingGround _unit && {abs ((velocity _unit) select 2) < 1}) then {
            private _a = [[_me]] call FUNC(findArea);
            if (count _a > 0 && {([_a, _me, 2] call FUNC(nearestNode)) >= 0}) then {_unit setVariable [QGVAR(fallSafe), [_me, _now]]};
        };
    };

    // Take the group over: the leader decides for it.
    if (_unit != leader _group || {!isNil {_group getVariable QGVAR(state)}}) then {continue};
    if (_group getVariable [QGVAR(noGuide), false]) then {continue};
    private _wbk = [_group] call FUNC(isWebknight);
    if (_wbk && {GVAR(skipWebknight)}) then {continue};
    // Garrison scripts switch pathing off: leave those men alone. (Webknight's AI switches
    // MOVE off itself while strafing.)
    private _held = _group getVariable [QGVAR(capHeld), false];
    if (!_wbk && {!_held} && {!(_unit checkAIFeature "PATH") || {!(_unit checkAIFeature "MOVE")}}) then {continue};
    if ((units _group) findIf {!isNull objectParent _x} != -1) then {continue};
    if !([_me] call FUNC(onMesh)) then {
        // Inside its circle, but under or beside the structure: nothing to walk on there.
        if (GVAR(debug) && {_now - (_group getVariable [QGVAR(offLog), -1e9]) > 60} && {count ([[_me]] call FUNC(findArea)) > 0}) then {
            _group setVariable [QGVAR(offLog), _now];
            ["offmesh", ["%1 at %2 is inside a network's circle but not on its floor: not taken over", groupId _group, _me apply {round _x}]] call FUNC(debugLog);
        };
        continue;
    };
    private _side = side _group;
    if !(_side in _seen) then {
        _seen set [_side, _now];
        _sides = {_now - (_seen get _x) < 30} count (keys _seen);
        _capSide = floor (GVAR(takeOverMax) / (_sides max 1));
    };
    _seen set [_side, _now];
    private _n = {alive _x} count units _group;
    if ((_walked getOrDefault [_side, 0]) + _n > _capSide) then {
        // Over the cap: they hold where they are (still turning and shooting) until there's
        // room, instead of wandering about with the game's own walking.
        if (!_held) then {
            _group setVariable [QGVAR(capHeld), true];
            {_x disableAI "PATH"; doStop _x; GVAR(capMen) pushBackUnique _x} forEach units _group;
            _group setVariable [QGVAR(guided), format ["Holding (walked men cap: %1 per side)", _capSide], true];
            if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 %2 (%3 men) held in place: cap of %4 walked men per side reached", _now toFixed 1, groupId _group, _n, _capSide]};
        };
        continue;
    };
    if (_held) then {[_group] call FUNC(capRelease)};
    _group setVariable [QGVAR(guided), nil, true];
    [_group, "HOLD", [], false, false] call FUNC(order);
    private _st = _group getVariable QGVAR(state);
    if (!isNil "_st") then {
        _st set ["auto", true];
        _st set ["stayPut", false];
        _st set ["group", _group];
        _st set ["autoIn", _now];
        _walked set [_side, (_walked getOrDefault [_side, 0]) + _n];
    };
} forEach allUnits;
