#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Whether Webknight's scripted AI (Covenant, Zombies & Creatures...) drives this group:
 * its units carry WBK_ variables.
 *
 * Arguments:
 * 0: Group <GROUP>
 *
 * Return Value:
 * <BOOL>
 */
params ["_group"];
(units _group) findIf {
    private _u = _x;
    (allVariables _u) findIf {(_x select [0, 4]) == "wbk_"} != -1
    || {(toLowerANSI typeOf _u) find "wbk" >= 0}
} != -1
