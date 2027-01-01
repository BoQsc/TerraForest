// SPDX-License-Identifier: 0BSD
#include "inventory.hpp"
#include "session_players.hpp"
#include "containers.hpp"
#include "corpses.hpp"
#include "reward_inbox.hpp"
#include "movement.hpp"
#include "player_replica.hpp"
#include "pose.hpp"
#include "life.hpp"
#include "durability.hpp"
#include "progression.hpp"
#include "survival.hpp"
#include "trader_stock.hpp"
#include "quests.hpp"
#include "combat_state.hpp"
#include "destruction_coordinator.hpp"
#include <godot_cpp/godot.hpp>
#include <godot_cpp/core/class_db.hpp>
using namespace godot;
namespace terraforest { void register_survivor_arms(); }
static void initialize(ModuleInitializationLevel level) {
    if(level==MODULE_INITIALIZATION_LEVEL_SCENE){
        GDREGISTER_CLASS(terraforest::NativePlayerInventory);
        GDREGISTER_CLASS(terraforest::NativeSessionPlayers);
        GDREGISTER_CLASS(terraforest::NativeSessionInventory);
        GDREGISTER_CLASS(terraforest::NativeContainerStore);
        GDREGISTER_CLASS(terraforest::NativeCorpseStore);
        GDREGISTER_CLASS(terraforest::NativeRewardInbox);
        GDREGISTER_CLASS(terraforest::NativePlayerMovement);
        GDREGISTER_CLASS(terraforest::NativePlayerReplica);
        GDREGISTER_CLASS(terraforest::NativePlayerPose);
        terraforest::register_survivor_arms();
        GDREGISTER_CLASS(terraforest::NativePlayerLife);
        GDREGISTER_CLASS(terraforest::NativeWorldDurability);
        GDREGISTER_CLASS(terraforest::NativePlayerProgression);
        GDREGISTER_CLASS(terraforest::NativePlayerSurvival);
        GDREGISTER_CLASS(terraforest::NativeTraderStock);
        GDREGISTER_CLASS(terraforest::NativeQuestLog);
        GDREGISTER_CLASS(terraforest::NativeCombatState);
        GDREGISTER_CLASS(terraforest::NativeDestructionCoordinator);
    }
}
static void terminate(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT terraforest_player_init(GDExtensionInterfaceGetProcAddress proc,GDExtensionClassLibraryPtr library,GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(proc,library,initialization);
    init.register_initializer(initialize);init.register_terminator(terminate);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
