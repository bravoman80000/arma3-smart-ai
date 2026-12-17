#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Animation set for a unit's skeleton. Units on the normal human skeleton use the
 * built-in moves. Others (OPTRE Spartans and Elites, IMS, creatures...) only have
 * an entry if someone registered one in sai_main_skeletons:
 *
 *   sai_main_skeletons set ["CfgMovesSomething", createHashMapFromArray [
 *       ["WALK", "anim"], ["RUN", "anim"], ["STOP", "anim"], ["VAULT", "anim"], ["climb", true]
 *   ]];
 *
 * A unit without an entry moves with engine direct movement and never climbs or
 * vaults (his group paths around instead).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * Animation set, or an empty hashmap <HASHMAP>
 */
params ["_unit"];

private _moves = getText (configOf _unit >> "moves");
GVAR(skeletons) getOrDefault [_moves, createHashMap]
