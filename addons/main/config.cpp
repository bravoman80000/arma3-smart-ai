#include "script_component.hpp"

class CfgPatches {
    class ADDON {
        name = "Smart AI - Main";
        units[] = {QGVAR(navData), QGVAR(breachable)};
        weapons[] = {};
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {"cba_main", "cba_xeh", "cba_settings", "A3_Modules_F", "3DEN"};
        author = "Jacob's unit";
        VERSION_CONFIG;
    };
};

class CfgMods {
    class PREFIX {
        dir = "@smart_ai";
        name = "Smart AI";
        author = "Jacob's unit";
        hideName = 1;
        hidePicture = 1;
    };
};

#include "CfgEventHandlers.hpp"

class CfgFactionClasses {
    class NO_CATEGORY;
    class GVAR(category): NO_CATEGORY {
        displayName = "Smart AI";
    };
};

class CfgVehicles {
    class Logic;
    class Module_F: Logic {
        class AttributesBase {
            class Edit;
            class ModuleDescription;
        };
        class ModuleDescription;
    };
    // Place in the editor (also inside a composition), set its radius, then
    // Tools > Bake Smart AI walk networks. The network travels with the logic.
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
        class Attributes: AttributesBase {
            class GVAR(radius): Edit {
                property = QGVAR(radius);
                displayName = "Radius (m)";
                tooltip = "Area around the logic to bake. Cover the whole structure.";
                typeName = "NUMBER";
                defaultValue = "30";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(navData): Edit {
                property = QGVAR(navData);
                displayName = "Baked network";
                tooltip = "Filled in by Tools > Bake Smart AI walk networks. Empty = not baked (the AI scan it in the mission instead).";
                typeName = "STRING";
                defaultValue = "''";
                expression = "_this setVariable ['%s', _value];";
            };
            class ModuleDescription: ModuleDescription {};
        };
        class ModuleDescription: ModuleDescription {
            description = "Smart AI walk network baked into the mission. Place it in the middle of a structure or composition, set the radius, then use Tools > Bake Smart AI walk networks. Bake again after changing the structure.";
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
                    items[] += {QGVAR(bake)};
                };
                class GVAR(bake) {
                    text = "Bake Smart AI walk networks";
                    action = QUOTE(with missionNamespace do {call FUNC(bake)});
                };
            };
        };
    };
};
