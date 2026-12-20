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
 *  - Webknight's scripted AI (Covenant, Flood...): toward wherever their own AI sends them
 *    (their target, flanking points, Zeus waypoints) or a Zeus "Move here", but only
 *    while they can't see their target (in sight, their own AI strafes and fights).
 *
 * Runs every half second where AI are local (server, headless clients); the server also
 * guides the AI in players' groups.
 */
if (!GVAR(guideAI) && {!GVAR(guidePlayers)} && {!GVAR(guideWebknight)}) exitWith {};
if (count GVAR(areas) == 0) exitWith {};

private _now = CBA_missionTime;
private _noJump = [EDGE_CLIMB, EDGE_DROP, EDGE_VAULT, EDGE_LADDER, EDGE_JUMP];
private _guided = 0;
// Zeus labels: what guiding is doing for each group near a walk network.
private _lblGroups = [];
private _lblTexts = [];
private _fnc_label = {
    params ["_grp", "_text", "_pri"];
    private _k = _lblGroups find _grp;
    if (_k < 0) exitWith {_lblGroups pushBack _grp; _lblTexts pushBack [_text, _pri]};
    if (_pri > ((_lblTexts select _k) select 1)) then {_lblTexts set [_k, [_text, _pri]]};
};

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

    private _group = group _unit;
    private _leader = leader _group;
    private _wbk = !isNil {_unit getVariable "WBK_AI_AttachedHandlers"};
    // Garrison scripts switch pathing off: leave those men alone. (Webknight's AI switches
    // MOVE off itself while strafing: those are still watched for falls.)
    if (local _unit && {!_wbk} && {!(_unit checkAIFeature "PATH") || {!(_unit checkAIFeature "MOVE")}}) then {continue};
    private _players = !_wbk && {(units _group) findIf {isPlayer _x} != -1};
    private _local = local _unit;
    // Each machine guides its own men; the server also the AI in players' groups.
    if (!_local && {!isServer || {!_players}}) then {continue};
    if (_group getVariable [QGVAR(noGuide), false]) then {
        if (_unit == _leader && {count ([[getPosASL _unit]] call FUNC(findArea)) > 0}) then {[_group, "Guiding off", 0] call _fnc_label};
        continue;
    };
    if (_wbk && {!GVAR(guideWebknight)}) then {continue};
    if (_players && {!GVAR(guidePlayers)}) then {continue};
    if (!_wbk && {!_players} && {!GVAR(guideAI)}) then {continue};

    if (isNil "_g") then {
        _g = createHashMapFromArray [
            ["path", []], ["wp", 0], ["planning", false], ["tgtPos", []], ["planT", -1e9],
            ["mode", "GUIDE"], ["sent", []], ["goal", []], ["follow", false], ["active", false]
        ];
        _unit setVariable [QGVAR(guide), _g];
    };
    private _me = getPosASL _unit;
    private _inNet = count ([[_me]] call FUNC(findArea)) > 0;
    // Inside a walk network a whole group is walked by TrueNavMesh (its own AI still picks
    // where to go and fights): see autoTick. The leader decides for the group.
    if (_inNet && {GVAR(takeOver)} && {!_wbk} && {!_players} && {_unit == _leader} && {local _group}
        && {isNil {_group getVariable QGVAR(state)}}
        && {(units _group) findIf {!isNull objectParent _x} == -1}
    ) then {
        private _men = 0;
        {if (_x getOrDefault ["auto", false]) then {_men = _men + count units (_x getOrDefault ["group", grpNull])}} forEach (GVAR(groups) apply {_x getVariable [QGVAR(state), createHashMap]});
        if (_men + count units _group <= GVAR(takeOverMax)) then {
            [_group, "HOLD"] call FUNC(order);
            private _st = _group getVariable QGVAR(state);
            if (!isNil "_st") then {
                _st set ["auto", true];
                _st set ["stayPut", false];
                _st set ["group", _group];
                _st set ["autoIn", _now];
                {
                    private _gg = _x getVariable QGVAR(guide);
                    if (!isNil "_gg") then {[_x, _gg] call _fnc_release};
                } forEach units _group;
            };
        };
        if (!isNil {_group getVariable QGVAR(state)}) then {continue};
    };
    if (_inNet) then {[_group, "Guided (own AI, straight walk)", 1] call _fnc_label};

    // Fall guard: a man who drops through a floor or out of the hull of a structure
    // (scripted strafing and dodges can push AI through thin walls) and lands somewhere
    // with no walk network is put back where he last stood on one.
    if (_local && {GVAR(catchFalls)}) then {
        private _safe = _g getOrDefault ["safe", []];
        if (_safe isNotEqualTo [] && {(_me select 2) < ((_safe select 0) select 2) - 2.5} && {_now - (_safe select 1) < 4}
            && {_now - (_unit getVariable [QGVAR(zeusMoved), -1e9]) > 3}
        ) then {
            private _a = [[_me]] call FUNC(findArea);
            if (count _a == 0 || {([_a, _me, 3] call FUNC(nearestNode)) < 0}) then {
                _unit setVelocity [0, 0, 0];
                _unit setPosASL (_safe select 0);
                _unit setVariable [QGVAR(lastGood), _safe select 0];
                _me = _safe select 0;
                diag_log format ["[TrueNavMesh] %1 fell out of a walk network: put back", _unit];
            };
        };
        if (isTouchingGround _unit && {abs ((velocity _unit) select 2) < 1}) then {
            private _a = [[_me]] call FUNC(findArea);
            if (count _a > 0 && {([_a, _me, 2] call FUNC(nearestNode)) >= 0}) then {_g set ["safe", [_me, _now]]};
        };
    };

    // Reach the fight (intentTick): men told to hold stay where they are until their turn.
    private _ig = _unit getVariable [QGVAR(intentGoal), []];
    if (_ig isNotEqualTo [] && {_now >= (_ig select 1)}) then {_unit setVariable [QGVAR(intentHold), nil]};
    private _il = _group getVariable [QGVAR(intentLabel), ""];
    if (_il != "") then {[_group, _il, 4] call _fnc_label};
    if (!isNil {_unit getVariable QGVAR(intentHold)}) then {
        _g set ["active", false];
        _g set ["path", []];
        _g set ["sent", []];
        continue;
    };

    // Webknight AI with its target in sight: their own AI fights (strafing, melee).
    if (_wbk) then {
        private _en = if (!isNil "WBK_Covie_FindTarget") then {_unit call WBK_Covie_FindTarget} else {_unit findNearestEnemy _unit};
        if (!isNil "_en" && {!isNull _en} && {alive _en} && {(_unit distance _en) < 620}
            && {([_en, "FIRE", _unit] checkVisibility [aimPos _unit, eyePos _en]) >= 0.5}
        ) then {_g set ["fighting", true]} else {_g set ["fighting", false]};
    };
    if (_g getOrDefault ["fighting", false]) then {
        if (_inNet) then {[_group, "Guided (own AI fighting)", 2] call _fnc_label};
        [_unit, _g] call _fnc_release;
        continue;
    };

    // Where is he going? Where his own AI sends him (Zeus waypoints, LAMBS, Webknight's
    // flanking moves...), or a Zeus "Move here" given to a group that takes no orders
    // (Webknight AI), or (a follower) back to his leader.
    private _goal = [];
    private _ordered = if (_unit == _leader) then {_group getVariable [QGVAR(guideGoal), []]} else {[]};
    private _intentGo = _ig isNotEqualTo [];
    if (_intentGo) then {_ordered = _ig select 0};
    (expectedDestination _unit) params [["_edPos", [0, 0, 0]], ["_mode", "DoNotPlan"]];
    private _ed = AGLToASL _edPos;
    private _sent = _g get "sent";
    if (_ordered isNotEqualTo []) then {
        _goal = _ordered;
        _g set ["follow", false];
        _g set ["goal", _goal];
        // Arrived: the order is done.
        if (!_intentGo && {(_me distance _goal) < 4}) then {_group setVariable [QGVAR(guideGoal), nil]};
    } else {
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
                // "DoNotPlan" means he isn't going anywhere: its position is stale (often a
                // spot far off), and following it sent freshly placed AI running off.
                case (_mode in ["LEADER PLANNED", "LEADER DIRECT"] && {_edPos isNotEqualTo [0, 0, 0]} && {(_ed distance _me) > 2}): {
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

    // Pushed back off a wall again and again lately: no shortcuts, follow the network.
    private _stuck = _now - (_g getOrDefault ["wallStuck", -1e9]) < 10;
    private _near = [8, 3] select (_goal isNotEqualTo [] && {!(_g get "follow")});
    if (_goal isEqualTo [] || {(_me distance _goal) < _near}) then {
        // Back with his leader: into formation, but only if his place in it is a straight
        // walk away. The game's formation places don't know the walls of compositions, and
        // a man walking to one behind a wall squeezes through it. Otherwise he waits here.
        if ((_g get "follow") && {_inNet}) then {
            private _slot = AGLToASL (formationPosition _unit);
            // Formation places can sit on the terrain under a raised structure: his own level.
            if (abs ((_slot select 2) - (_me select 2)) > 1.5 && {count ([[_slot]] call FUNC(findArea)) == 0 || {(getTerrainHeightASL _slot) > (_slot select 2) - 0.5}}) then {_slot set [2, _me select 2]};
            if (!_stuck && {[_me, _slot] call FUNC(canWalk)}) then {
                [_unit, _g] call _fnc_release;
            } else {
                _g set ["path", []];
                if ((_g get "sent") isEqualTo [] || {((_g get "sent") distance _me) > 2}) then {
                    _g set ["sent", _me];
                    if (_local) then {_unit doMove (ASLToAGL _me)} else {[_unit, ASLToAGL _me] remoteExec ["doMove", _unit]};
                };
                _g set ["active", true];
                [_group, "Guided (keeping off walls)", 2] call _fnc_label;
            };
        } else {
            [_unit, _g] call _fnc_release;
            // Got to his place for a fight: he stays there (in cover, if it has any) and
            // fights from it, instead of his own AI wandering off again.
            if (_intentGo && {(_g getOrDefault ["arrivedAt", []]) isNotEqualTo _goal}) then {
                _g set ["arrivedAt", _goal];
                if (_local) then {doStop _unit} else {[_unit] remoteExec ["doStop", _unit]};
                _unit setVariable [QGVAR(intentArrived), CBA_missionTime];
            };
        };
        continue;
    };
    // Only around walk networks, and only where walking straight there won't do.
    if (!_inNet && {count ([[_goal]] call FUNC(findArea)) == 0}) then {[_unit, _g] call _fnc_release; continue};
    if (!_stuck && {(_g get "path") isEqualTo []} && {!(_g get "planning")} && {(_me distance _goal) < 30} && {[_me, _goal] call FUNC(canWalk)}) then {
        if (_intentGo) then {
            // Going for a fight: his own AI wouldn't go there by itself, so send him straight.
            if ((_g get "sent") isEqualTo [] || {((_g get "sent") distance _goal) > 1}) then {
                _g set ["sent", _goal];
                if (_local) then {_unit doMove (ASLToAGL _goal)} else {[_unit, ASLToAGL _goal] remoteExec ["doMove", _unit]};
            };
            _g set ["active", true];
        } else {
            [_unit, _g] call _fnc_release;
        };
        continue;
    };
    if (!_wbk) then {
        if (_guided >= GVAR(guideMax) && {!(_g get "active")}) then {[_group, "Not guided (too many guided)", 1] call _fnc_label; continue};
        _guided = _guided + 1;
    };

    if (!(_g get "planning") && {(_g get "path") isEqualTo [] || {_goal distance (_g get "tgtPos") > 4} || {_now > (_g get "planT") + 8}}) then {
        if (GVAR(debug) && {(_g get "tgtPos") isEqualTo [] || {_goal distance (_g get "tgtPos") > 4}}) then {
            diag_log format ["[TrueNavMesh] Guiding %1 (%2) to %3, %4 m away: %5", _unit, typeOf _unit, _goal, round (_me distance _goal),
                ["own AI " + _mode + " (expected " + str _edPos + ")", "following leader", "Zeus move"] select ([0, [1, 2] select (_ordered isNotEqualTo [])] select ((_g get "follow") || {_ordered isNotEqualTo []}))];
        };
        _g set ["tgtPos", _goal];
        _g set ["planT", _now];
        private _skip = [[], _noJump] select (_wbk || {!_local} || {!([_unit] call FUNC(canClimb))});
        [_g, _me, _goal, _skip, false, _wbk] call FUNC(planPath);
    };
    private _path = _g get "path";
    if (_path isEqualTo []) then {continue};
    _g set ["active", true];
    [_group, "Guided (on a route)", 3] call _fnc_label;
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
    // (From a few metres off: slow sci-fi doors take a moment, and a man who reaches a
    // closed door before it opens presses into its corner.)
    for "_j" from _wp to ((_wp + 3) min (count _path - 1)) do {
        (_path select _j) params ["_p", "_type", "_extra"];
        if (_type == EDGE_DOOR && {(_p distance _me) < 8}) then {
            _extra params [["_bld", objNull], ["_n", 0]];
            [_bld, _n] call FUNC(openDoor);
        };
    };
    // The farthest of the next few route points he can walk straight to.
    private _dest = _np;
    if (!_stuck && {!(_ntype in EDGES_ACT)} && {((_path select _wp) param [5, 0]) != 2}) then {
        for "_j" from (_wp + 1) to ((_wp + 6) min (count _path - 1)) do {
            (_path select _j) params ["_p", "_type"];
            if (_type in EDGES_ACT) exitWith {};
            if (_type in [EDGE_WALK, EDGE_DOOR] && {(_p distance _me) < 15} && {[_me, _p] call FUNC(canWalk)}) then {_dest = _p};
        };
    };
    // Stuck on a steep stretch the game's walking won't climb (a ramp's crest): help
    // him up it with a push along the network.
    private _prog = _g getOrDefault ["prog", [_me, _now]];
    if ((_me distance (_prog select 0)) > 0.6) then {_prog = [_me, _now]};
    _g set ["prog", _prog];
    if (_local && {_now - (_prog select 1) > 2.5} && {!(_ntype in EDGES_ACT)} && {isTouchingGround _unit}
        && {((_dest select 2) - (_me select 2)) > 0.3} && {(_me distance2D _dest) > 0.8}
        && {((_dest select 2) - (_me select 2)) / ((_me distance2D _dest) max 0.1) > 0.4}
        && {[_me, _dest] call FUNC(canWalk)}
    ) then {
        private _dir = (_dest vectorDiff _me) vectorMultiply [1, 1, 0];
        private _v = (vectorNormalized _dir) vectorMultiply 2.2;
        _unit setVelocity [_v select 0, _v select 1, 0.7];
    };
    // Move him on (again, if his own AI sent him elsewhere since: Webknight's AI re-orders
    // every few seconds, so the walk network's way wins until he can see his target).
    if ((_g get "sent") isEqualTo [] || {(_g get "sent") distance _dest > 1}
        || {_local && {((expectedDestination _unit) select 0) distance2D (ASLToAGL _dest) > 1.5}}
    ) then {
        _g set ["sent", _dest];
        if (_local) then {_unit doMove (ASLToAGL _dest)} else {[_unit, ASLToAGL _dest] remoteExec ["doMove", _unit]};
    };
} forEach allUnits;
GVAR(guidedCount) = _guided;

// Labels for Zeus, sent only when they change.
{
    if (!isNull _x && {!(_x in _lblGroups)} && {(_x getVariable [QGVAR(guided), ""]) != ""}) then {
        if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Guided %2: no longer guided", CBA_missionTime toFixed 1, groupId _x]};
        _x setVariable [QGVAR(guided), "", true];
    };
} forEach GVAR(guideLabeled);
GVAR(guideLabeled) = _lblGroups;
{
    private _text = (_lblTexts select _forEachIndex) select 0;
    if ((_x getVariable [QGVAR(guided), ""]) != _text) then {
        if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Guided %2 (%3, leader at %4): %5", CBA_missionTime toFixed 1, groupId _x, typeOf leader _x, (getPosASL leader _x) apply {round _x}, _text]};
        _x setVariable [QGVAR(guided), _text, true];
    };
} forEach _lblGroups;
