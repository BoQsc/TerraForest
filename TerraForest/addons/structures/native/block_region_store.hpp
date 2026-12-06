#pragma once
#include "block_world.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <mutex>

namespace terraforest {
// Synchronous native storage, intended for one I/O owner/worker. No scene nodes.
class NativeBlockRegionStore : public RefCounted {
    GDCLASS(NativeBlockRegionStore,RefCounted)
    friend class NativeModelRegionStore;
    friend class NativeBlockRegionIO;
    String model_asset_;
    PackedByteArray model_asset_hash_;
    bool set_model_asset(const String &asset);
    Dictionary publish_model_snapshot(const PackedByteArray &snapshot);
    Dictionary publish_model_storage(const PackedByteArray &resident,const PackedInt32Array &keys,const PackedByteArray &checksums,const PackedByteArray &checkpoint);
    Dictionary read_model_checkpoint(const PackedByteArray &checkpoint) const;
    Dictionary read_model_metadata(const PackedByteArray &checkpoint,bool bake=false) const;
    int64_t blob_limit() const {return model_asset_.is_empty()?2*1024*1024:5600232;}
    using Digest=std::array<uint8_t,32>;
    struct Entry { Digest digest{}; uint32_t size=0; };
    using Catalog=std::map<BlockKey,Entry>;
    struct Checkpoint {Catalog entries;uint64_t generation=0;};
    mutable std::mutex mutex_;
    void *lease_=nullptr,*scan_=nullptr;
    Ref<RefCounted> session_cache_;
    Ref<NativeBlockRegionStore> inherited_;
    bool opened() const {return lease_!=nullptr||session_cache_.is_valid();}
    bool readonly_=false;
    String directory_;
    Catalog entries_;
    std::set<Digest> retained_;
    std::map<Digest,Checkpoint> checkpoints_;
    std::map<Digest,uint32_t> pinned_blobs_;
    PackedByteArray pins_bytes_;
    PackedByteArray canonical_bytes_,backup_bytes_;
    bool canonical_exists_=false,backup_exists_=false,canonical_active_=false,backup_valid_=false,recovered_=false;
    uint64_t generation_=0,generation_floor_=0,deleted_=0;
    bool packet_entry(const PackedByteArray &bytes,BlockKey &key,Entry &entry) const;
    bool parse_catalog(const PackedByteArray &bytes,Catalog &entries,uint64_t &generation) const;
    PackedByteArray encode_catalog(const Catalog &entries,uint64_t generation) const;
    static PackedByteArray pack_digest(const Digest &digest);
    bool observed_files_unchanged() const;
    bool open_checkpoints(bool allow_initialize);
    bool publish_pins(const std::set<Digest> &ids);
    Dictionary read_entry(const BlockKey &key,const Entry &entry,uint64_t generation) const;
    bool read_packet(const Entry &entry,PackedByteArray &bytes) const;
    bool inspect_packet(const Entry &entry,PackedByteArray &bytes,bool &exists) const;
    void reset_scan();
    void rebuild_retained();
    void close_locked();
    Dictionary commit_catalog(Catalog &&next);
protected:
    static void _bind_methods();
public:
    ~NativeBlockRegionStore();
    Dictionary open_store(const String &absolute_directory,bool recover_backup=false,bool readonly=false);
    Dictionary open_generation(const String &absolute_directory,const PackedByteArray &checkpoint);
    Dictionary open_public_generation(const Ref<RefCounted> &cache,const PackedByteArray &checkpoint);
    Dictionary open_overlay(const String &absolute_directory,const Ref<NativeBlockRegionStore> &base,const PackedByteArray &checkpoint);
    Dictionary session_records(const PackedByteArray &checkpoint,Vector3i minimum,Vector3i maximum,bool world_coordinates=false) const;
    PackedByteArray read_session_record(const PackedByteArray &checkpoint,const PackedByteArray &digest) const;
    void close();
    Dictionary stats() const;
    PackedInt32Array list_regions() const;
    PackedByteArray checksum(Vector3i region) const;
    Dictionary read_region(Vector3i region) const;
    Dictionary read_storage_region(Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint=PackedByteArray()) const;
    Dictionary publish_region(const PackedByteArray &packet,const PackedByteArray &expected_checksum);
    Dictionary publish_regions(const Array &packets,const Array &expected_checksums);
    Dictionary remove_region(Vector3i region,const PackedByteArray &expected_checksum);
    Dictionary collect_garbage(int max_inspected);
    Dictionary pin_checkpoint();
    PackedByteArray list_checkpoints() const;
    Dictionary checkpoint_regions(const PackedByteArray &checkpoint) const;
    Dictionary read_checkpoint_region(const PackedByteArray &checkpoint,Vector3i region) const;
    Dictionary activate_checkpoint(const PackedByteArray &checkpoint);
    Dictionary release_checkpoint(const PackedByteArray &checkpoint);
    Dictionary publish_block_snapshot(const PackedByteArray &blocks);
    Dictionary publish_storage_state(const PackedByteArray &resident,const PackedInt32Array &unavailable_keys,const PackedByteArray &unavailable_checksums,const PackedByteArray &checkpoint=PackedByteArray());
    Dictionary read_block_checkpoint(const PackedByteArray &checkpoint) const;
};
}
