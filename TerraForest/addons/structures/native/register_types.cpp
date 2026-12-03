#include "block_world.hpp"
#include "authoring_document.hpp"
#include "block_map_region.hpp"
#include "model_map_region.hpp"
#include "prefab_transaction.hpp"
#include "structure_patch_transaction.hpp"
#include "static_batch.hpp"
#include "resident_lights.hpp"
#include "hinged_doors.hpp"
#include "structures_snapshot.hpp"
#include "structures_capture.hpp"
#include "structure_queries.hpp"
#include "exclusion_page.hpp"
#include "model_render_page.hpp"
#include "model_horizon.hpp"
#include "static_history.hpp"
#include "block_region_store.hpp"
#include "model_region_store.hpp"
#include "model_region_io.hpp"
#include "block_region_io.hpp"
#include "region_world_archive.hpp"
#include "block_pager.hpp"
#include "model_transfer_scheduler.hpp"
#include "pack_mesh.hpp"
#include <godot_cpp/godot.hpp>
using namespace godot;
namespace terraforest {void register_owner_bounds();}
static void initialize(ModuleInitializationLevel level) {
    if(level==MODULE_INITIALIZATION_LEVEL_SCENE) {
        terraforest::register_owner_bounds();
        GDREGISTER_CLASS(terraforest::NativeBlockPrefab);
        GDREGISTER_CLASS(terraforest::NativeAuthoringDocument);
        GDREGISTER_CLASS(terraforest::NativePrefabPlacement);
        GDREGISTER_CLASS(terraforest::NativeStructurePatchTransaction);
        GDREGISTER_CLASS(terraforest::NativeBlockWorld);
        GDREGISTER_CLASS(terraforest::NativeBlockMapRegion);
        GDREGISTER_CLASS(terraforest::NativeModelMapRegion);
        GDREGISTER_CLASS(terraforest::NativeStaticBatch);
        GDREGISTER_CLASS(terraforest::NativeResidentLights);
        GDREGISTER_CLASS(terraforest::NativeHingedDoors);
        GDREGISTER_CLASS(terraforest::NativeStructuresSnapshot);
        GDREGISTER_CLASS(terraforest::NativeStructuresCapture);
        GDREGISTER_CLASS(terraforest::NativeStructureQueries);
        GDREGISTER_CLASS(terraforest::NativeExclusionPage);
        GDREGISTER_CLASS(terraforest::NativeModelRenderPage);
        GDREGISTER_CLASS(terraforest::NativeModelHorizon);
        GDREGISTER_CLASS(terraforest::NativeStaticHistory);
        GDREGISTER_CLASS(terraforest::NativeBlockRegionStore);
        GDREGISTER_CLASS(terraforest::NativeModelRegionStore);
        GDREGISTER_CLASS(terraforest::NativeModelRegionIO);
        GDREGISTER_CLASS(terraforest::NativeBlockRegionIO);
        GDREGISTER_CLASS(terraforest::NativeRegionWorldArchive);
        GDREGISTER_CLASS(terraforest::NativeBlockPager);
        GDREGISTER_CLASS(terraforest::NativeModelTransferScheduler);
        GDREGISTER_CLASS(terraforest::NativePackMesh);
    }
}
static void terminate(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT terraforest_structures_init(GDExtensionInterfaceGetProcAddress get_proc_address,GDExtensionClassLibraryPtr library,GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(get_proc_address,library,initialization);
    init.register_initializer(initialize); init.register_terminator(terminate);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
