#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Advanced Vault System (Webknight) move for this unit's skeleton, if AVS is loaded
 * and has the animations for it. AVS looks at what's in front of the unit and picks
 * the right climb or vault itself, so it works on AI as well as players.
 *   Human (CfgMovesMaleSdr):           WBK_AdvancedVault_RegularHuman
 *   Spartan (CfgMovesMaleSevenFoot):   WBK_AdvancedVault_Spartan   (needs AVS Spartans Expansion)
 *   Space Marine (CfgMovesMaleSpaceMarine): WBK_AdvancedVault_SPACEMARINE (needs its expansion)
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * Global function name, "" if AVS can't move this unit <STRING>
 */
params ["_unit"];

if (!GVAR(useAVS)) exitWith {""};
private _moves = getText (configOf _unit >> "moves");
private _fn = ["", "WBK_AdvancedVault_RegularHuman", "WBK_AdvancedVault_Spartan", "WBK_AdvancedVault_SPACEMARINE"]
    select ((["CfgMovesMaleSdr", "CfgMovesMaleSevenFoot", "CfgMovesMaleSpaceMarine"] find _moves) + 1);
if (_fn == "" || {isNil _fn}) exitWith {""};
// The skeleton must actually have AVS's animations (the expansions add them).
if !(isClass (configFile >> _moves >> "States" >> "MAINWEAPON_Vault_Middle")) exitWith {""};
_fn
