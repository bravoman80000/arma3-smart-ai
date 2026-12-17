#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Guiding: AI nobody made smart keep their own brain (vanilla, LAMBS, Webknight...) for
 * everything (spotting, cover, suppression, fighting, where to go), and TrueNavMesh only
 * helps them get there. Whenever a man is inside a walk network, or is heading into one,
 * and can't simply walk straight to where he's going, TrueNavMesh plans the real way through
 * and hands him its next straight stretch as his move point, opening doors on the way
 * (and, for men this machine runs, doing climbs, vaults, drops, ladders and jumps).
 *
 * Who is guided (each has a setting):
 *  - Any AI group: toward where its own AI is moving (Zeus waypoints, LAMBS moves...);
 *    followers toward their leader. Capped by a number of men.
 *  - AI in a player's group: toward the move point the player gave them, or back to the
 *    player. The move order is a plain game command, so players don't need the mod.
 *    AI that run on another player's machine are only helped back to the player (their
 *    exact orders can't be read from here) and skip climbs and ladders.
 *  - Webknight's scripted AI (Covenant, Flood...): toward their target when it's out of
 *    sight.
 *
 * Runs every half second where AI are local (server, headless clients); the server also
 * guides the AI in players' groups.
 */
if (!GVAR(guideAI) && {!GVAR(guidePlayers)} && {!GVAR(guideWebknight)}) exitWith {};
if (count GVAR(areas) == 0) exitWith {};

private _now = CBA_missionTime;
private _noJump = [EDGE_CLIMB, EDGE_DROP, EDGE_VAULT, EDGE_LADDER, EDGE_JUMP];
private _guided = 0;

// Stop guiding: back to his own AI (a follower goes back into formation).
private _fnc_release = {
    params ["_unit", "_g"];
    if (_g get "active") then {
        _g set ["active", false];
        if ((_g get "follow") && {_unit != leader group _unit}) then {
            if (local _unit) then {_unit doFollow leader group _unit} else {[_unit, leader group _unit] remoteExec ["doFollow", _unit]};
        };
    };
    _g set ["path", []];
    _g set ["sent", []];
};

{
    private _unit = _x;
    if (!alive _unit || {isPlayer _unit} || {!isNull objectParent _unit} || {!(_unit isKindOf "CAManBase")}) then {continue};
    // Groups carrying out a TrueNavMesh order walk it themselves; with no order they're normal AI, guided.
    if (!isNil {_unit getVariable QGVAR(state)} && {!((group _unit getVariable [QGVAR(state), createHashMap]) getOrDefault ["engine", false])}) then {continue};
    private _g = _unit getVariable QGVAR(guide);
    if (!isNil "_g" && {_g getOrDefault ["acting", false]}) then {continue};
    // Garrison scripts switch pathing off: leave those men alone.
    if (local _unit && {!(_unit checkAIFeature "PATH") || {!(_unit checkAIFeature "MOVE")}}) then {continue};

    private _group = group _unit;
    private _leader = leader _group;
    private _wbk = !isNil {_unit getVariable "WBK_AI_AttachedHandlers"};
    private _players = !_wbk && {(units _group) findIf {isPlayer _x} != -1};
    private _local = local _unit;
    // Each machine guides its own men; the server also the AI in players' groups.
    if (!_local && {!isServer || {!_players}}) then {continue};
    if (_wbk && {!GVAR(guideWebknight)}) then {continue};
    if (_players && {!GVAR(guidePlayers)}) then {continue};
    if (!_wbk && {!_players} && {!GVAR(guideAI) || {_group getVariable [QGVAR(noGuide), false]}}) then {continue};

    if (isNil "_g") then {
        _g = createHashMapFromArray [
            ["path", []], ["wp", 0], ["planning", false], ["tgtPos", []], ["planT", -1e9],
            ["mode", "GUIDE"], ["sent", []], ["goal", []], ["follow", false], ["active", false]
        ];
        _unit setVariable [QGVAR(guide), _g];
    };
    private _me = getPosASL _unit;

    // Where is he going?
    private _goal = [];
    if (_wbk) then {
        private _en = if (!isNil "WBK_Covie_FindTarget") then {_unit call WBK_Covie_FindTarget} else {_unit findNearestEnemy _unit};
        // In sight: their own AI fights.
        if (!isNil "_en" && {!isNull _en} && {alive _en} && {(_unit distance _en) < 200}
            && {([_unit, "VIEW", _en] checkVisibility [eyePos _unit, eyePos _en]) <= 0.5}
        ) then {_goal = getPosASL _en};
    } else {
        (expectedDestination _unit) params [["_edPos", [0, 0, 0]], ["_mode", "DoNotPlan"]];
        private _ed = AGLToASL _edPos;
        private _sent = _g get "sent";
        if (_sent isNotEqualTo [] && {(_ed distance2D _sent) < 1.5}) then {
            // Our own move point coming back: still the same trip.
            _goal = _g get "goal";
        } else {
            _g set ["sent", []];
            _g set ["follow", false];
            switch (true) do {
                case (_unit != _leader && {_mode in ["DoNotPlanFormation", "FORMATION PLANNED"]}): {_g set ["follow", true]};
                // Another player's AI: only helped back to him when far behind and not moving.
                case (!_local): {
                    private _last = _g getOrDefault ["lastPos", [_me, _now]];
                    if ((_me distance (_last select 0)) > 1) then {_g set ["lastPos", [_me, _now]]; _last = [_me, _now]};
                    if ((_unit distance _leader) > 12 && {_now - (_last select 1) > 6}) then {_g set ["follow", true]};
                };
                case (_mode in ["LEADER PLANNED", "LEADER DIRECT", "DoNotPlan"] && {_edPos isNotEqualTo [0, 0, 0]} && {(_ed distance _me) > 2}): {
                    // Zeus waypoints sit on the terrain: under a floor of a composition he's on,
                    // aim for his own level.
                    if (abs ((_ed select 2) - (_me select 2)) > 2 && {count ([[_ed vectorAdd [0, 0, (_me select 2) - (_ed select 2)]]] call FUNC(findArea)) > 0}
                        && {count ([[_ed]] call FUNC(findArea)) == 0 || {(getTerrainHeightASL _ed) > (_ed select 2) - 0.5}}
                    ) then {_ed set [2, _me select 2]};
                    _goal = _ed;
                };
            };
            if !(_g get "follow") then {_g set ["goal", _goal]};
        };
        if (_g get "follow") then {_goal = getPosASL _leader};
    };

    private _near = [8, 3] select (_goal isNotEqualTo [] && {!(_g get "follow")});
    if (_goal isEqualTo [] || {(_me distance _goal) < _near}) then {[_unit, _g] call _fnc_release; continue};
    // Only around walk networks, and only where walking straight there won't do.
    if (count ([[_me]] call FUNC(findArea)) == 0 && {count ([[_goal]] call FUNC(findArea)) == 0}) then {[_unit, _g] call _fnc_release; continue};
    if ((_g get "path") isEqualTo [] && {!(_g get "planning")} && {(_me distance _goal) < 30} && {[_me, _goal] call FUNC(canWalk)}) then {
        [_unit, _g] call _fnc_release;
        continue;
    };
    if (!_wbk) then {
        if (_guided >= GVAR(guideMax) && {!(_g get "active")}) then {continue};
        _guided = _guided + 1;
    };

    if (!(_g get "planning") && {(_g get "path") isEqualTo [] || {_goal distance (_g get "tgtPos") > 4} || {_now > (_g get "planT") + 8}}) then {
        _g set ["tgtPos", _goal];
        _g set ["planT", _now];
        private _skip = [[], _noJump] select (_wbk || {!_local} || {!([_unit] call FUNC(canClimb))});
        [_g, _me, _goal, _skip] call FUNC(planPath);
    };
    private _path = _g get "path";
    if (_path isEqualTo []) then {continue};
    _g set ["active", true];
    private _wp = _g get "wp";
    while {_wp < count _path && {
        (_path select _wp) params ["_p", "_type"];
        !(_type in EDGES_ACT) && {(_p distance2D _me) < 2} && {abs ((_p select 2) - (_me select 2)) < 1.5}
    }} do {_wp = _wp + 1};
    _g set ["wp", _wp];
    if (_wp >= count _path) then {_g set ["path", []]; continue};

    // A climb, drop, vault, ladder or jump next: once he's at its start, do it.
    (_path select _wp) params ["_np", "_ntype", "_nextra"];
    if (_ntype in EDGES_ACT) then {
        private _start = if (_wp > 0) then {(_path select (_wp - 1)) select 0} else {_me};
        if (_local && {(_me distance2D _start) < 1.5}) then {
            _g set ["acting", true];
            GVAR(guideActs) pushBack [_unit, _g, _np, _ntype, _nextra];
            if (GVAR(guideActPfh) < 0) then {GVAR(guideActPfh) = [LINKFUNC(guideActTick), 0] call CBA_fnc_addPerFrameHandler};
            continue;
        };
        _np = _start;
    };

    // Doors close ahead: open them.
    for "_j" from _wp to ((_wp + 2) min (count _path - 1)) do {
        (_path select _j) params ["_p", "_type", "_extra"];
        if (_type == EDGE_DOOR && {(_p distance _me) < 4}) then {
            _extra params [["_bld", objNull], ["_n", 0]];
            [_bld, _n] call FUNC(openDoor);
        };
    };
    // The farthest of the next few route points he can walk straight to.
    private _dest = _np;
    if (!(_ntype in EDGES_ACT) && {((_path select _wp) param [5, 0]) != 2}) then {
        for "_j" from (_wp + 1) to ((_wp + 6) min (count _path - 1)) do {
            (_path select _j) params ["_p", "_type"];
            if (_type in EDGES_ACT) exitWith {};
            if (_type in [EDGE_WALK, EDGE_DOOR] && {(_p distance _me) < 15} && {[_me, _p] call FUNC(canWalk)}) then {_dest = _p};
        };
    };
    if (_wbk) then {
        if (((expectedDestination _unit) select 0) distance2D (ASLToAGL _dest) > 1.5) then {_unit doMove (ASLToAGL _dest)};
    } else {
        if ((_g get "sent") isEqualTo [] || {(_g get "sent") distance _dest > 1}) then {
            _g set ["sent", _dest];
            if (_local) then {_unit doMove (ASLToAGL _dest)} else {[_unit, ASLToAGL _dest] remoteExec ["doMove", _unit]};
        };
    };
} forEach allUnits;
GVAR(guidedCount) = _guided;
