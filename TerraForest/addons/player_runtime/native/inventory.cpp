// SPDX-License-Identifier: 0BSD
#include "inventory.hpp"
#include <algorithm>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
namespace terraforest {
using namespace godot;
void NativePlayerInventory::_bind_methods() {
    ClassDB::bind_method(D_METHOD("clone_schema"),&NativePlayerInventory::clone_schema);
    ClassDB::bind_method(D_METHOD("schema_view","additional"),&NativePlayerInventory::schema_view,DEFVAL(Ref<NativePlayerInventory>()));
    ClassDB::bind_method(D_METHOD("exchange_water","slot","pour","revision","millilitres"),&NativePlayerInventory::exchange_water);
    ClassDB::bind_method(D_METHOD("exchange_bucket","slot","pour","revision","litres"),&NativePlayerInventory::exchange_bucket,DEFVAL(1));
    ClassDB::bind_method(D_METHOD("register_durable","item","maximum"),&NativePlayerInventory::register_durable);
    ClassDB::bind_method(D_METHOD("wear_tool","slot","amount","expected_revision"),&NativePlayerInventory::wear_tool);
    ClassDB::bind_method(D_METHOD("grant_durable","item","wear","expected_revision"),&NativePlayerInventory::grant_durable);
    ClassDB::bind_method(D_METHOD("register_item","item","limit"),&NativePlayerInventory::register_item);
    ClassDB::bind_method(D_METHOD("extend_catalog","rows"),&NativePlayerInventory::extend_catalog);
    ClassDB::bind_method(D_METHOD("snapshot"),&NativePlayerInventory::snapshot);
    ClassDB::bind_method(D_METHOD("get_revision"),&NativePlayerInventory::get_revision);
    ClassDB::bind_method(D_METHOD("grant","item","count","expected_revision"),&NativePlayerInventory::grant);
    ClassDB::bind_method(D_METHOD("grant_items","items","expected_revision"),&NativePlayerInventory::grant_items);
    ClassDB::bind_method(D_METHOD("can_receive","items","expected_revision"),&NativePlayerInventory::can_receive);
    ClassDB::bind_method(D_METHOD("exchange_items","costs","outputs","expected_revision"),&NativePlayerInventory::exchange_items);
    ClassDB::bind_method(D_METHOD("exchange_with","peer","costs","outputs","expected_revision","expected_peer_revision"),&NativePlayerInventory::exchange_with);
    ClassDB::bind_method(D_METHOD("transfer_items_to","peer","items","expected_revision","expected_peer_revision"),&NativePlayerInventory::transfer_items_to);
    ClassDB::bind_method(D_METHOD("consume","slot","count","expected_revision"),&NativePlayerInventory::consume);
    ClassDB::bind_method(D_METHOD("consume_items","costs","expected_revision"),&NativePlayerInventory::consume_items);
    ClassDB::bind_method(D_METHOD("can_afford","costs","expected_revision"),&NativePlayerInventory::can_afford);
    ClassDB::bind_method(D_METHOD("transfer","from","to","count","expected_revision"),&NativePlayerInventory::transfer);
    ClassDB::bind_method(D_METHOD("transfer_to","destination","slot","count","expected_source_revision","expected_destination_revision"),&NativePlayerInventory::transfer_to);
    ClassDB::bind_method(D_METHOD("restore","snapshot","expected_revision"),&NativePlayerInventory::restore);
    ClassDB::bind_method(D_METHOD("capture_storage_snapshot"),&NativePlayerInventory::capture_storage_snapshot);
    ClassDB::bind_method(D_METHOD("validate_snapshot","data"),&NativePlayerInventory::validate_snapshot);
    ClassDB::bind_method(D_METHOD("restore_storage_snapshot","data"),&NativePlayerInventory::restore_storage_snapshot);
    ClassDB::bind_method(D_METHOD("snapshot_view","data","view_revision"),&NativePlayerInventory::snapshot_view);
}
Ref<NativePlayerInventory> NativePlayerInventory::clone_schema() const {
    Ref<NativePlayerInventory> view;view.instantiate();view->limits=catalog();view->durability=durable_catalog();view->slot_limit=slot_limit;return view;
}
Ref<NativePlayerInventory> NativePlayerInventory::schema_view(const Ref<NativePlayerInventory> &additional) const {
    auto view=clone_schema();if(additional.is_null())return view;
    PackedInt64Array rows;
    for(const auto &[item,limit]:additional->catalog()){rows.append(item);rows.append(limit);rows.append(additional->max_durability(item));}
    return view->extend_catalog(rows)?view:Ref<NativePlayerInventory>();
}
Dictionary NativePlayerInventory::result(bool ok,const char *reason) const {
    Dictionary out;out["ok"]=ok;out["reason"]=reason;out["revision"]=revision;return out;
}
int64_t NativePlayerInventory::max_durability(int64_t item) const {
    auto found=durable_catalog().find(item);return found==durable_catalog().end()?0:found->second;
}
bool NativePlayerInventory::register_durable(int64_t item,int64_t maximum) {
    if(catalog_owner.is_valid()||revision||!limits.count(item)||limits.at(item)!=1||maximum<1||maximum>1000000)return false;
    durability[item]=maximum;return true;
}
Dictionary NativePlayerInventory::wear_tool(int64_t slot,int64_t amount,int64_t expected) {
    if(expected!=revision)return result(false,"stale_revision");
    if(slot<0||slot>=32||amount<1||amount>1000000||!max_durability(slots[slot].item))return result(false,"invalid_tool");
    auto &s=slots[slot];s.wear+=amount;bool broken=s.wear>=max_durability(s.item);
    if(broken)s={};++revision;auto out=result(true,"");out["broken"]=broken;return out;
}
bool NativePlayerInventory::register_item(int64_t item,int64_t limit) {
    if(catalog_owner.is_valid()||revision||item<=0||item>INT32_MAX||limit<1||limit>1000000||(water_container(item)&&limit!=1)||catalog().size()>=256||catalog().count(item))return false;
    limits[item]=limit;return true;
}
// Additive immutable contracts for live optional item packs. Schema owners are
// main-thread objects; shared containers observe the same published maps. Slot
// revisions/snapshot bytes stay unchanged. Preflight the complete bounded batch.
bool NativePlayerInventory::extend_catalog(const PackedInt64Array &rows) {
    if(catalog_owner.is_valid() || rows.size()%3 || rows.size()>3*256)return false;
    auto next_limits=limits,next_durability=durability;
    for(int64_t i=0;i<rows.size();i+=3) {
        const int64_t item=rows[i],limit=rows[i+1],maximum=rows[i+2];
        if(item<=0 || item>INT32_MAX || limit<1 || limit>1000000 || maximum<0 || maximum>1000000 || (maximum && limit!=1) || (water_container(item)&&limit!=1))return false;
        auto existing=next_limits.find(item),wear=next_durability.find(item);
        if(existing!=next_limits.end()) {
            if(existing->second!=limit || (wear==next_durability.end()?0:wear->second)!=maximum)return false;
        } else {
            if(next_limits.size()>=256)return false;
            next_limits.emplace(item,limit);if(maximum)next_durability.emplace(item,maximum);
        }
    }
    limits.swap(next_limits);durability.swap(next_durability);return true;
}

Dictionary NativePlayerInventory::snapshot() const {
    Dictionary out;out["schema"]=1;out["revision"]=revision;Array rows;
    for(auto s:slots){Dictionary row;row["item"]=s.item;row["count"]=s.count;row["wear"]=s.wear;row["water_ml"]=s.water_ml;row["water_capacity_ml"]=water_container(s.item)?WATER_CAPACITY_ML:0;row["durability"]=max_durability(s.item)-s.wear;row["max_durability"]=max_durability(s.item);rows.push_back(row);}
    out["slots"]=rows;out["capacity"]=slot_limit;return out;
}
Dictionary NativePlayerInventory::grant(int64_t item,int64_t count,int64_t expected) {
    if(expected!=revision)return result(false,"stale_revision");
    auto found=catalog().find(item);
    if(found==catalog().end()||count<=0)return result(false,"invalid_item_or_count");
    int64_t capacity=0;
    for(int index=0;index<slot_limit;index++){auto s=slots[index];if(!s.item||s.item==item)capacity+=found->second-s.count;}
    if(count>capacity)return result(false,"full");
    // Fill existing stacks first, then empty slots. Preflight makes this atomic.
    for(int pass=0;pass<2&&count;pass++)for(int index=0;index<slot_limit;index++) {auto &s=slots[index];
        if((pass==0&&s.item!=item)||(pass==1&&s.item))continue;
        int64_t amount=std::min(count,found->second-s.count);
        if(amount){s.item=item;s.water_ml=water_container(item)?(item-401)*1000:0;s.count+=amount;count-=amount;}
    }
    ++revision;return result(true,"");
}
Dictionary NativePlayerInventory::consume(int64_t slot,int64_t count,int64_t expected) {
    if(expected!=revision)return result(false,"stale_revision");
    if(slot<0||slot>=32||count<=0||count>slots[slot].count)return result(false,"invalid_count_or_slot");
    auto &s=slots[slot];s.count-=count;if(!s.count)s={};
    ++revision;return result(true,"");
}
Dictionary NativePlayerInventory::apply_grants(const PackedInt64Array &items,int64_t expected,bool commit) {
    if(expected!=revision)return result(false,"stale_revision");
    if(items.is_empty()||items.size()>64||items.size()%2)return result(false,"invalid_items");
    auto candidate=slots;
    for(int64_t i=0;i<items.size();i+=2){
        const int64_t item=items[i];int64_t count=items[i+1];
        auto found=catalog().find(item);
        if(found==catalog().end()||count<=0||count>32000000)return result(false,"invalid_item_or_count");
        // Stage at most 32 rows over 32 slots. Duplicate rows see the prior
        // staged result, without summing untrusted counts or allocating stacks.
        for(int pass=0;pass<2&&count;++pass)for(int index=0;index<slot_limit;index++){auto &slot=candidate[index];
            if((pass==0&&slot.item!=item)||(pass==1&&slot.item))continue;
            const int64_t amount=std::min(count,found->second-slot.count);
            if(amount){slot.item=item;slot.water_ml=water_container(item)?(item-401)*1000:0;slot.count+=amount;count-=amount;}
        }
        if(count){auto out=result(false,"full");out["item"]=item;out["missing_capacity"]=count;return out;}
    }
    if(commit){slots=candidate;++revision;}
    return result(true,"");
}
Dictionary NativePlayerInventory::grant_items(const PackedInt64Array &items,int64_t expected) { return apply_grants(items,expected,true); }
Dictionary NativePlayerInventory::can_receive(const PackedInt64Array &items,int64_t expected) { return apply_grants(items,expected,false); }
Dictionary NativePlayerInventory::exchange_items(const PackedInt64Array &costs,const PackedInt64Array &outputs,int64_t expected) {
    // These mutators are main-thread only and emit no callbacks. Retain the
    // bounded original state until both operations succeed; freed input slots
    // are available to outputs. Never expose intermediate revisions to callers.
    const auto original=slots;const int64_t original_revision=revision;
    Dictionary consumed=apply_costs(costs,expected,true);
    if(!bool(consumed["ok"]))return consumed;
    Dictionary granted=apply_grants(outputs,revision,true);
    if(!bool(granted["ok"])){
        slots=original;revision=original_revision;granted["revision"]=revision;return granted;
    }
    revision=original_revision+1;return result(true,"");
}
Dictionary NativePlayerInventory::exchange_with(const Ref<NativePlayerInventory> &peer,const PackedInt64Array &costs,const PackedInt64Array &outputs,int64_t expected,int64_t expected_peer) {
    if(peer.is_null()||peer.ptr()==this)return result(false,"invalid_peer");
    if(expected!=revision||expected_peer!=peer->revision)return result(false,"stale_revision");
    if(costs.is_empty()||outputs.is_empty()||costs.size()>64||outputs.size()>64||costs.size()%2||outputs.size()%2)return result(false,"invalid_exchange");
    // Commodity exchange only. Never discard wear or water metadata to sell an
    // equipment item. Both inventories commit together, without callbacks.
    for(const auto *items:{&costs,&outputs})for(int64_t i=0;i+1<items->size();i+=2) {
        int64_t item=(*items)[i];
        if(max_durability(item)||peer->max_durability(item)||water_container(item))return result(false,"non_commodity");
    }
    const auto original=slots,other=peer->slots;
    const int64_t own_revision=revision,other_revision=peer->revision;
    Dictionary first=exchange_items(costs,outputs,expected);
    if(!bool(first["ok"]))return first;
    Dictionary second=peer->exchange_items(outputs,costs,expected_peer);
    if(!bool(second["ok"])) {
        slots=original;peer->slots=other;revision=own_revision;peer->revision=other_revision;
        auto rejected=result(false,"peer_rejected");rejected["peer_reason"]=second["reason"];return rejected;
    }
    auto accepted=result(true,"");accepted["peer_revision"]=peer->revision;return accepted;
}
Dictionary NativePlayerInventory::transfer_items_to(const Ref<NativePlayerInventory> &peer,const PackedInt64Array &items,int64_t expected,int64_t expected_peer) {
    if(peer.is_null()||peer.ptr()==this)return result(false,"invalid_peer");
    if(expected!=revision||expected_peer!=peer->revision)return result(false,"stale_revision");
    if(items.is_empty()||items.size()>64||items.size()%2)return result(false,"invalid_items");
    // Aggregate commodity payment/refund across split stacks. The existing
    // slot transfer retains ownership of equipment and water metadata.
    for(int64_t i=0;i<items.size();i+=2)
        if(max_durability(items[i])||peer->max_durability(items[i])||water_container(items[i]))return result(false,"non_commodity");
    const auto original=slots,other=peer->slots;
    const int64_t own_revision=revision,other_revision=peer->revision;
    Dictionary consumed=apply_costs(items,expected,true);
    if(!bool(consumed["ok"]))return consumed;
    Dictionary granted=peer->apply_grants(items,expected_peer,true);
    if(!bool(granted["ok"])) {
        slots=original;peer->slots=other;revision=own_revision;peer->revision=other_revision;
        auto rejected=result(false,"peer_rejected");rejected["peer_reason"]=granted["reason"];return rejected;
    }
    auto accepted=result(true,"");accepted["peer_revision"]=peer->revision;return accepted;
}
Dictionary NativePlayerInventory::apply_costs(const PackedInt64Array &costs,int64_t expected,bool commit) {
    if(expected!=revision)return result(false,"stale_revision");
    if(costs.is_empty()||costs.size()>64||costs.size()%2)return result(false,"invalid_costs");
    // At most 32 item/count pairs and 32 slots; stage all deductions before
    // publishing. Duplicate item rows consume cumulatively without overflow.
    auto candidate=slots;
    for(int64_t i=0;i<costs.size();i+=2){
        const int64_t item=costs[i];int64_t remaining=costs[i+1];
        if(catalog().find(item)==catalog().end()||remaining<=0||remaining>32000000)return result(false,"invalid_item_or_count");
        for(auto &slot:candidate){
            if(slot.item!=item)continue;
            const int64_t amount=std::min(remaining,slot.count);
            remaining-=amount;slot.count-=amount;if(!slot.count)slot={};
            if(!remaining)break;
        }
        if(remaining){auto out=result(false,"insufficient_items");out["item"]=item;out["missing"]=remaining;return out;}
    }
    if(commit){slots=candidate;++revision;}
    return result(true,"");
}
Dictionary NativePlayerInventory::consume_items(const PackedInt64Array &costs,int64_t expected) { return apply_costs(costs,expected,true); }
Dictionary NativePlayerInventory::can_afford(const PackedInt64Array &costs,int64_t expected) { return apply_costs(costs,expected,false); }
Dictionary NativePlayerInventory::transfer(int64_t from,int64_t to,int64_t count,int64_t expected) {
    if(expected!=revision)return result(false,"stale_revision");
    if(from<0||from>=slot_limit||to<0||to>=slot_limit||from==to||count<=0||count>slots[from].count)return result(false,"invalid_transfer");
    auto &a=slots[from];auto &b=slots[to];
    if(b.item&&(b.item!=a.item||max_durability(a.item)||water_container(a.item))){
        if(count!=a.count)return result(false,"partial_swap");
        std::swap(a,b);
    }else{
        if(count>catalog().at(a.item)-b.count)return result(false,"stack_full");
        b.item=a.item;b.wear=a.wear;b.water_ml=a.water_ml;b.count+=count;a.count-=count;if(!a.count)a={};
    }
    ++revision;return result(true,"");
}
Dictionary NativePlayerInventory::transfer_to(const Ref<NativePlayerInventory> &destination,int64_t slot,int64_t count,int64_t expected_source,int64_t expected_destination) {
    // Main-thread authority operation. No signals/callbacks between the two
    // commits. Preflight rejects stale views and capacity/catalog mismatches;
    // failures preserve both contents AND revisions. Source reads are O(1),
    // destination grant visits at most 32 fixed slots (no world-size scan).
    auto *target=destination.ptr();
    if(!target||target==this)return result(false,"invalid_destination");
    if(expected_source!=revision||expected_destination!=target->revision)return result(false,"stale_revision");
    if(slot<0||slot>=32||count<=0||count>slots[slot].count)return result(false,"invalid_count_or_slot");
    const int64_t item=slots[slot].item;
    if(max_durability(item)!=target->max_durability(item))return result(false,"durability_schema_mismatch");
    int target_slot=-1;
    if(max_durability(item)||water_container(item))for(int i=0;i<target->slot_limit;++i)if(!target->slots[i].item){target_slot=i;break;}
    Dictionary granted=target->grant(item,count,expected_destination);
    if(!bool(granted["ok"])) {
        Dictionary failed=result(false,"destination_rejected");failed["detail"]=granted["reason"];return failed;
    }
    if(target_slot>=0){target->slots[target_slot].wear=slots[slot].wear;target->slots[target_slot].water_ml=slots[slot].water_ml;}
    auto &source=slots[slot];source.count-=count;if(!source.count)source={};
    ++revision;
    Dictionary completed=result(true,"");completed["destination_revision"]=target->revision;
    completed["item"]=item;completed["count"]=count;return completed;
}
Dictionary NativePlayerInventory::restore(const Dictionary &data,int64_t expected) {
    if(expected!=revision)return result(false,"stale_revision");
    Variant schema=data.get("schema",Variant()),raw=data.get("slots",Variant());
    if(schema.get_type()!=Variant::INT||int64_t(schema)!=1||raw.get_type()!=Variant::ARRAY)return result(false,"invalid_snapshot");
    Array rows=raw;if(rows.size()!=32)return result(false,"invalid_snapshot");
    std::array<Stack,32> candidate{};
    for(int i=0;i<32;i++) {
        if(rows[i].get_type()!=Variant::DICTIONARY)return result(false,"invalid_snapshot");
        Dictionary row=rows[i];Variant item=row.get("item",Variant()),count=row.get("count",Variant());
        if(item.get_type()!=Variant::INT||count.get_type()!=Variant::INT)return result(false,"invalid_snapshot");
        int64_t id=item,n=count;
        if((id==0&&n!=0)||(id!=0&&(catalog().find(id)==catalog().end()||n<=0||n>catalog().at(id))))return result(false,"invalid_snapshot");
        Variant wear=row.get("wear",int64_t(0));
        if(wear.get_type()!=Variant::INT)return result(false,"invalid_wear");
        int64_t w=wear;
        if(w<0||(w>0&&(!max_durability(id)||w>=max_durability(id))))return result(false,"invalid_wear");
        Variant water=row.get("water_ml",water_container(id)?(id-401)*1000:int64_t(0));
        if(water.get_type()!=Variant::INT)return result(false,"invalid_water");
        int64_t ml=water;
        if(ml<0||ml>WATER_CAPACITY_ML||(!water_container(id)&&ml)||(water_container(id)&&n!=1))return result(false,"invalid_water");
        candidate[i]={id,n,w,ml};
    }
    slots=candidate;++revision;return result(true,"");
}
Dictionary NativePlayerInventory::grant_durable(int64_t item,int64_t wear,int64_t expected){
    if(expected!=revision)return result(false,"stale_revision");
    auto limit=catalog().find(item);int64_t maximum=max_durability(item);
    if(limit==catalog().end()||limit->second!=1||!maximum||wear<0||wear>=maximum)return result(false,"invalid_wear");
    for(int i=0;i<slot_limit;++i)if(!slots[i].item){slots[i]={item,1,wear,0};++revision;return result(true,"");}
    return result(false,"inventory_full");
}
namespace {
uint32_t read_u32(const uint8_t *p) {
    return uint32_t(p[0])|(uint32_t(p[1])<<8)|(uint32_t(p[2])<<16)|(uint32_t(p[3])<<24);
}
void write_u32(uint8_t *p,uint32_t n) {
    for(int b=0;b<4;++b)p[b]=uint8_t(n>>(8*b));
}
}
PackedByteArray NativePlayerInventory::capture_storage_snapshot() const {
    PackedByteArray data;data.resize(520);data.encode_u32(0,0x33564654);data.encode_u32(4,32);
    for(int i=0;i<32;++i){data.encode_u32(8+i*16,slots[i].item);data.encode_u32(12+i*16,slots[i].count);data.encode_u32(16+i*16,slots[i].wear);data.encode_u32(20+i*16,slots[i].water_ml);}return data;
}
bool NativePlayerInventory::validate_snapshot(const PackedByteArray &data) const {
    const int stride=data.size()==264?8:(data.size()==392?12:(data.size()==520?16:0));
    if(!stride||data.decode_u32(0)!=(stride==8?0x31564654u:(stride==12?0x32564654u:0x33564654u))||data.decode_u32(4)!=32)return false;
    for(int i=0;i<32;++i){
        auto id=data.decode_u32(8+i*stride),n=data.decode_u32(12+i*stride),w=stride==8?0:data.decode_u32(16+i*stride);
        auto found=catalog().find(id);
        if(id==0 ? n!=0 : found==catalog().end()||n==0||n>found->second)return false;
        if(w&&(!max_durability(id)||w>=max_durability(id)))return false;
        uint64_t ml=stride==16?data.decode_u32(20+i*stride):(water_container(id)?(id-401)*1000:0);
        if(ml>WATER_CAPACITY_ML||(!water_container(id)&&ml)||(water_container(id)&&n!=1))return false;
    }return true;
}
bool NativePlayerInventory::restore_storage_snapshot(const PackedByteArray &data) {
    if(!validate_snapshot(data))return false;const int stride=data.size()==264?8:(data.size()==392?12:16);
    for(int i=0;i<32;++i){int64_t id=data.decode_u32(8+i*stride);
        slots[i]={id,data.decode_u32(12+i*stride),stride==8?0:data.decode_u32(16+i*stride),stride==16?data.decode_u32(20+i*stride):(water_container(id)?(id-401)*1000:0)};}
    ++revision;return true;
}
Ref<NativePlayerInventory> NativePlayerInventory::snapshot_view(const PackedByteArray &data,int64_t view_revision) {
    if(view_revision<0||!validate_snapshot(data))return {};
    Ref<NativePlayerInventory> view;view.instantiate();
    view->catalog_owner=catalog_owner.is_valid()?catalog_owner:Ref<NativePlayerInventory>(this);
    if(!view->restore_storage_snapshot(data))return {};
    view->revision=view_revision;return view;
}
bool NativePlayerInventory::exchange_water(int64_t slot,bool pour,int64_t expected,int64_t millilitres){
    if(expected!=revision||slot<0||slot>=32||millilitres<1||millilitres>WATER_CAPACITY_ML)return false;
    auto &s=slots[slot];if(s.count!=1||!water_container(s.item)||!catalog().count(401))return false;
    if(pour?millilitres>s.water_ml:millilitres>WATER_CAPACITY_ML-s.water_ml)return false;
    s.water_ml+=pour?-millilitres:millilitres;s.item=401;++revision;return true;
}
bool NativePlayerInventory::exchange_bucket(int64_t slot,bool pour,int64_t expected,int64_t litres){
    // Legacy litre API remains compatible, but may never reinterpret metadata.
    if(expected!=revision||slot<0||slot>=32||litres<1||litres>10)return false;
    auto &s=slots[slot];if(s.count!=1||!water_container(s.item)||s.water_ml!=(s.item-401)*1000)return false;
    const int64_t next=s.item+(pour?-litres:litres);if(next<401||next>411||!catalog().count(next))return false;
    s.item=next;s.water_ml=(next-401)*1000;++revision;return true;
}
}
