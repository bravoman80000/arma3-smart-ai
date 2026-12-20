#include "script_component.hpp"

class CfgPatches {
    class ADDON {
        name = "TrueNavMesh - Main";
        units[] = {QGVAR(navData), QGVAR(breachable), QGVAR(doorModule)};
        weapons[] = {};
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {"cba_main", "cba_xeh", "cba_settings", "A3_Modules_F", "3DEN"};
        author = "Jacob's unit";
        VERSION_CONFIG;
    };
};

class CfgMods {
    class PREFIX {
        dir = "@truenavmesh";
        name = "TrueNavMesh";
        author = "Jacob's unit";
        hideName = 1;
        hidePicture = 1;
    };
};

#include "CfgEventHandlers.hpp"

class CfgFactionClasses {
    class NO_CATEGORY;
    class GVAR(category): NO_CATEGORY {
        displayName = "TrueNavMesh";
    };
};

class CfgVehicles {
    class Logic;
    class Module_F: Logic {
        class AttributesBase {
            class Edit;
            class Checkbox;
            class Combo;
            class ModuleDescription;
        };
        class ModuleDescription;
    };
    // Place in the editor (also inside a composition), set its radius, then
    // Tools > Bake TrueNavMesh walk networks. The network travels with the logic.
    class GVAR(navData): Module_F {
        scope = 2;
        scopeCurator = 0;
        displayName = "Walk Network (baked)";
        category = QGVAR(category);
        icon = "\a3\ui_f\data\igui\cfg\simpletasks\types\walk_ca.paa";
        function = QFUNC(navModule);
        functionPriority = 1;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;
        // The area to bake is the logic's own editor circle (drag its edge, or set it under
        // Transformation), up to 150 m. Several logics with overlapping circles are joined.
        canSetArea = 1;
        canSetAreaShape = 0;
        canSetAreaHeight = 0;
        class AttributeValues {
            size3[] = {30, 30, -1};
            isRectangle = 0;
        };
        class Attributes: AttributesBase {
            class GVAR(up): Edit {
                property = QGVAR(up);
                displayName = "Height above (m)";
                tooltip = "How far above the logic to look for floors. Cover the top of the structure.";
                typeName = "NUMBER";
                defaultValue = "25";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(down): Edit {
                property = QGVAR(down);
                displayName = "Depth below (m)";
                tooltip = "How far below the logic to look for floors (and the ground). Cover the bottom of the structure.";
                typeName = "NUMBER";
                defaultValue = "15";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(spotSize): Edit {
                property = QGVAR(spotSize);
                displayName = "Spot size (m)";
                tooltip = "How far apart this network's spots are (1 to 4). Smaller = tighter network for narrow walkways and thin corridors. 0 = the Spot size setting.";
                typeName = "NUMBER";
                defaultValue = "0";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(spacing): Edit {
                property = QGVAR(spacing);
                displayName = "Scan spacing (m)";
                tooltip = "Pathing resolution: how far apart the scan's sample points are (0.25 to 2). Smaller finds narrow doorways and thin walkways but bakes slower. 1 is a good start; 0.5 for tight spaces. A parkour area always uses 0.35.";
                typeName = "NUMBER";
                defaultValue = "1";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(parkour): Checkbox {
                property = QGVAR(parkour);
                displayName = "Parkour area";
                tooltip = "For tightrope builds: fine scan, narrow ledges, pipes and wall tops kept as walkable, jumps across gaps up to about 2 m, and men move fully scripted in single file. Slow to bake: keep the radius small.";
                typeName = "BOOL";
                defaultValue = "false";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(navData): Edit {
                property = QGVAR(navData);
                displayName = "Baked network";
                tooltip = "Filled in by Tools > Bake TrueNavMesh walk networks. Empty = not baked (the AI scan it in the mission instead).";
                typeName = "STRING";
                defaultValue = "''";
                expression = "_this setVariable ['%s', _value];";
            };
            class ModuleDescription: ModuleDescription {};
        };
        class ModuleDescription: ModuleDescription {
            description = "TrueNavMesh walk network baked into the mission. Place it in the middle of a structure or composition, drag its circle over the area to bake (up to 150 m; overlapping circles are joined), then use Tools > Bake TrueNavMesh walk networks. Bake again after changing the structure.";
        };
    };
    // Sync door props to it that the scan doesn't recognise (their whole class counts).
    class GVAR(doorModule): Module_F {
        scope = 2;
        scopeCurator = 0;
        displayName = "Door";
        category = QGVAR(category);
        icon = "\a3\ui_f\data\igui\cfg\actions\open_door_ca.paa";
        function = QFUNC(doorModule);
        functionPriority = 1;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;
        class Attributes: AttributesBase {
            class GVAR(doorKind): Combo {
                property = QGVAR(doorKind);
                displayName = "Synced props are";
                tooltip = "Applies to every prop of the same type. Bake again after changing it.";
                typeName = "NUMBER";
                defaultValue = "0";
                expression = "_this setVariable ['%s', _value];";
                class Values {
                    class door {name = "Doors (AI open them, the scan looks through them)"; value = 0;};
                    class notDoor {name = "Not doors (solid, like walls or floor)"; value = 1;};
                    class noWalk {name = "Never walk on"; value = 2;};
                };
            };
            class ModuleDescription: ModuleDescription {};
        };
        class ModuleDescription: ModuleDescription {
            description = "Sync props to it: their whole type becomes a door, not a door, or never walked on, for props the scan gets wrong. Bake again afterwards.";
        };
    };
    // Sync props to it: AI never walk on or across them (their whole type).
    class GVAR(avoidModule): Module_F {
        scope = 2;
        scopeCurator = 0;
        displayName = "Avoid (never walk on)";
        category = QGVAR(category);
        icon = "\a3\ui_f\data\igui\cfg\simpletasks\types\danger_ca.paa";
        function = QFUNC(doorModule);
        functionPriority = 1;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;
        class ModuleDescription: ModuleDescription {
            description = "Sync props to it (one of each type is enough): AI never walk on them; the walk network goes around them. Bake again afterwards.";
        };
    };
    // Two synced Walk Link modules: AI may go between them (an opening, ramp top or seam the scan missed).
    class GVAR(linkModule): Module_F {
        scope = 2;
        scopeCurator = 0;
        displayName = "Walk Link";
        category = QGVAR(category);
        icon = "\a3\ui_f\data\igui\cfg\simpletasks\types\move_ca.paa";
        functionPriority = 1;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;
        class Attributes: AttributesBase {
            class GVAR(linkKind): Combo {
                property = QGVAR(linkKind);
                displayName = "Link";
                tooltip = "How AI get between the two linked modules.";
                typeName = "NUMBER";
                defaultValue = "0";
                expression = "_this setVariable ['%s', _value];";
                class Values {
                    class walk {name = "Walk (opens a door in the way)"; value = 0;};
                    class climb {name = "Climb up, drop down"; value = 1;};
                    class drop {name = "Drop down only"; value = 2;};
                };
            };
            class ModuleDescription: ModuleDescription {};
        };
        class ModuleDescription: ModuleDescription {
            description = "Place one on each side of a gap the walk network misses (on the floor), and sync them together. Not baked: it is added when the mission starts. Shown as a cyan line in the editor.";
        };
    };
    // Sync props to it: smart AI may blow them when there's no other way through.
    class GVAR(breachable): Module_F {
        scope = 2;
        scopeCurator = 0;
        displayName = "Breachable";
        category = QGVAR(category);
        icon = "\a3\ui_f\data\igui\cfg\simpletasks\types\destroy_ca.paa";
        function = QFUNC(breachModule);
        functionPriority = 1;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;
    };
};

class ctrlMenuStrip;
class Display3DEN {
    class Controls {
        class MenuStrip: ctrlMenuStrip {
            class Items {
                class Tools {
                    items[] += {QGVAR(bake), QGVAR(bakeSelected), QGVAR(showNet), QGVAR(toPlain), QGVAR(toModules)};
                };
                class GVAR(toPlain) {
                    text = "TrueNavMesh: let players join without the mod";
                    action = QUOTE(with missionNamespace do {[true] call FUNC(edenConvert)});
                };
                class GVAR(toModules) {
                    text = "TrueNavMesh: convert back to modules (to edit / rebake)";
                    action = QUOTE(with missionNamespace do {[false] call FUNC(edenConvert)});
                };
                class GVAR(bakeSelected) {
                    text = "Bake selected TrueNavMesh walk networks";
                    action = QUOTE(with missionNamespace do {[true] call FUNC(bake)});
                };
                class GVAR(showNet) {
                    text = "Show / hide TrueNavMesh walk networks";
                    action = QUOTE(with missionNamespace do {call FUNC(toggleEdenNet)});
                };
                class GVAR(bake) {
                    text = "Bake TrueNavMesh walk networks";
                    action = QUOTE(with missionNamespace do {[false] call FUNC(bake)});
                };
            };
        };
    };
};

// Make sure the editor preview is on whenever a mission is opened in Eden
class Cfg3DEN {
    class EventHandlers {
        class ADDON {
            init = QUOTE(with missionNamespace do {if (isNil QQGVAR(edenDraw) && {!isNil QQFUNC(drawEden)}) then {GVAR(edenDraw) = addMissionEventHandler [ARR_2('Draw3D',{call FUNC(drawEden)})]}});
            onMissionLoad = QUOTE(with missionNamespace do {if (isNil QQGVAR(edenDraw) && {!isNil QQFUNC(drawEden)}) then {GVAR(edenDraw) = addMissionEventHandler [ARR_2('Draw3D',{call FUNC(drawEden)})]}});
            onMissionNew = QUOTE(with missionNamespace do {if (isNil QQGVAR(edenDraw) && {!isNil QQFUNC(drawEden)}) then {GVAR(edenDraw) = addMissionEventHandler [ARR_2('Draw3D',{call FUNC(drawEden)})]}});
        };
    };
};
