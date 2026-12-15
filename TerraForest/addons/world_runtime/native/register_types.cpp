#include "world_publication.hpp"
#include "entity_store.hpp"
#include "pickup_physics.hpp"
#include "pickup_replica.hpp"
#include "surface_map_raster.hpp"
#include "entity_actor.hpp"
#include "entity_activation.hpp"
#include "actor_navigator.hpp"
#include "zombie_awareness.hpp"
#include "zombie_population.hpp"
#include "zombie_anatomy.hpp"
#include "zombie_posture.hpp"
#include "zombie_hit_reaction.hpp"
#include "zombie_rest_body.hpp"
#include "entity_renderer.hpp"
#include "road_anchors.hpp"
#include "generated_region.hpp"
#include "road_editor_settings.hpp"
#include "world_recipe.hpp"
#include "session_world.hpp"
#include "session_transfer.hpp"
#include "session_journal.hpp"
#include "world_replay.hpp"
#include "session_catchup.hpp"
#include <godot_cpp/godot.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;
namespace terraforest {void register_location_baseline();void register_outdoor_generation();void register_generated_world_verifier();void register_generation_buildings();void register_generation_maps();void register_generation_earthworks();}
namespace terraforest {void register_landform_lab();void register_blackridge();void register_loose_supplies();}
static void initialize(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(terraforest::NativeEntityStore);
        GDREGISTER_CLASS(terraforest::NativePickupPhysics);
        GDREGISTER_CLASS(terraforest::NativePickupReplica);
        GDREGISTER_CLASS(terraforest::NativeSurfaceMapRaster);
        GDREGISTER_CLASS(terraforest::NativeEntityActor);
        GDREGISTER_CLASS(terraforest::NativeActorOrders);
        GDREGISTER_CLASS(terraforest::NativeEntityActivation);
        GDREGISTER_CLASS(terraforest::NativeActorNavigator);
        GDREGISTER_CLASS(terraforest::NativeZombieAwareness);
        GDREGISTER_CLASS(terraforest::NativeZombiePopulation);
        GDREGISTER_CLASS(terraforest::NativeZombiePhysicalBone);
        GDREGISTER_CLASS(terraforest::NativeZombieRigidPart);
        GDREGISTER_CLASS(terraforest::NativeZombieAnatomy);
        GDREGISTER_CLASS(terraforest::NativeZombiePosture);
        GDREGISTER_CLASS(terraforest::NativeZombieHitReaction);
        GDREGISTER_CLASS(terraforest::NativeEntityRenderer);
        terraforest::register_loose_supplies();
        GDREGISTER_CLASS(terraforest::NativeWorldPublication);
        terraforest::register_location_baseline();
        terraforest::register_outdoor_generation();
        terraforest::register_generated_world_verifier();
        terraforest::register_generation_buildings();
        terraforest::register_generation_maps();
        terraforest::register_generation_earthworks();
        terraforest::register_landform_lab();
        terraforest::register_blackridge();
        GDREGISTER_CLASS(terraforest::NativeRoadAnchors);
        GDREGISTER_CLASS(terraforest::NativeGeneratedRegion);
        GDREGISTER_CLASS(terraforest::NativeRoadEditorSettings);
        GDREGISTER_CLASS(terraforest::NativeWorldRecipe);
        GDREGISTER_CLASS(terraforest::NativeSessionWorld);
        GDREGISTER_CLASS(terraforest::NativeSessionTransfer);
        GDREGISTER_CLASS(terraforest::NativeSessionJournal);
        GDREGISTER_CLASS(terraforest::NativeWorldReplay);
        GDREGISTER_CLASS(terraforest::NativeSessionCatchup);
    }
}
static void terminate(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT terraforest_runtime_init(
    GDExtensionInterfaceGetProcAddress get_proc_address,
    GDExtensionClassLibraryPtr library,
    GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
    init.register_initializer(initialize);
    init.register_terminator(terminate);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
