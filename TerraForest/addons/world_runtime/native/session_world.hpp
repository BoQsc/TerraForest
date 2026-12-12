// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <map>
#include <set>
#include <mutex>
#include <condition_variable>
#include <vector>

namespace terraforest {
// Opaque public component products. Component owners decide disclosure and
// codecs; this layer never opens a host path supplied by a network peer.
// Disk/hash operations belong on the bootstrap I/O worker, not a scene tick.
class NativeSessionWorld : public godot::RefCounted {
    GDCLASS(NativeSessionWorld, godot::RefCounted)
    using Bytes = godot::PackedByteArray;
    struct Record {
        godot::String key,codec;
        uint32_t version=0,flags=0;
        int64_t size=0;
        Bytes digest;
        // Receiver-only hints, never serialized into the manifest.
        godot::String cache_id;
        bool known_absent=false;
    };
    struct Pending { void *handle=nullptr; int64_t size=0,expected=0; };
    mutable std::mutex mutex_;
    std::condition_variable source_idle_;
    int64_t source_reads_=0;
    int64_t product_reads_=0;
    // Per-cache I/O diagnostics only. No timing data enters the wire format.
    int64_t inventory_us_=0,inventory_files_=0,probe_us_=0,reused_bytes_=0,reused_records_=0,window_hits_=0;
    bool source_closing_=false;
    godot::String directory_;
    void *lease_=nullptr;
    Bytes manifest_id_;
    std::vector<Record> records_;
    std::map<godot::String,int64_t> expected_;
    std::map<godot::String,size_t> named_;
    std::map<godot::String,uint64_t> complete_;
    uint64_t publication_=0;
    std::map<godot::String,std::vector<size_t>> product_records_;
    std::set<size_t> missing_all_,missing_critical_;
    std::set<size_t> demanded_;
    Bytes root_digest_;
    std::map<godot::String,Pending> pending_;
    int64_t budget_=0,used_=0,rejected_=0;
    struct Reader {godot::Callable callable;int64_t bytes=0;};
    Bytes source_manifest_,regional_manifest_;
    static Bytes encode_views(const Bytes &world,int64_t epoch,int64_t watermark,const godot::Array &records,
                              const std::set<godot::String> &regional_keys,Bytes &regional);
    std::map<godot::String,Reader> source_readers_;
    static bool parse(const Bytes &bytes,std::vector<Record> &records);
    static godot::Dictionary anchor(const Bytes &bytes,const std::vector<Record> &records);
    void pause_records_locked();
    void mark_complete_locked(const godot::String &id,bool complete);
    void demand_locked(const godot::String &id);
    void close_locked();
    friend class NativeSessionTransfer;
    int64_t probe_window(const godot::Array &rows,std::set<godot::String> &hits);
    godot::Dictionary missing_window(int64_t maximum,bool critical_only,const std::set<godot::String> *scheduled) const;
protected:
    static void _bind_methods();
public:
    enum { PROFILE=1, WIRE_VERSION=3, CRITICAL=1, ROOT=2, MAX_RECORDS=16384,
           MAX_RECORD_BYTES=16*1024*1024, MAX_MANIFEST_BYTES=4*1024*1024,
           MAX_CHUNK_BYTES=1024, MAX_PENDING=8, MAX_SPAN_BYTES=4*MAX_CHUNK_BYTES,
           MESSAGE_HEADER=64, MAX_MESSAGE_BYTES=MESSAGE_HEADER+MAX_SPAN_BYTES };
    enum Message {MANIFEST_PART=1,REQUEST_RECORD=2,RECORD_PART=3,RECORD_ACK=4,RECORD_END=5,RECORD_COMMITTED=6,REQUEST_SMALL=7};
    static constexpr int SMALL_LIMIT=16;
    ~NativeSessionWorld();
    Bytes encode_manifest(const Bytes &world,int64_t epoch,int64_t watermark,const godot::Array &records) const;
    godot::Dictionary decode_manifest(const Bytes &bytes) const;
    godot::Dictionary inspect_manifest(const Bytes &bytes) const;
    bool prepare_source(const Bytes &world,int64_t epoch,int64_t watermark,const godot::Array &sources);
    Bytes source_manifest() const;
    Bytes regional_manifest() const;
    int64_t source_record_size(const Bytes &digest) const;
    Bytes read_source_record(const Bytes &digest);
    Bytes frame_message(int64_t kind,const Bytes &nonce,const Bytes &digest,int64_t offset,const Bytes &body) const;
    godot::Dictionary unframe_message(const Bytes &bytes) const;
    bool open_cache(const godot::String &absolute_directory,const Bytes &manifest,int64_t budget_bytes);
    godot::Dictionary missing_records(int64_t maximum=64,bool critical_only=false) const;
    bool request_named_products(const godot::PackedStringArray &keys);
    godot::Dictionary begin_record(const Bytes &digest);
    godot::Dictionary probe_record(const Bytes &digest);
    bool append_record(const Bytes &digest,int64_t offset,const Bytes &bytes);
    bool append_span(const Bytes &digest,int64_t offset,const Bytes &bytes);
    bool finish_record(const Bytes &digest);
    bool discard_record(const Bytes &digest);
    void pause_records();
    bool import_record(const Bytes &bytes);
    Bytes read_product(const Bytes &digest);
    bool has_product(const Bytes &digest) const;
    bool request_product(const Bytes &digest);
    Bytes read_named_product(const godot::String &key);
    godot::String root_archive_path() const;
    Bytes read_record(const Bytes &digest,int64_t offset,int64_t maximum=MAX_CHUNK_BYTES) const;
    godot::Dictionary state() const;
    void close();
};
}
