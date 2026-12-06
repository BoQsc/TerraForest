// SPDX-License-Identifier: 0BSD
#pragma once
#include "block_region_store.hpp"
#include "structures_snapshot.hpp"
#include "model_region_store.hpp"
#include <condition_variable>
#include <deque>
#include <thread>
#include <vector>

namespace terraforest {
class ExclusionPageData;
class ModelRenderPageData;
struct BlockMapRegionData;
struct ModelMapRegionData;
// An optional native adapter around NativeWorldArchive. One save-worker owner.
// Its sibling .regions directory is exclusively managed by this adapter.
class NativeRegionWorldArchive : public RefCounted {
    GDCLASS(NativeRegionWorldArchive,RefCounted)
    Ref<RefCounted> archive_;
    Ref<RefCounted> public_cache_;
    Ref<NativeRegionWorldArchive> overlay_base_;
    // Export views borrow exact checkpoint readers; they never close the live
    // host's stores. The host drains source workers before its own release.
    Ref<NativeRegionWorldArchive> source_parent_;
    std::vector<int64_t> source_leases_;
    struct PublicSource {Ref<RefCounted> owner;PackedByteArray checkpoint;};
    std::map<String,PublicSource> public_sources_;
    Ref<NativeStructuresSnapshot> codec_;
    Ref<NativeBlockRegionStore> store_;
    String path_;
    bool readonly_=false;
    bool generation_view_=false;
    Dictionary generation_models_;
    Dictionary publication_profile_; // Save-worker owned diagnostics.
    mutable std::map<String,Ref<NativeModelRegionStore>> model_stores_;
    mutable std::mutex model_mutex_;
    mutable std::map<String,std::shared_ptr<std::mutex>> model_open_mutexes_;
    Ref<NativeModelRegionStore> model_store(const String &asset,bool create) const;
    Dictionary decode_mode(const PackedByteArray &bytes,bool metadata_first,bool model_metadata_first) const;

    bool metadata_first_=false,model_metadata_first_=false,compact_initial_=false;
    int64_t published_index_revision_=0;
    PackedInt32Array published_keys_;
    PackedByteArray published_checksums_,published_checkpoint_;
    struct PublishedModelIndex {PackedInt32Array keys;PackedByteArray checksums,checkpoint;};
    std::map<String,PublishedModelIndex> published_models_;
    struct RegionRead {
        int64_t ticket=0,epoch=0;
        String asset;
        bool metadata=false,strict_checkpoint=false,survey=false; AABB survey_bounds;
        bool exclusion=false;TypedArray<AABB> exclusion_parts;
        bool model_render=false;
        Vector3i region;
        PackedByteArray expected,checkpoint;
    };
    mutable std::mutex read_mutex_;
    using ReadCheckpointKey = std::pair<String,String>; // asset (empty for blocks), hex digest
    std::map<ReadCheckpointKey,uint32_t> read_checkpoint_refs_;
    std::map<int64_t,ReadCheckpointKey> read_checkpoint_leases_;
    int read_checkpoint_lease_limit_=1024;
    int64_t read_next_lease_=1,read_checkpoint_busy_rejections_=0;
    bool checkpoint_sweep_active_=false;
    void release_checkpoint_ref_locked(const ReadCheckpointKey &key);
    std::condition_variable read_wake_;
    std::thread read_worker_;
    std::deque<RegionRead> read_pending_;
    std::deque<Dictionary> read_completed_;
    std::deque<Dictionary> model_read_completed_;
    std::deque<Dictionary> survey_read_completed_;
    std::map<int64_t,std::shared_ptr<ExclusionPageData>> exclusion_completed_;
    std::map<int64_t,std::shared_ptr<ModelRenderPageData>> model_render_completed_;
    std::map<int64_t,std::shared_ptr<const BlockMapRegionData>> block_survey_completed_;
    std::map<int64_t,std::shared_ptr<const ModelMapRegionData>> model_survey_completed_;
    Dictionary take_survey_read_locked(int64_t ticket,std::shared_ptr<ExclusionPageData> *page,std::shared_ptr<ModelRenderPageData> *render=nullptr);
    int64_t read_active_survey_ticket_=0;
    int64_t read_active_model_ticket_=0;
    bool read_discard_active_=false;
    bool read_running_=false,read_stopping_=false,read_active_=false;
    int read_request_limit_=0,read_outstanding_=0,read_high_requests_=0;
    int64_t read_byte_limit_=0,read_reserved_=0,read_high_bytes_=0,read_next_ticket_=1;
    int64_t read_cancelled_before_start_=0;
    int64_t read_accepted_=0,read_finished_=0,read_rejected_=0,read_starts_=0;
    void run_region_reads(Ref<NativeBlockRegionStore> store);
    int64_t request_read(const String &asset,Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch,bool metadata=false,bool strict_checkpoint=false,bool survey=false,const AABB &bounds=AABB(),bool exclusion=false,const TypedArray<AABB> &parts=TypedArray<AABB>(),bool model_render=false);
    Array poll_reads(int max_results,bool models);
    bool reference_in_file(const String &path,std::set<String> &keep,std::map<String,std::set<String>> &model_keep) const;
    bool retire_unreferenced();
protected:
    static void _bind_methods();
public:
    ~NativeRegionWorldArchive();
    Dictionary publication_profile() const {return publication_profile_.duplicate();}
    bool configure(const Ref<RefCounted> &archive,const Ref<NativeStructuresSnapshot> &codec,bool metadata_first=false,bool model_metadata_first=false,bool compact_initial=false);
    bool configure_public_cache(const Ref<RefCounted> &cache);
    // Bounds are canonical world coordinates; child owners quantize them.
    Dictionary session_records(Vector3i minimum,Vector3i maximum,int64_t record_limit);
    PackedByteArray read_session_record(const PackedByteArray &digest) const;
    bool acquire(const String &absolute_path,bool readonly=false);
    bool acquire_view(const String &absolute_path,const PackedByteArray &expected=PackedByteArray());
    Ref<NativeRegionWorldArchive> create_base_view(const Ref<RefCounted> &archive,const String &absolute_path,const PackedByteArray &expected) const;
    Ref<NativeRegionWorldArchive> create_source_view(const Ref<RefCounted> &archive,const PackedByteArray &expected=PackedByteArray());
    bool acquire_overlay(const String &absolute_path,const Ref<NativeRegionWorldArchive> &base);
    bool has_snapshot(const String &absolute_path) const {return archive_.is_valid()&&bool(archive_->call("has_snapshot",absolute_path));}
    PackedByteArray checkpoint_identity() const {return archive_.is_valid()?PackedByteArray(archive_->call("checkpoint_identity")):PackedByteArray();}
    void release();
    PackedByteArray encode(const Dictionary &sections) const;
    Dictionary decode(const PackedByteArray &bytes) const;
    Dictionary map_certificates() const;
    PackedByteArray read(const String &absolute_path) const;
    int64_t publish_sections(const String &absolute_path,const Dictionary &sections);
    int64_t publish(const String &absolute_path,const PackedByteArray &bytes);
    Dictionary storage_stats() const;
    Dictionary read_storage_region(Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint=PackedByteArray()) const;
    // Queue request/poll/stats calls never wait for the store's I/O mutex.
    // Lifecycle calls have one owner; release drains and joins before closing.
    bool start_region_reads(int request_limit=8,int64_t byte_limit=8*(2*1024*1024+96));
    int64_t request_region_read(Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch);
    int64_t request_model_region_read(const String &asset,Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch);
    // Strict reads certify membership in this checkpoint, never the active catalog.
    int64_t request_checkpoint_region_read(Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch);
    int64_t request_model_checkpoint_region_read(const String &asset,Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch);
    int64_t request_model_metadata(const String &asset,const PackedByteArray &checkpoint,int64_t epoch);
    bool configure_checkpoint_retention(int lease_limit);
    int64_t retain_read_checkpoint(const String &asset,const PackedByteArray &checkpoint);
    bool release_read_checkpoint(int64_t lease);
    Dictionary take_model_region_read(int64_t ticket);
    int64_t request_survey_region_read(Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch);
    int64_t request_model_survey_read(const String &asset,Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch,const AABB &bounds);
    Dictionary take_survey_region_read(int64_t ticket);
    int64_t request_model_render_read(const String &asset,Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch);
    Dictionary take_model_render_read(int64_t ticket,std::shared_ptr<ModelRenderPageData> &page);
    Dictionary take_model_render_region_read(int64_t ticket);
    Dictionary take_exclusion_read(int64_t ticket,std::shared_ptr<ExclusionPageData> &page);
    int64_t request_exclusion_read(const String &asset,Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint,int64_t epoch,const TypedArray<AABB> &parts);
    bool discard_survey_region_read(int64_t ticket);
    bool discard_model_region_read(int64_t ticket);
    Array poll_model_region_reads(int max_results=4);
    Array poll_region_reads(int max_results=4);
    void stop_region_reads();
    void join_region_reads();
    Dictionary region_read_stats() const;
    Dictionary published_region_index(int64_t after_revision=0) const;
    Dictionary published_model_index(const String &asset,int64_t after_revision=0,bool retain=false);
    bool validate_snapshot(const PackedByteArray &bytes) const {return codec_.is_valid()&&(codec_->validate_storage_snapshot(bytes)||(model_metadata_first_&&codec_->validate_bootstrap(bytes)));}
};
}
