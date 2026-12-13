// SPDX-License-Identifier: 0BSD
#include "world_archive.hpp"
#include "derived_cache_index.hpp"
#include "resource_usage.hpp"
#include "replication.hpp"
#include "replication_records.hpp"
#include "snapshot_replica.hpp"
#include <godot_cpp/godot.hpp>
#include <godot_cpp/core/class_db.hpp>
using namespace godot;
namespace terraforest { void register_window_sizing(); }
static void initialize(ModuleInitializationLevel level) {
    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
    GDREGISTER_CLASS(terraforest::NativeWorldArchive);
    GDREGISTER_CLASS(terraforest::NativeDerivedCacheIndex);
    GDREGISTER_CLASS(terraforest::NativeResourceUsage);
    terraforest::register_window_sizing();
    GDREGISTER_CLASS(terraforest::NativeReplication);
    GDREGISTER_CLASS(terraforest::NativeReplicationRegistry);
    GDREGISTER_CLASS(terraforest::NativeReplicatedValues);
    GDREGISTER_CLASS(terraforest::NativeSnapshotReplica);
}
static void terminate(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT terraforest_shared_runtime_init(
    GDExtensionInterfaceGetProcAddress get_proc_address,
    GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
    init.register_initializer(initialize);
    init.register_terminator(terminate);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
