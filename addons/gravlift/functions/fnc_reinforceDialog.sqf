#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Zeus: "Send down Reinforcements" menu for a grav lift, in steps like ZEN's
 * reinforcements: pick the faction, then a group from its list, random men, or the
 * men yourself (up to 6 kinds, how many of each), and the order once down.
 *
 * Arguments:
 * 0: Lift id <NUMBER>
 */
params ["_id"];

private _factions = call FUNC(factions);
if (_factions isEqualTo []) exitWith {[objNull, "No factions with men found"] call BIS_fnc_showCuratorFeedbackMessage};

// Sends the groups (class arrays) with the order; MOVE asks for a click first.
GVAR(fnc_sendReinforcements) = {
    params ["_id", "_sideNum", "_list", "_order"];
    if (_list isEqualTo []) exitWith {[objNull, "Nobody picked"] call BIS_fnc_showCuratorFeedbackMessage};
    if (_order == "MOVE") exitWith {
        EGVAR(zeus,pick) = [[], {
            params ["", "_spot", "_args"];
            _args params ["_id", "_sideNum", "_list"];
            [QGVAR(reinforce), [_id, _sideNum, _list, "MOVE", _spot]] call CBA_fnc_serverEvent;
        }, [_id, _sideNum, _list]];
        [objNull, "Now left-click where they should go (right-click to cancel)"] call BIS_fnc_showCuratorFeedbackMessage;
    };
    [QGVAR(reinforce), [_id, _sideNum, _list, _order]] call CBA_fnc_serverEvent;
};

private _last = (_factions findIf {(_x select 1) == (missionNamespace getVariable [QGVAR(lastFaction), ""])}) max 0;
[
    "Send down Reinforcements",
    [
        ["COMBO", ["Faction", "Who comes down the beam."], [_factions apply {_x select 1}, _factions apply {_x select 2}, _last]]
    ],
    {
        params ["_values", "_id"];
        _values params ["_faction"];
        GVAR(lastFaction) = _faction;
        private _entry = (call FUNC(factions)) select ((call FUNC(factions)) findIf {(_x select 1) == _faction});
        _entry params ["_sideNum", "", "_label", "_men", "_groups"];
        private _choices = [[-2, "Pick the men myself (next step)"], [-1, "Random men from this faction"]];
        {_choices pushBack [_forEachIndex, _x select 0]} forEach _groups;
        private _lastGroup = missionNamespace getVariable [QGVAR(lastGroup), [_faction, 0]];
        private _pick = [0, ((_lastGroup select 1) min (count _choices - 1)) max 0] select ((_lastGroup select 0) == _faction);
        [
            "Send down Reinforcements: " + _label,
            [
                ["COMBO", ["Who", "Pick the men yourself, random men, or a group from the faction's list."], [_choices apply {_x select 0}, _choices apply {_x select 1}, _pick]],
                ["SLIDER", ["Random men: how many", "Only for random men."], [1, 16, 6, 0]],
                ["SLIDER", ["How many groups", "Each group comes down after the last."], [1, 4, 1, 0]],
                ["COMBO", ["Once down", "What the group does when everyone has landed. Each man is switched on as he lands: he knows every enemy his side has spotted and fights at once."],
                    [["HOLD", "SAD", "MOVE"], ["Hold by the beam", "Seek and destroy nearby enemies", "Move to a spot I click"], 1]]
            ],
            {
                params ["_values", "_args"];
                _values params ["_choice", "_count", "_groupCount", "_order"];
                _args params ["_id", "_faction", "_sideNum", "_men", "_groups", "_choiceIndex", "_label"];
                GVAR(lastGroup) = [_faction, _choiceIndex find _choice];
                if (_choice == -2) exitWith {
                    // Step 3: up to 6 kinds of men, how many of each
                    private _names = [""] + (_men apply {
                        private _n = getText (configFile >> "CfgVehicles" >> _x >> "displayName");
                        format ["%1  (%2)", [_n, _x] select (_n == ""), _x]
                    });
                    private _picks = (missionNamespace getVariable [QGVAR(lastPicks), createHashMap]) getOrDefault [_faction, [[_men select 0, 4]]];
                    private _rows = [];
                    for "_i" from 0 to 5 do {
                        (_picks param [_i, ["", 1]]) params ["_class", "_n"];
                        private _sel = (([""] + _men) find _class) max 0;
                        _rows pushBack ["COMBO", [format ["Men %1", _i + 1], "Leave empty for none."], [[""] + _men, _names, _sel]];
                        _rows pushBack ["SLIDER", ["   how many", ""], [1, 12, _n, 0]];
                    };
                    [
                        "Send down Reinforcements: " + _label,
                        _rows,
                        {
                            params ["_values", "_args"];
                            _args params ["_id", "_faction", "_sideNum", "_groupCount", "_order"];
                            private _picks = [];
                            private _one = [];
                            for "_i" from 0 to 5 do {
                                private _class = _values select (2 * _i);
                                private _n = round (_values select (2 * _i + 1));
                                if (_class != "") then {
                                    _picks pushBack [_class, _n];
                                    for "_k" from 1 to _n do {_one pushBack _class};
                                };
                            };
                            private _all = missionNamespace getVariable [QGVAR(lastPicks), createHashMap];
                            _all set [_faction, _picks];
                            GVAR(lastPicks) = _all;
                            private _list = [];
                            if (_one isNotEqualTo []) then {for "_g" from 1 to (round _groupCount) do {_list pushBack _one}};
                            [_id, _sideNum, _list, _order] call GVAR(fnc_sendReinforcements);
                        },
                        {},
                        [_id, _faction, _sideNum, _groupCount, _order]
                    ] call zen_dialog_fnc_create;
                };
                private _list = [];
                for "_g" from 1 to (round _groupCount) do {
                    if (_choice < 0) then {
                        private _one = [];
                        for "_i" from 1 to (round _count) do {_one pushBack selectRandom _men};
                        _list pushBack _one;
                    } else {
                        _list pushBack ((_groups select _choice) select 1);
                    };
                };
                [_id, _sideNum, _list, _order] call GVAR(fnc_sendReinforcements);
            },
            {},
            [_id, _faction, _sideNum, _men, _groups, [-2, -1] + (_groups apply {_groups find _x}), _label]
        ] call zen_dialog_fnc_create;
    },
    {},
    _id
] call zen_dialog_fnc_create;
