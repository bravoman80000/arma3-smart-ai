#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Every frame while guided men are climbing, vaulting, dropping, on a ladder or jumping
 * (see guideTick): carries the move through, then hands them back to the guide.
 *
 * Arguments:
 * 0: PFH arguments <ARRAY>
 * 1: PFH handle <NUMBER>
 */
params ["", "_handle"];

{
    _x params ["_unit", "_g", "_to", "_type", "_extra"];
    private _done = !alive _unit || {!local _unit};
    if (!_done) then {
        if (_type in [EDGE_LADDER, EDGE_JUMP] && {(_g getOrDefault ["act", []]) isEqualTo []}) then {
            // One man on a ladder or jump at a time.
            private _key = [_type, _extra param [0, objNull], _extra param [1, 0], _to];
            if (_type == EDGE_JUMP) then {_key = [_type, round (_to select 0), round (_to select 1)]};
            private _who = GVAR(busyLinks) getOrDefault [_key, objNull];
            if (!isNull _who && {_who != _unit} && {alive _who}) exitWith {};
            GVAR(busyLinks) set [_key, _unit];
            _g set ["busyKey", _key];
            if ([_unit, _g, _to, _type, _extra] call FUNC(act)) then {_done = true};
        } else {
            if ([_unit, _g, _to, _type, _extra] call FUNC(act)) then {_done = true};
        };
    };
    if (_done) then {
        if (alive _unit && {local _unit}) then {_unit enableAI "ANIM"; _unit enableAI "PATH"};
        _g set ["act", []];
        _g set ["mode", "GUIDE"];
        GVAR(busyLinks) deleteAt (_g getOrDefault ["busyKey", []]);
        _g deleteAt "busyKey";
        _g set ["wp", (_g get "wp") + 1];
        _g set ["acting", false];
        _g set ["sent", []];
        _unit setVariable [QGVAR(acting), nil];
        _unit setVariable [QGVAR(lastGood), nil];
        GVAR(guideActs) set [_forEachIndex, objNull];
    };
} forEach GVAR(guideActs);
GVAR(guideActs) = GVAR(guideActs) - [objNull];

if (GVAR(guideActs) isEqualTo []) then {
    [_handle] call CBA_fnc_removePerFrameHandler;
    GVAR(guideActPfh) = -1;
};
