#include "block_prefab.hpp"
#include "block_word.hpp"
#include "map_material.hpp"
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <algorithm>
#include <tuple>
#include <map>
#include <cmath>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace terraforest {
static uint32_t frontage_choice(uint32_t seed,int ordinal,int count) {
    uint32_t h=seed^uint32_t(ordinal+1)*0x9e3779b9u;
    h^=h>>16;h*=0x85ebca6bu;h^=h>>13;h*=0xc2b2ae35u;h^=h>>16;
    return h%uint32_t(count);
}
void NativeBlockPrefab::_bind_methods() {
    ClassDB::bind_method(D_METHOD("survey_surface"),&NativeBlockPrefab::survey_surface);
    ClassDB::bind_method(D_METHOD("interior_light_sites","room_offset"),&NativeBlockPrefab::interior_light_sites,DEFVAL(0));
    ClassDB::bind_method(D_METHOD("plan_paving","roads","access"),&NativeBlockPrefab::plan_paving,DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("layout_counts","sources","lots_per_side","seed","streets"),&NativeBlockPrefab::layout_counts);
    ClassDB::bind_method(D_METHOD("configure","records"),&NativeBlockPrefab::configure);
    ClassDB::bind_method(D_METHOD("compose","sources","placements"),&NativeBlockPrefab::compose);
    ClassDB::bind_method(D_METHOD("compose_frontage","sources","lots_per_side","street_width","gap","seed"),&NativeBlockPrefab::compose_frontage);
    ClassDB::bind_method(D_METHOD("compose_settlement","sources","lots_per_side","street_width","gap","seed","streets"),&NativeBlockPrefab::compose_settlement);
    ClassDB::bind_method(D_METHOD("set_records","records"),&NativeBlockPrefab::set_records);
    ClassDB::bind_method(D_METHOD("get_records"),&NativeBlockPrefab::get_records);
    ClassDB::bind_method(D_METHOD("get_cell_count"),&NativeBlockPrefab::get_cell_count);
    ClassDB::bind_method(D_METHOD("get_material_counts"),&NativeBlockPrefab::get_material_counts);
    ClassDB::bind_method(D_METHOD("get_bounds"),&NativeBlockPrefab::get_bounds);
    ClassDB::bind_method(D_METHOD("placement_bounds","origin","quarter_turns"),&NativeBlockPrefab::placement_bounds);
    ClassDB::bind_method(D_METHOD("foundation_samples","origin","quarter_turns","max_base_y"),&NativeBlockPrefab::foundation_samples);
    ClassDB::bind_method(D_METHOD("clearance_sample_count"),&NativeBlockPrefab::clearance_sample_count);
    ClassDB::bind_method(D_METHOD("clearance_samples","origin","quarter_turns","offset","limit","surface_band"),&NativeBlockPrefab::clearance_samples,DEFVAL(0));
    ClassDB::bind_method(D_METHOD("terrain_surface_sample_count","surface_band"),&NativeBlockPrefab::terrain_surface_sample_count,DEFVAL(0));
    ClassDB::bind_method(D_METHOD("get_covered_cells"),&NativeBlockPrefab::get_covered_cells);
    ClassDB::bind_method(D_METHOD("set_covered_cells","cells"),&NativeBlockPrefab::set_covered_cells);
    ClassDB::bind_method(D_METHOD("terrain_cover_sample_count","surface_band"),&NativeBlockPrefab::terrain_cover_sample_count,DEFVAL(0));
    ClassDB::bind_method(D_METHOD("terrain_cover_samples","origin","quarter_turns","offset","limit","surface_band"),&NativeBlockPrefab::terrain_cover_samples,DEFVAL(0));
    ClassDB::bind_method(D_METHOD("terrain_surface_samples","origin","quarter_turns","offset","limit","surface_band"),&NativeBlockPrefab::terrain_surface_samples,DEFVAL(0));
    ClassDB::bind_method(D_METHOD("terrain_surface_clearance","origin","quarter_turns","surface_band","merge_rows"),&NativeBlockPrefab::terrain_surface_clearance,DEFVAL(0),DEFVAL(false));
    ClassDB::bind_method(D_METHOD("configure_model_attachments","attachments"),&NativeBlockPrefab::configure_model_attachments);
    ClassDB::bind_method(D_METHOD("set_model_attachments","attachments"),&NativeBlockPrefab::set_model_attachments);
    ClassDB::bind_method(D_METHOD("get_model_attachments"),&NativeBlockPrefab::get_model_attachments);
    ClassDB::bind_method(D_METHOD("configure_attachment_envelope","box"),&NativeBlockPrefab::configure_attachment_envelope);
    ClassDB::bind_method(D_METHOD("set_attachment_envelope","box"),&NativeBlockPrefab::set_attachment_envelope);
    ClassDB::bind_method(D_METHOD("get_attachment_envelope"),&NativeBlockPrefab::get_attachment_envelope);
    ADD_PROPERTY(PropertyInfo(Variant::AABB,"attachment_envelope"),"set_attachment_envelope","get_attachment_envelope");
    ADD_PROPERTY(PropertyInfo(Variant::PACKED_INT32_ARRAY,"records"),"set_records","get_records");
    ADD_PROPERTY(PropertyInfo(Variant::PACKED_INT32_ARRAY,"covered_cells",PROPERTY_HINT_NONE,"",PROPERTY_USAGE_STORAGE),"set_covered_cells","get_covered_cells");
    ADD_PROPERTY(PropertyInfo(Variant::ARRAY,"model_attachments"),"set_model_attachments","get_model_attachments");
}
Dictionary NativeBlockPrefab::survey_surface() const {
    std::map<std::pair<int,int>,PrefabCell> columns;
    for(const auto &cell:cells){
        auto key=std::make_pair(cell.x,cell.z);auto found=columns.find(key);
        if(found==columns.end()||cell.y>found->second.y)columns[key]=cell;
    }
    PackedVector3Array points;PackedColorArray colors;
    for(const auto &entry:columns){const auto &cell=entry.second;points.push_back(Vector3(cell.x+.5,cell.y+1,cell.z+.5));colors.push_back(block_map_material(block_render_material(cell.word)));}
    Dictionary result;result["points"]=points;result["colors"]=colors;return result;
}
namespace {
bool valid_attachments(const Array &items) {
    if(items.size()>4096)return false;
    for(int i=0;i<items.size();++i) {
        if(items[i].get_type()!=Variant::DICTIONARY)return false;
        const Dictionary item=items[i];
        if(item.size()!=2||!item.has("model")||!item.has("transform")||item["model"].get_type()!=Variant::STRING||item["transform"].get_type()!=Variant::TRANSFORM3D)return false;
        const String key=item["model"];
        if(key.is_empty()||key.length()>128)return false;
        // Legacy slash keys and namespaced package IDs are opaque identities.
        // Do not admit dot path components into the legacy slash form.
        if(key.contains(".")&&key.contains("/"))return false;
        for(int j=0;j<key.length();++j) {
            const char32_t c=key[j];
            if(!((c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='/'||c=='_'||c=='-'||c=='.'))return false;
        }
        const Transform3D pose=item["transform"];
        for(int axis=0;axis<3;++axis) {
            if(!std::isfinite(pose.origin[axis])||std::abs(pose.origin[axis])>4096)return false;
            for(int col=0;col<3;++col)if(!std::isfinite(pose.basis[axis][col])||std::abs(pose.basis[axis][col])>64)return false;
        }
        if(std::abs(pose.basis.determinant())<0.000001)return false;
    }
    return true;
}
}
namespace {
bool valid_envelope(const AABB &box) {
    if(box==AABB())return true;
    for(int a=0;a<3;++a)if(!std::isfinite(box.position[a])||!std::isfinite(box.size[a])||box.size[a]<=0||box.position[a]<-4095||box.get_end()[a]>4096)return false;
    return true;
}
}
bool NativeBlockPrefab::configure_attachment_envelope(AABB box) {
    if(!valid_envelope(box))return false;
    if(box==attachment_envelope)return true;
    attachment_envelope=box;++definition_revision;emit_changed();return true;
}
void NativeBlockPrefab::set_attachment_envelope(AABB box) {
    ERR_FAIL_COND_MSG(!configure_attachment_envelope(box),"Invalid attachment envelope; previous bounds preserved");
}
bool NativeBlockPrefab::configure_model_attachments(const Array &items) {
    if(!valid_attachments(items))return false;
    model_attachments=items.duplicate(true);++definition_revision;emit_changed();return true;
}
void NativeBlockPrefab::set_model_attachments(const Array &items) {
    ERR_FAIL_COND_MSG(!configure_model_attachments(items),"Invalid prefab model attachments; previous attachments preserved");
}
Array NativeBlockPrefab::get_model_attachments() const { return model_attachments.duplicate(true); }
bool NativeBlockPrefab::configure(const PackedInt32Array &records) { return configure_impl(records,true); }
bool NativeBlockPrefab::configure_impl(const PackedInt32Array &records,bool notify) {
    if(records.size()%4||records.size()>4*262144)return false;
    std::vector<PrefabCell> staged;
    staged.reserve(records.size()/4);
    Vector3 lo(4096,4096,4096),hi(-4096,-4096,-4096);
    for(int64_t i=0;i<records.size();i+=4) {
        int x=records[i],y=records[i+1],z=records[i+2],w=records[i+3];
        if(x<-4095||x>4095||y<-4095||y>4095||z<-4095||z>4095||w==0||!valid_block_word(w))return false;
        staged.push_back({x,y,z,w});
        for(int a=0;a<3;a++) {lo[a]=std::min(lo[a],float(records[i+a]));hi[a]=std::max(hi[a],float(records[i+a]+1));}
    }
    auto less=[](const PrefabCell &a,const PrefabCell &b){return std::tie(a.x,a.y,a.z)<std::tie(b.x,b.y,b.z);};
    std::sort(staged.begin(),staged.end(),less);
    for(size_t i=1;i<staged.size();i++)if(!less(staged[i-1],staged[i]))return false;
    // Compute once on authoring changes, not by scanning every floor per preview.
    // Each occupied X/Z column contributes its lowest cell, including stepped bases.
    std::map<std::pair<int,int>,PrefabCell> columns;
    std::map<std::pair<int,int>,int> tops;
    for(const auto &c:staged) {
        auto key=std::make_pair(c.x,c.z);
        auto found=columns.find(key);
        if(found==columns.end()||c.y<found->second.y)columns[key]=c;
        auto top=tops.find(key);
        if(top==tops.end()||c.y>top->second)tops[key]=c.y;
    }
    std::vector<PrefabCell> footprint;footprint.reserve(columns.size());
    for(const auto &entry:columns)footprint.push_back(entry.second);
    std::vector<ClearanceColumn> clearance;int64_t count=0;
    for(const auto &entry:columns) {
        const auto &c=entry.second;
        int low=std::max(1,c.y),high=tops[entry.first];
        if(high<low)continue;
        count+=high-low+1;
        clearance.push_back({c.x,c.z,low,high,count});
    }
    clearance_columns=std::move(clearance);
    foundation_columns=std::move(footprint);
    std::fill(std::begin(material_counts),std::end(material_counts),0);
    for(const auto &cell:staged)++material_counts[block_material(cell.word)];
    ++definition_revision;model_attachments.clear();covered_cells.clear();
    cells=std::move(staged);bounds=cells.empty()?AABB():AABB(lo,hi-lo);if(notify)emit_changed();return true;
}
PackedInt64Array NativeBlockPrefab::get_material_counts() const {
    PackedInt64Array out;out.resize(4);
    for(int i=0;i<4;++i)out.set(i,material_counts[i]);
    return out;
}
PackedVector3Array NativeBlockPrefab::foundation_samples(Vector3i origin,int turns,int max_base_y) const {
    PackedVector3Array out;
    if(turns<0||turns>3||max_base_y<-4095||max_base_y>4095)return out;
    for(int a=0;a<3;++a)if(origin[a]<-1044480||origin[a]>1044480)return out;
    int count=0;
    for(const auto &c:foundation_columns)if(c.y<=max_base_y)++count;
    out.resize(count);int i=0;
    for(const auto &c:foundation_columns) {
        // The author/planner explicitly selects the foundation band; roof eaves
        // and balconies must not become artificial ground-support requirements.
        if(c.y>max_base_y)continue;
        int x=c.x,z=c.z;
        for(int r=0;r<turns;++r){int old=x;x=-z;z=old;}
        // Cell-centred probe 0.25 m below the base. Sampling is a site-screening
        // input, not a proof that arbitrary slopes/overhangs are structurally safe.
        out.set(i++,Vector3(origin.x+x+0.5f,origin.y+c.y-0.25f,origin.z+z+0.5f));
    }
    return out;
}
PackedVector3Array NativeBlockPrefab::clearance_samples(Vector3i origin,int turns,int64_t offset,int limit,int surface_band) const {
    PackedVector3Array out;
    if(turns<0||turns>3||offset<0||limit<1||limit>512||surface_band<0||surface_band>32||offset>=clearance_sample_count())return out;
    for(int a=0;a<3;++a)if(origin[a]<-1044480||origin[a]>1044480)return out;
    const int count=int(std::min(int64_t(limit),clearance_sample_count()-offset));out.resize(count);
    auto column=std::upper_bound(clearance_columns.begin(),clearance_columns.end(),offset,
        [](int64_t value,const ClearanceColumn &c){return value<c.end;});
    for(int i=0;i<count;i++,offset++) {
        while(offset>=column->end)++column;
        int x=column->x,z=column->z;
        for(int r=0;r<turns;r++){int old=x;x=-z;z=old;}
        int y=column->high-int(column->end-1-offset);
        if(surface_band>0&&y<surface_band){
            const PrefabCell key{column->x,y,column->z,0};
            auto found=std::lower_bound(cells.begin(),cells.end(),key,[](const PrefabCell &first,const PrefabCell &second){return std::tie(first.x,first.y,first.z)<std::tie(second.x,second.y,second.z);});
            const bool wall=found!=cells.end()&&found->x==key.x&&found->y==key.y&&found->z==key.z&&block_shape(found->word)==1;
            if(column->low>=surface_band-1||wall)y=surface_band;
        }
        out.set(i,Vector3(origin.x+x+0.5f,origin.y+y+0.5f,origin.z+z+0.5f));
    }
    return out;
}
void NativeBlockPrefab::set_records(const PackedInt32Array &records) {
    ERR_FAIL_COND_MSG(!configure(records),"Invalid block prefab records; previous asset preserved");
}
bool NativeBlockPrefab::compose(const Array &sources,const PackedInt32Array &placements) {
    // Each placement is [source index, x, y, z, quarter turns]. Flatten once in
    // native code; the resulting asset uses the existing chunked world pipeline.
    if(sources.is_empty()||sources.size()>256||placements.is_empty()||placements.size()%5||placements.size()>4096*5)return false;
    std::vector<Ref<NativeBlockPrefab>> assets;
    for(int64_t i=0;i<sources.size();++i) {
        if(sources[i].get_type()!=Variant::OBJECT)return false;
        Ref<NativeBlockPrefab> asset=sources[i];
        if(asset.is_null()||asset->cells.empty())return false;
        assets.push_back(asset);
    }
    int64_t count=0;
    for(int64_t i=0;i<placements.size();i+=5) {
        int index=placements[i],turns=placements[i+4];
        if(index<0||index>=int(assets.size())||turns<0||turns>3)return false;
        count+=assets[index]->cells.size();
        if(count>262144)return false;
    }
    PackedInt32Array records;records.resize(count*4);int64_t at=0;
    for(int64_t i=0;i<placements.size();i+=5) {
        const int turns=placements[i+4];
        for(const auto &c:assets[placements[i]]->cells) {
            int64_t x=c.x,y=int64_t(c.y)+placements[i+2],z=c.z;
            for(int r=0;r<turns;++r){int64_t old=x;x=-z;z=old;}
            x+=placements[i+1];z+=placements[i+3];
            if(x<-4095||x>4095||y<-4095||y>4095||z<-4095||z>4095)return false;
            records.set(at++,int32_t(x));records.set(at++,int32_t(y));records.set(at++,int32_t(z));
            records.set(at++,yaw_block(c.word,turns));
        }
    }
    AABB composed_envelope;bool has_envelope=false;
    Array attached;
    for(int64_t i=0;i<placements.size();i+=5) {
        const AABB source_bounds=assets[placements[i]]->placement_bounds(Vector3i(placements[i+1],placements[i+2],placements[i+3]),placements[i+4]);
        composed_envelope=has_envelope?composed_envelope.merge(source_bounds):source_bounds;has_envelope=true;
        if(!valid_envelope(composed_envelope))return false;
        const Array &source=assets[placements[i]]->model_attachments;
        if(attached.size()+source.size()>4096)return false;
        Vector3 x_axis(1,0,0),z_axis(0,0,1);
        for(int r=0;r<placements[i+4];++r) {
            x_axis=Vector3(-x_axis.z,0,x_axis.x);z_axis=Vector3(-z_axis.z,0,z_axis.x);
        }
        const Basis rotation(x_axis,Vector3(0,1,0),z_axis);
        // Blocks rotate integer cell addresses around their centres. Apply the
        // same half-cell correction to continuous model transforms.
        const Vector3 half(0.5,0,0.5);
        const Transform3D placement(rotation,Vector3(placements[i+1],placements[i+2],placements[i+3])+half-rotation.xform(half));
        for(int j=0;j<source.size();++j) {
            Dictionary item=Dictionary(source[j]).duplicate(true);
            const Transform3D pose=item["transform"];
            item["transform"]=placement*pose;attached.append(item);
        }
    }
    if(!valid_attachments(attached))return false;
    // configure rejects any duplicated cells and commits only after validation;
    // this remains safe when this resource also occurs among the sources.
    if(!configure_impl(records,false))return false;
    model_attachments=attached;attachment_envelope=composed_envelope;emit_changed();return true;
}
Dictionary NativeBlockPrefab::layout_counts(const Array &sources,int64_t lots,int64_t seed,int64_t streets) const {
    Dictionary result;result["ok"]=false;result["reason"]="Select valid sources, 1-64 lots and 1-8 streets";
    if(sources.is_empty()||sources.size()>256||lots<1||lots>64||streets<1||streets>8||seed<0||seed>0xffffffffLL)return result;
    std::vector<Ref<NativeBlockPrefab>> assets;
    for(int i=0;i<sources.size();++i){
        if(sources[i].get_type()!=Variant::OBJECT)return result;
        Ref<NativeBlockPrefab> asset=sources[i];
        if(asset.is_null()||asset->cells.empty())return result;
        assets.push_back(asset);
    }
    int64_t blocks=0,models=0;
    for(int row=0;row<streets;++row)for(int ordinal=0;ordinal<lots*2;++ordinal){
        const auto &asset=assets[frontage_choice(uint32_t(seed)+uint32_t(row)*0x9e3779b9u,ordinal,int(assets.size()))];
        blocks+=asset->cells.size();models+=asset->model_attachments.size();
    }
    const bool ok=blocks<=262144&&models<=4096;
    result["ok"]=ok;result["blocks"]=blocks;result["models"]=models;result["buildings"]=lots*2*streets;
    result["reason"]=blocks>262144?"Layout exceeds 262144 blocks; reduce buildings or streets":models>4096?"Layout exceeds 4096 attached objects; reduce buildings or streets":"";
    return result;
}
bool NativeBlockPrefab::compose_frontage(const Array &sources,int64_t lots,int64_t street,int64_t gap,int64_t seed) {
    // v1: paired lots on a straight street; authored prefab fronts face +Z.
    // Derive each choice from its ordinal, not an advancing global RNG.
    if(sources.is_empty()||sources.size()>256||lots<1||lots>64||street<4||street>64||street%2||gap<1||gap>32||seed<0||seed>0xffffffffLL)return false;
    std::vector<Ref<NativeBlockPrefab>> assets;
    for(int i=0;i<sources.size();++i){
        if(sources[i].get_type()!=Variant::OBJECT)return false;
        Ref<NativeBlockPrefab> asset=sources[i];
        if(asset.is_null()||asset->cells.empty())return false;
        assets.push_back(asset);
    }
    PackedInt32Array placements;placements.resize(lots*2*5);
    int x=0,at=0;int64_t total=0;
    for(int lot=0;lot<lots;++lot){
        int width=0;
        for(int side=0;side<2;++side){
            int index=int(frontage_choice(uint32_t(seed),lot*2+side,int(assets.size()))),turns=side*2;
            total+=assets[index]->cells.size();if(total>262144)return false;
            AABB b=assets[index]->placement_bounds(Vector3i(),turns);
            int z=side==0?-int(street/2+gap)-int(b.get_end().z):int(street/2+gap)-int(b.position.z);
            placements.set(at++,index);placements.set(at++,x-int(b.position.x));
            placements.set(at++,-int(b.position.y));placements.set(at++,z);placements.set(at++,turns);
            width=std::max(width,int(b.size.x));
        }
        x+=width+int(gap);
    }
    return compose(sources,placements); // Existing transactional cell validation.
}
bool NativeBlockPrefab::compose_settlement(const Array &sources,int64_t lots,int64_t street,int64_t gap,int64_t seed,int64_t streets) {
    if(streets<2||streets>8||seed<0||seed>0xffffffffLL)return false;
    Array rows;PackedInt32Array placements;PackedVector3Array centers;
    int64_t total=0;int next_z=0;AABB combined;
    for(int i=0;i<streets;++i) {
        Ref<NativeBlockPrefab> row;row.instantiate();
        const uint32_t row_seed=uint32_t(seed)+uint32_t(i)*0x9e3779b9u;
        if(!row->compose_frontage(sources,lots,street,gap,row_seed))return false;
        total+=row->get_cell_count();if(total>262144)return false;
        const AABB b=row->get_bounds();
        const int offset=i==0?0:next_z-int(b.position.z);
        AABB placed=b;placed.position.z+=offset;
        combined=i==0?placed:combined.merge(placed);
        next_z=int(placed.get_end().z)+int(gap);
        rows.push_back(row);
        placements.append(i);placements.append(0);placements.append(0);placements.append(offset);placements.append(0);
        centers.append(Vector3(0,0,offset));
    }
    // Connect the ends outside every building envelope; all streets share one
    // grade. Runtime terrain validation remains the site's responsibility.
    const real_t left=combined.position.x-real_t(gap+street/2);
    const real_t right=combined.get_end().x+real_t(gap+street/2);
    PackedVector3Array roads;
    for(int i=0;i<streets;++i){roads.append(Vector3(left,0,centers[i].z));roads.append(Vector3(right,0,centers[i].z));}
    roads.append(Vector3(left,0,centers[0].z));roads.append(Vector3(left,0,centers[streets-1].z));
    roads.append(Vector3(right,0,centers[0].z));roads.append(Vector3(right,0,centers[streets-1].z));
    if(!compose(rows,placements))return false;
    set_meta("frontage_version",2);set_meta("street_width",street);set_meta("street_lines",roads);
    set_meta("settlement_streets",streets);
    return true;
}
PackedInt32Array NativeBlockPrefab::get_records() const {
    PackedInt32Array out;out.resize(cells.size()*4);int i=0;
    for(const auto &c:cells) {out.set(i++,c.x);out.set(i++,c.y);out.set(i++,c.z);out.set(i++,c.word);}
    return out;
}
AABB NativeBlockPrefab::placement_bounds(Vector3i origin,int turns) const {
    if(turns<0||turns>3||(cells.empty()&&model_attachments.is_empty()))return AABB();
    const AABB complete=get_bounds();
    Vector3 lo=complete.position,hi=complete.get_end();
    // Integer cell rotation about the centre of local cell (0,0,0).
    for(int r=0;r<turns;r++) {Vector3 old=lo;lo=Vector3(1-hi.z,lo.y,old.x);hi=Vector3(1-old.z,hi.y,hi.x);}
    return AABB(Vector3(origin)+lo,hi-lo);
}
}
