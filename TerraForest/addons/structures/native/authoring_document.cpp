// SPDX-License-Identifier: 0BSD
#include "authoring_document.hpp"
#include "block_world.hpp"
#include "block_word.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <algorithm>
#include <cmath>
#include <map>
#include <set>
#include <tuple>

namespace terraforest {
namespace {
constexpr int LIMIT=1024*1024;
using Key=std::tuple<int,int,int>;
uint32_t checksum(const uint8_t *bytes,int64_t count) {uint32_t h=2166136261u;for(int64_t i=0;i<count;++i)h=(h^bytes[i])*16777619u;return h;}
void word(uint8_t *bytes,uint32_t value) {for(int i=0;i<4;++i)bytes[i]=uint8_t(value>>(i*8));}
uint32_t word(const uint8_t *bytes) {uint32_t value=0;for(int i=0;i<4;++i)value|=uint32_t(bytes[i])<<(i*8);return value;}
bool finite_box(AABB b,bool allow_empty=true) {
    if(allow_empty&&b==AABB())return true;
    for(int a=0;a<3;++a)if(!std::isfinite(b.position[a])||!std::isfinite(b.size[a])||b.size[a]<=0||b.position[a]<-4095||b.get_end()[a]>4096)return false;
    return true;
}
Dictionary resource_values(const Ref<NativeBlockPrefab> &asset) {
    // The admitted class is exact and script-free. Discover its additional
    // storage fields once from the engine; values remain per-resource.
    static const std::vector<StringName> names=[asset](){
        std::vector<StringName> out;auto fields=asset->get_property_list();
        for(int i=0;i<fields.size();++i){Dictionary field=fields[i];String name=field["name"];
            if(!(int64_t(field["usage"])&PROPERTY_USAGE_STORAGE)||name=="script"||name=="resource_path"||name=="records"||name=="model_attachments"||name=="attachment_envelope"||name=="resource_name"||name.begins_with("metadata/"))continue;
            out.push_back(name);
        }return out;
    }();
    Dictionary values;for(const auto &name:names)values[name]=asset->get(name);return values;
}
// Unknown value metadata is retained. Live handles/objects cannot enter an
// opaque document packet or execute while a resource is being restored.
bool safe_value(const Variant &v,int depth,int64_t &budget) {
    if(depth>16||budget<0)return false;
    // Bound the value graph using cheap lower bounds on encoded size. Encode
    // the complete packet once afterwards for the exact unchanged 1 MiB gate;
    // serializing every scalar/key separately creates hundreds of allocations.
    switch(v.get_type()) {
        case Variant::OBJECT:case Variant::RID:case Variant::CALLABLE:case Variant::SIGNAL:return false;
        case Variant::ARRAY: {
            Array a=v;if(a.size()>262144||a.get_typed_builtin()==Variant::OBJECT)return false;
            budget-=8;
            for(int i=0;i<a.size();++i)if(!safe_value(a[i],depth+1,budget))return false;
            return budget>=0;
        }
        case Variant::DICTIONARY: {
            Dictionary d=v;
            if(d.size()>262144||d.get_typed_key_builtin()==Variant::OBJECT||d.get_typed_value_builtin()==Variant::OBJECT)return false;
            budget-=8;Array keys=d.keys();
            for(int i=0;i<keys.size();++i)if(!safe_value(keys[i],depth+1,budget)||!safe_value(d[keys[i]],depth+1,budget))return false;
            return budget>=0;
        }
        case Variant::STRING:case Variant::STRING_NAME: {
            const int64_t count=String(v).length();if(count>LIMIT)return false;budget-=8+count;break;
        }
        case Variant::PACKED_STRING_ARRAY: {
            PackedStringArray a=v;if(a.size()>LIMIT/8)return false;budget-=8;
            for(int i=0;i<a.size();++i)if(!safe_value(a[i],depth+1,budget))return false;
            return budget>=0;
        }
        case Variant::PACKED_BYTE_ARRAY: {int64_t n=PackedByteArray(v).size();if(n>LIMIT)return false;budget-=8+n;break;}
        case Variant::PACKED_INT32_ARRAY: {int64_t n=PackedInt32Array(v).size();if(n>LIMIT/4)return false;budget-=8+n*4;break;}
        case Variant::PACKED_INT64_ARRAY: {int64_t n=PackedInt64Array(v).size();if(n>LIMIT/8)return false;budget-=8+n*8;break;}
        case Variant::PACKED_FLOAT32_ARRAY: {int64_t n=PackedFloat32Array(v).size();if(n>LIMIT/4)return false;budget-=8+n*4;break;}
        case Variant::PACKED_FLOAT64_ARRAY: {int64_t n=PackedFloat64Array(v).size();if(n>LIMIT/8)return false;budget-=8+n*8;break;}
        case Variant::PACKED_VECTOR2_ARRAY: {int64_t n=PackedVector2Array(v).size();if(n>LIMIT/8)return false;budget-=8+n*8;break;}
        case Variant::PACKED_VECTOR3_ARRAY: {int64_t n=PackedVector3Array(v).size();if(n>LIMIT/12)return false;budget-=8+n*12;break;}
        case Variant::PACKED_VECTOR4_ARRAY: {int64_t n=PackedVector4Array(v).size();if(n>LIMIT/16)return false;budget-=8+n*16;break;}
        case Variant::PACKED_COLOR_ARRAY: {int64_t n=PackedColorArray(v).size();if(n>LIMIT/16)return false;budget-=8+n*16;break;}
        case Variant::NIL:budget-=4;break;
        case Variant::BOOL:case Variant::INT:case Variant::FLOAT:budget-=8;break;
        case Variant::VECTOR2:case Variant::VECTOR2I:budget-=12;break;
        case Variant::VECTOR3:case Variant::VECTOR3I:budget-=16;break;
        case Variant::RECT2:case Variant::RECT2I:case Variant::VECTOR4:case Variant::VECTOR4I:case Variant::QUATERNION:case Variant::COLOR:budget-=20;break;
        case Variant::TRANSFORM2D:case Variant::AABB:budget-=28;break;
        case Variant::BASIS:budget-=40;break;
        case Variant::TRANSFORM3D:budget-=52;break;
        case Variant::PROJECTION:budget-=68;break;
        case Variant::NODE_PATH:budget-=UtilityFunctions::var_to_bytes(v).size();break;
        default:return false;
    }
    return budget>=0;
}
bool safe(const Variant &v) {int64_t budget=LIMIT;return safe_value(v,0,budget);}
std::map<Key,int> cells_of(const PackedInt32Array &records) {
    std::map<Key,int> out;
    for(int64_t i=0;i<records.size();i+=4)out[{records[i],records[i+1],records[i+2]}]=records[i+3];
    return out;
}
PackedInt32Array records_of(const std::map<Key,int> &cells) {
    PackedInt32Array out;out.resize(cells.size()*4);int64_t at=0;
    for(const auto &[key,word]:cells){out.set(at++,std::get<0>(key));out.set(at++,std::get<1>(key));out.set(at++,std::get<2>(key));out.set(at++,word);}
    return out;
}
Array slice(const Array &a,int first,int end) {Array out;for(int i=first;i<end;++i)out.push_back(a[i]);return out;}
void append(Array &a,const Array &b) {for(int i=0;i<b.size();++i)a.push_back(b[i]);}
void record(PackedInt32Array &a,const Key &k,int word) {a.push_back(std::get<0>(k));a.push_back(std::get<1>(k));a.push_back(std::get<2>(k));a.push_back(word);}

// Match attachment origins in a half-open local box. Adjacent ranges partition
// a pattern exactly, including models whose meshes extend across the boundary.
PackedInt32Array models_in_box(const Ref<NativeBlockPrefab> &asset,AABB box) {
    PackedInt32Array result;
    if(asset.is_null()||!finite_box(box,false))return result;
    const Array models=asset->get_model_attachments();
    const Vector3 end=box.get_end();
    for(int i=0;i<models.size();++i) {
        const Transform3D pose=Dictionary(models[i])["transform"];
        const Vector3 p=pose.origin;
        if(p.x>=box.position.x&&p.x<end.x&&p.y>=box.position.y&&p.y<end.y&&p.z>=box.position.z&&p.z<end.z)
            result.push_back(i);
    }
    return result;
}

// Prepare a freestanding, level assembly using the world's ordinary floor
// panel primitive. The input asset, its revision and the edit journal stay
// untouched. The placement transaction checks every panel and object.
Dictionary layout_on_floor(const Ref<NativeBlockPrefab> &source,const Dictionary &bounds,String panel) {
    auto refuse=[](const char *why){Dictionary d;d["ok"]=false;d["reason"]=why;return d;};
    if(source.is_null()||source->get_cell_count()||source->get_model_attachments().is_empty())
        return refuse("Choose an object-only draft.");
    Array items=source->get_model_attachments();
    if(items.size()>2048)return refuse("One layout can contain up to 2,048 objects.");
    AABB envelope;
    for(int i=0;i<items.size();++i) {
        Dictionary item=items[i];String key=item["model"];
        if(!bounds.has(key)||bounds[key].get_type()!=Variant::AABB)return refuse("Missing object or unsupported mount.");
        const Transform3D pose=item["transform"];
        const AABB box=pose.xform(AABB(bounds[key]));
        if(!finite_box(box,false))return refuse("Invalid object dimensions.");
        envelope=i?envelope.merge(box):box;
    }
    if(envelope.size.x>108||envelope.size.z>96||envelope.size.y>32)
        return refuse("Keep the layout within 108 × 96 m and 32 m tall.");
    // One rigid translation preserves mixed selection poses. Reject elevated
    // origins without support rather than silently dropping them onto the deck.
    const Vector3 shift(-envelope.get_center().x,-envelope.position.y,-envelope.position.z);
    for(int i=0;i<items.size();++i) {
        Dictionary item=items[i];Transform3D pose=item["transform"];pose.origin+=shift;
        if(std::abs(pose.xform(AABB(bounds[item["model"]])).position.y)>.01)
            return refuse("All objects must rest on the same level.");
        item["transform"]=pose;
    }
    const int width=int(std::ceil(envelope.size.x*.5))*2+4;
    const int depth=int(std::ceil(envelope.size.z))+16;
    // Leave a 14 m clear approach at the near edge for entering the layout.
    for(int z=0;z<depth;z+=8)for(int x=0;x<width;x+=8) {
        const int w=std::min(8,width-x),d=std::min(8,depth-z);
        const Basis scale(Vector3(w,0,0),Vector3(0,.25,0),Vector3(0,0,d));
        Dictionary tile;tile["model"]=panel;
        tile["transform"]=Transform3D(scale,Vector3(x+w*.5-width*.5,-.125,z+d*.5-14));
        items.push_back(tile);
    }
    Ref<NativeBlockPrefab> result;result.instantiate();
    AABB box(Vector3(-width*.5,-.25,-14),Vector3(width,envelope.size.y+.25,depth));
    if(!result->configure_model_attachments(items)||!result->configure_attachment_envelope(box.grow(.001)))
        return refuse("Could not prepare the floor.");
    Dictionary answer;answer["ok"]=true;answer["asset"]=result;answer["size"]=Vector2i(width,depth);return answer;
}

// Layouts use authoritative block cells and the terrain worker's interpolated
// density, even beyond the immediate physics window. A surface batch supplies
// a search height only. The signed samples also cover edited terrain.
Dictionary layout_error(const char *reason) {
    Dictionary d; d["ok"]=false; d["reason"]=reason; return d;
}
Dictionary layout_anchors(const Ref<NativeBlockPrefab> &source,const Dictionary &bounds,
                          Vector3 feet,Vector3 heading) {
    if(source.is_null()||source->get_cell_count()||!feet.is_finite()||
       !(heading==Vector3(1,0,0)||heading==Vector3(-1,0,0)||heading==Vector3(0,0,1)||heading==Vector3(0,0,-1)))
        return layout_error("Choose an object-only draft.");
    Array items=source->get_model_attachments(),boxes;
    if(items.is_empty()||items.size()>2048)return layout_error("Choose 1 to 2,048 objects.");
    AABB envelope;
    for(int i=0;i<items.size();++i) {
        Dictionary item=items[i];String key=item["model"];
        if(!bounds.has(key)||bounds[key].get_type()!=Variant::AABB)return layout_error("Missing layout model.");
        AABB box=Transform3D(item["transform"]).xform(AABB(bounds[key]));
        if(!finite_box(box,false)||box.size.x>16||box.size.z>16||box.size.y>32)
            return layout_error("Each object must fit within 16 × 16 m and 32 m tall.");
        envelope=i?envelope.merge(box):box;
    }
    if(envelope.size.x>108||envelope.size.z>96)return layout_error("Keep the layout within 108 × 96 m.");
    const Basis turn(Vector3(heading.z,0,-heading.x),Vector3(0,1,0),heading);
    const Transform3D world(turn,feet+heading*3-turn.xform(Vector3(envelope.get_center().x,0,envelope.position.z)));
    PackedVector3Array centers;
    for(int i=0;i<items.size();++i) {
        Dictionary item=items[i];Transform3D pose=world*Transform3D(item["transform"]);
        const AABB box=pose.xform(AABB(bounds[item["model"]]));
        if(box.position.x<2||box.position.z<2||box.get_end().x>=1998||box.get_end().z>=1998)
            return layout_error("Move the whole layout inside the world.");
        Vector3 p=box.get_center();p.y=feet.y;
        boxes.push_back(box);centers.push_back(p);item["transform"]=pose;
    }
    Dictionary d;d["ok"]=true;d["items"]=items;d["boxes"]=boxes;d["centers"]=centers;return d;
}

// Test the footprint at its perimeter, centre and every terrain lattice
// boundary. The extrema of a bilinear slice fall at the clipped corners.
std::vector<float> footprint(float a,float b) {
    float inset=std::min(.01f,(b-a)*.05f);
    std::vector<float> out={a+inset,(a+b)*.5f,b-inset};
    for(int i=int(std::floor(a))+1;i<b-inset;++i)if(i>a+inset&&std::abs(i-out[1])>.001f)out.push_back(float(i));
    return out;
}
Dictionary layout_samples(const Array &boxes,const PackedVector3Array &hints,int offset,bool level) {
    if(offset<0||offset>=boxes.size()||boxes.size()!=hints.size()||boxes.size()>2048)
        return layout_error("Invalid layout survey.");
    PackedVector3Array points;PackedInt32Array spans;
    for(int i=offset;i<boxes.size()&&i<offset+64;++i) {
        if(boxes[i].get_type()!=Variant::AABB||!hints[i].is_finite()||hints[i].y<0||hints[i].y>255)
            return layout_error("No ground in the survey area.");
        AABB b=boxes[i];
        if(!finite_box(b,false)||b.size.x>16||b.size.z>16||b.size.y>32)return layout_error("Invalid footprint.");
        auto xs=footprint(b.position.x,b.get_end().x),zs=footprint(b.position.z,b.get_end().z);
        int start=std::max(0,int(std::floor(hints[i].y))-(level?1:6));
        int end=std::min(255,int(std::ceil(hints[i].y+b.size.y))+(level?1:5));
        const int stride=end-start+1;
        if(points.size()+xs.size()*zs.size()*stride>4096)break;
        for(float z:zs)for(float x:xs)for(int y=start;y<=end;++y)points.push_back(Vector3(x,y,z));
        spans.push_back(points.size());spans.push_back(stride);
    }
    if(points.is_empty())return layout_error("Object exceeds the ground survey budget.");
    Dictionary d;d["ok"]=true;d["points"]=points;d["spans"]=spans;return d;
}

Dictionary fit_layout_page(NativeBlockWorld *blocks,const Dictionary &survey,const Dictionary &page,
                           const PackedFloat32Array &values,int offset,bool level) {
    const PackedVector3Array points=page.get("points",PackedVector3Array());
    const PackedInt32Array spans=page.get("spans",PackedInt32Array());
    const PackedVector3Array feet=survey.get("centers",PackedVector3Array());
    const Array boxes=survey.get("boxes",Array()),items=survey.get("items",Array());
    if(!blocks||points.is_empty()||values.size()!=points.size()||points.size()>4096||
       spans.is_empty()||spans.size()%2||spans.size()>128||offset<0||offset>items.size()||
       items.size()!=boxes.size()||items.size()!=feet.size()||offset+spans.size()/2>items.size())
        return layout_error("Invalid ground survey response.");
    Array accepted;TypedArray<Transform3D> volumes;
    int first=0;
    for(int s=0;s<spans.size();s+=2) {
        int i=offset+s/2,end=spans[s],stride=spans[s+1];
        if(end<=first||end>values.size()||stride<2||(end-first)%stride)
            return layout_error("Invalid ground survey column.");
        const float reference=feet[i].y;
        AABB box=boxes[i];float lo=1e6f,hi=-1e6f;
        bool valid=true;
        for(int j=first;j<end;j+=stride) {
            float ground=-1e6f;
            for(int k=j;k<j+stride;++k) {
                if(!std::isfinite(values[k]))return layout_error("Invalid terrain density.");
                if(k>j&&values[k-1]<=0&&values[k]>0) {
                    const float y=points[k].y-values[k]/(values[k]-values[k-1]);
                    if(!level||std::abs(y-reference)<=.65f)ground=y;
                }
            }
            if(!level&&(ground<-1||values[j+stride-1]<=0)){valid=false;break;}
            // From inside a room never cast down through the storey above.
            Vector3 from=points[j];from.y=level?reference+.66f:ground+1.25f;
            Vector3 to=from;to.y=level?reference-.66f:ground-.01f;
            const Dictionary hit=blocks->raycast_cells(from,to);
            if(!hit.is_empty()&&Vector3(hit["normal"]).y>.7f)
                ground=std::max(ground,float(Vector3(hit["position"]).y));
            if(ground<0||(level&&std::abs(ground-reference)>.65f)){valid=false;break;}
            lo=std::min(lo,ground);hi=std::max(hi,ground);
        }
        // Check the whole vertical interval for headroom, including the two
        // clipped end planes. No buried props or automatic jumps across storeys.
        const float base=hi+.001f,top=base+box.size.y;
        if(hi-lo>.6f||top>points[first+stride-1].y)valid=false;
        for(int j=first;valid&&j<end;j+=stride)for(int k=j+1;k<j+stride;++k) {
            float a=points[k-1].y,b=points[k].y;
            if(b<base||a>top)continue;
            for(float y:{std::max(a,base),std::min(b,top)})
                if(values[k-1]+(values[k]-values[k-1])*(y-a)<-.0001f)valid=false;
        }
        first=end;
        if(!valid)continue;
        Dictionary item=Dictionary(items[i]).duplicate();Transform3D pose=item["transform"];
        pose.origin.y+=base-box.position.y;box.position.y=base;item["transform"]=pose;
        accepted.push_back(item);
        // Reuse the registered block/model exclusion query on this page.
        Basis scale;scale=scale.scaled(box.size);
        volumes.push_back(Transform3D(scale,box.position));
    }
    Dictionary d;d["ok"]=true;d["items"]=accepted;d["volumes"]=volumes;d["next"]=offset+spans.size()/2;
    return d;
}

Dictionary finish_layout(const Array &items,const PackedByteArray &blocked,const Dictionary &bounds) {
    if(items.size()!=blocked.size()||items.size()>2048)return layout_error("Incomplete occupancy survey.");
    Array kept;AABB envelope;
    for(int i=0;i<items.size();++i)if(!blocked[i]) {
        Dictionary item=items[i];
        if(!item.has("model")||!bounds.has(item["model"])||!item.has("transform"))return layout_error("Model unavailable.");
        AABB box=Transform3D(item["transform"]).xform(AABB(bounds[item["model"]]));
        envelope=kept.is_empty()?box:envelope.merge(box);kept.push_back(item);
    }
    if(kept.is_empty())return layout_error("No clear supported spaces. Check the floor, spacing and height.");
    // Prefabs also enclose their cell origin. Keep it near the fitted
    // models, otherwise the envelope would include the entire route to (0,0,0).
    const Vector3 origin=envelope.get_center().round();
    envelope.position-=origin;
    for(int i=0;i<kept.size();++i) {
        Dictionary item=kept[i];Transform3D pose=item["transform"];
        pose.origin-=origin;item["transform"]=pose;
    }
    Ref<NativeBlockPrefab> result;result.instantiate();
    if(!result->configure_model_attachments(kept)||!result->configure_attachment_envelope(envelope.grow(.001)))
        return layout_error("Invalid fitted layout.");
    Dictionary d;d["ok"]=true;d["asset"]=result;d["count"]=kept.size();d["origin"]=Vector3i(origin);return d;
}

// Count includes the source tile. Generate one append-only edit in row order,
// leaving validation, journal admission and publication with the document.
// The same operation works on a single model and on a mixed selection.
Dictionary repeat_models(const Ref<NativeAuthoringDocument> &document,Vector2i count,Vector2 spacing,int64_t revision) {
    auto refuse=[](const char *why){Dictionary d;d["ok"]=false;d["reason"]=why;return d;};
    if(document.is_null()||revision!=document->revision())return refuse("Selection changed. Select the objects again.");
    const Dictionary selection=document->selection();
    const PackedInt32Array indices=selection["models"];
    if(indices.is_empty()||AABB(selection["cells"])!=AABB())return refuse("Select objects only.");
    if(count.x<1||count.y<1||count.x>4096||count.y>4096||count==Vector2i(1,1))
        return refuse("Choose at least two positions.");
    if(!spacing.is_finite()||spacing.x<=0||spacing.y<=0)return refuse("Spacing must be positive.");
    const int64_t additional=(int64_t(count.x)*count.y-1)*indices.size();
    if(additional>4096)return refuse("The draft can hold up to 4096 objects.");
    Ref<NativeBlockPrefab> asset=document->capture_asset();
    if(asset.is_null())return refuse("Draft unavailable.");
    const Array models=asset->get_model_attachments();
    if(models.size()+additional>4096)return refuse("The draft can hold up to 4096 objects.");
    for(int i=0;i<indices.size();++i)
        if(indices[i]<0||indices[i]>=models.size())return refuse("Selection changed. Select the objects again.");
    Array edits;
    edits.resize(additional);
    int at=0;
    for(int z=0;z<count.y;++z)for(int x=0;x<count.x;++x) {
        if(x==0&&z==0)continue;
        const Vector3 offset(x*spacing.x,0,z*spacing.y);
        for(int i=0;i<indices.size();++i) {
            const Dictionary original=models[indices[i]];
            Transform3D pose=original["transform"];
            pose.origin+=offset;
            if(!pose.origin.is_finite()||std::abs(pose.origin.x)>4096||std::abs(pose.origin.z)>4096)
                return refuse("The grid extends outside the draft.");
            // Share the immutable keys and model name, never the pose slot.
            Dictionary value=original.duplicate();value["transform"]=pose;
            Dictionary edit;edit["index"]=-1;edit["value"]=value;
            edits[at++]=edit;
        }
    }
    return document->apply(PackedInt32Array(),edits,revision);
}
}
NativeAuthoringDocument::NativeAuthoringDocument() {history_.reserve(STEPS);}
void NativeAuthoringDocument::_bind_methods() {
    ClassDB::bind_static_method("NativeAuthoringDocument",D_METHOD("layout_anchors","source","bounds","feet","heading"),&layout_anchors);
    ClassDB::bind_static_method("NativeAuthoringDocument",D_METHOD("layout_samples","boxes","hints","offset","level"),&layout_samples);
    ClassDB::bind_static_method("NativeAuthoringDocument",D_METHOD("fit_layout_page","blocks","survey","page","values","offset","level"),&fit_layout_page);
    ClassDB::bind_static_method("NativeAuthoringDocument",D_METHOD("finish_layout","items","blocked","bounds"),&finish_layout);
    ClassDB::bind_static_method("NativeAuthoringDocument",D_METHOD("layout_on_floor","source","bounds","panel"),&layout_on_floor);
    ClassDB::bind_static_method("NativeAuthoringDocument",D_METHOD("models_in_box","asset","box"),&models_in_box);
    ClassDB::bind_static_method("NativeAuthoringDocument",D_METHOD("repeat_models","document","count","spacing","expected_revision"),&repeat_models);
    ClassDB::bind_method(D_METHOD("stage_open","asset","source"),&NativeAuthoringDocument::stage_open);
    ClassDB::bind_method(D_METHOD("commit_open"),&NativeAuthoringDocument::commit_open);
    ClassDB::bind_method(D_METHOD("cancel_open"),&NativeAuthoringDocument::cancel_open);
    ClassDB::bind_method(D_METHOD("open_source","asset","source"),&NativeAuthoringDocument::open_source);
    ClassDB::bind_method(D_METHOD("capture_asset"),&NativeAuthoringDocument::capture_asset);
    ClassDB::bind_method(D_METHOD("capture_state"),&NativeAuthoringDocument::capture_state);
    ClassDB::bind_method(D_METHOD("capture_blocks"),&NativeAuthoringDocument::capture_blocks);
    ClassDB::bind_method(D_METHOD("validate_state","bytes"),&NativeAuthoringDocument::validate_state);
    ClassDB::bind_method(D_METHOD("restore_state","bytes"),&NativeAuthoringDocument::restore_state);
    ClassDB::bind_method(D_METHOD("configure_changes","byte_limit"),&NativeAuthoringDocument::configure_changes);
    ClassDB::bind_method(D_METHOD("configure_state_budget","byte_limit"),&NativeAuthoringDocument::configure_state_budget);
    ClassDB::bind_method(D_METHOD("capture_change","previous_revision"),&NativeAuthoringDocument::capture_change);
    ClassDB::bind_method(D_METHOD("restore_projection","bytes","revision","undo_steps","redo_steps","history_bytes"),&NativeAuthoringDocument::restore_projection,DEFVAL(0));
    ClassDB::bind_method(D_METHOD("apply_change","bytes","expected_revision"),&NativeAuthoringDocument::apply_change,DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("source_identity"),&NativeAuthoringDocument::source_identity);
    ClassDB::bind_method(D_METHOD("revision"),&NativeAuthoringDocument::revision);
    ClassDB::bind_method(D_METHOD("apply","cells","model_edits","expected_revision","definitions"),&NativeAuthoringDocument::apply,DEFVAL(-1),DEFVAL(Dictionary()));
    ClassDB::bind_method(D_METHOD("select","cells","models"),&NativeAuthoringDocument::select);
    ClassDB::bind_method(D_METHOD("selection"),&NativeAuthoringDocument::selection);
    ClassDB::bind_method(D_METHOD("transform_selection","offset","turns","duplicate","erase","expected_revision"),&NativeAuthoringDocument::transform_selection,DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("undo","expected_revision"),&NativeAuthoringDocument::undo,DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("redo","expected_revision"),&NativeAuthoringDocument::redo,DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("model_buffers"),&NativeAuthoringDocument::model_buffers);
    ClassDB::bind_method(D_METHOD("pick_model","from","to"),&NativeAuthoringDocument::pick_model);
    ClassDB::bind_method(D_METHOD("stats"),&NativeAuthoringDocument::stats);
}
Dictionary NativeAuthoringDocument::result(bool ok,const String &reason,bool changed) const {
    Dictionary out;out["ok"]=ok;out["changed"]=changed;out["revision"]=int64_t(revision_);if(!reason.is_empty())out["reason"]=reason;return out;
}
Dictionary NativeAuthoringDocument::description(const Ref<NativeBlockPrefab> &asset,const Dictionary &source) {
    Dictionary out,metadata;auto keys=asset->get_meta_list();
    for(int i=0;i<keys.size();++i){StringName key=keys[i];metadata[key]=asset->get_meta(key);}
    out["format"]=1;out["records"]=asset->get_records();out["models"]=asset->get_model_attachments();out["envelope"]=asset->get_attachment_envelope();out["name"]=asset->get_name();out["metadata"]=metadata;out["source"]=source;out["properties"]=resource_values(asset);
    return out;
}
PackedByteArray NativeAuthoringDocument::encode(const Ref<NativeBlockPrefab> &asset,const Dictionary &source,bool validate) {
    if(asset.is_null())return {};
    Dictionary d=description(asset,source);if(validate&&!safe(d))return {};
    PackedByteArray payload=UtilityFunctions::var_to_bytes(d);
    if(payload.size()+16>STATE_LIMIT)return {};
    PackedByteArray out;out.resize(payload.size()+16);const uint8_t header[]={84,70,65,68,1,0,0,0};
    auto *data=out.ptrw();std::copy(header,header+8,data);word(data+8,uint32_t(payload.size()));word(data+12,checksum(payload.ptr(),payload.size()));
    std::copy(payload.ptr(),payload.ptr()+payload.size(),data+16);return out;
}
bool NativeAuthoringDocument::decode(const PackedByteArray &bytes,Ref<NativeBlockPrefab> &asset,Dictionary &source) {
    const uint8_t header[]={84,70,65,68,1,0,0,0};
    if(bytes.size()<24||bytes.size()>STATE_LIMIT||!std::equal(header,header+8,bytes.ptr())||word(bytes.ptr()+8)!=bytes.size()-16||word(bytes.ptr()+12)!=checksum(bytes.ptr()+16,bytes.size()-16))return false;
    Variant value=UtilityFunctions::bytes_to_var(bytes.slice(16));
    if(value.get_type()!=Variant::DICTIONARY||!safe(value))return false;
    Dictionary d=value;
    if(d.size()!=8||d.get("format",0)!=Variant(1)||d.get("records",Variant()).get_type()!=Variant::PACKED_INT32_ARRAY||d.get("models",Variant()).get_type()!=Variant::ARRAY||d.get("envelope",Variant()).get_type()!=Variant::AABB||d.get("name",Variant()).get_type()!=Variant::STRING||d.get("metadata",Variant()).get_type()!=Variant::DICTIONARY||d.get("source",Variant()).get_type()!=Variant::DICTIONARY||d.get("properties",Variant()).get_type()!=Variant::DICTIONARY)return false;
    Ref<NativeBlockPrefab> candidate;candidate.instantiate();
    if(!candidate->configure(d["records"])||!candidate->configure_model_attachments(d["models"])||!candidate->configure_attachment_envelope(d["envelope"]))return false;
    candidate->set_name(d["name"]);Dictionary metadata=d["metadata"];Array keys=metadata.keys();
    for(int i=0;i<keys.size();++i){if((keys[i].get_type()!=Variant::STRING&&keys[i].get_type()!=Variant::STRING_NAME)||!String(keys[i]).is_valid_identifier())return false;candidate->set_meta(keys[i],metadata[keys[i]]);}
    Dictionary properties=d["properties"],allowed=resource_values(candidate);keys=properties.keys();
    if(properties.size()!=allowed.size())return false;
    for(int i=0;i<keys.size();++i){if(!allowed.has(keys[i])||properties[keys[i]].get_type()!=allowed[keys[i]].get_type())return false;candidate->set(keys[i],properties[keys[i]]);}
    Dictionary identity=d["source"];
    if(!dependencies(candidate,identity)||encode(candidate,identity,false)!=bytes)return false;
    asset=candidate;source=identity.duplicate(true);return true;
}
bool NativeAuthoringDocument::dependencies(const Ref<NativeBlockPrefab> &asset,const Dictionary &source) {
    if(source.get("document_to_source",Transform3D()).get_type()!=Variant::TRANSFORM3D)return false;
    Transform3D mapping=source.get("document_to_source",Transform3D());
    for(int a=0;a<3;++a){if(!std::isfinite(mapping.origin[a]))return false;for(int b=0;b<3;++b)if(!std::isfinite(mapping.basis[a][b]))return false;}
    if(std::abs(mapping.basis.determinant())<.000001)return false;
    Variant value=source.get("model_bounds",Dictionary());if(value.get_type()!=Variant::DICTIONARY)return false;
    Dictionary bounds=value;Array models=asset->get_model_attachments();
    for(int i=0;i<models.size();++i){Dictionary item=models[i];String key=item["model"];if(!bounds.has(key)||bounds[key].get_type()!=Variant::AABB||!finite_box(bounds[key],false))return false;}
    return true;
}
bool NativeAuthoringDocument::valid_change(const Dictionary &delta) {
    if(delta.size()!=8||!safe(delta)||delta.get("before",Variant()).get_type()!=Variant::PACKED_INT32_ARRAY||delta.get("after",Variant()).get_type()!=Variant::PACKED_INT32_ARRAY||delta.get("first",Variant()).get_type()!=Variant::INT||delta.get("models_before",Variant()).get_type()!=Variant::ARRAY||delta.get("models_after",Variant()).get_type()!=Variant::ARRAY||delta.get("envelope_before",Variant()).get_type()!=Variant::AABB||delta.get("envelope_after",Variant()).get_type()!=Variant::AABB||delta.get("bounds_additions",Variant()).get_type()!=Variant::DICTIONARY)return false;
    PackedInt32Array before=delta["before"],after=delta["after"];
    if(before.size()!=after.size()||before.size()%4||before.size()>4*262144)return false;
    std::set<Key> seen;
    for(int64_t i=0;i<before.size();i+=4){
        for(int a=0;a<3;++a)if(before[i+a]!=after[i+a]||before[i+a]<-4095||before[i+a]>4095)return false;
        if(!valid_block_word(before[i+3])||!valid_block_word(after[i+3])||!seen.insert({before[i],before[i+1],before[i+2]}).second)return false;
    }
    int64_t first=delta["first"];Array old_models=delta["models_before"],new_models=delta["models_after"];
    if(first<0||first>4096||old_models.size()>4096||new_models.size()>4096||!finite_box(delta["envelope_before"])||!finite_box(delta["envelope_after"]))return false;
    // Validate attachment values with the same native resource validator used
    // by ordinary edits, before the live document is touched.
    Ref<NativeBlockPrefab> probe;probe.instantiate();
    if(!probe->configure_model_attachments(old_models)||!probe->configure_model_attachments(new_models))return false;
    Dictionary additions=delta["bounds_additions"];Array keys=additions.keys();
    for(int i=0;i<keys.size();++i)if(keys[i].get_type()!=Variant::STRING||String(keys[i]).is_empty()||additions[keys[i]].get_type()!=Variant::AABB||!finite_box(additions[keys[i]],false))return false;
    return true;
}
bool NativeAuthoringDocument::block_snapshot(const Ref<NativeBlockPrefab> &asset,PackedByteArray &out) {
    auto *world=memnew(NativeBlockWorld);
    bool ok=world->set_cells(asset->get_records());
    if(ok)out=world->capture_snapshot();memdelete(world);return ok&&!out.is_empty();
}
Dictionary NativeAuthoringDocument::stage_open(const Ref<NativeBlockPrefab> &asset,const Dictionary &source) {
    if(projected_)return result(false,"authority_required");
    if(pending_.is_valid())return result(false,"document_busy");
    if(asset.is_null()||asset->get_class()!=StringName("NativeBlockPrefab")||asset->get_script().get_type()!=Variant::NIL)return result(false,"unsupported_source");
    if(!dependencies(asset,source))return result(false,"missing_or_invalid_dependency");
    const auto encoded=encode(asset,source);
    if(encoded.is_empty()||encoded.size()>state_budget_)return result(false,"document_state_limit_or_metadata");
    Ref<NativeBlockPrefab> detached=asset->duplicate(true);PackedByteArray block_bytes;
    if(detached.is_null()||!block_snapshot(detached,block_bytes))return result(false,"document_storage_limit");
    pending_=detached;pending_source_=source.duplicate(true);
    if(String(pending_source_.get("revision",String())).is_empty()){
        Ref<HashingContext> hash;hash.instantiate();hash->start(HashingContext::HASH_SHA256);hash->update(encode(detached,Dictionary(),false));pending_source_["revision"]=hash->finish().hex_encode();
        const auto complete=encode(detached,pending_source_,false);
        if(complete.is_empty()||complete.size()>state_budget_){cancel_open();return result(false,"document_state_limit");}
    }
    pending_blocks_=block_bytes;pending_revision_=revision_;return result(true);
}
Dictionary NativeAuthoringDocument::commit_open() {
    if(pending_.is_null()||pending_revision_!=revision_)return result(false,"stale_or_missing_open");
    asset_=pending_;source_=pending_source_;blocks_=pending_blocks_;cancel_open();history_.clear();cursor_=0;selection_=AABB();selected_models_.clear();last_change_.clear();source_anchor_=change_limit_?source_anchor(source_):PackedByteArray();++revision_;return result(true,String(),true);
}
bool NativeAuthoringDocument::cancel_open() {pending_.unref();pending_source_=Dictionary();pending_blocks_.clear();return true;}
Dictionary NativeAuthoringDocument::open_source(const Ref<NativeBlockPrefab> &asset,const Dictionary &source) {Dictionary staged=stage_open(asset,source);return staged["ok"]==Variant(true)?commit_open():staged;}
Ref<NativeBlockPrefab> NativeAuthoringDocument::capture_asset() const {return asset_.is_valid()?Ref<NativeBlockPrefab>(asset_->duplicate(true)):Ref<NativeBlockPrefab>();}
PackedByteArray NativeAuthoringDocument::capture_state() const {return encode(asset_,source_,false);}
bool NativeAuthoringDocument::validate_state(const PackedByteArray &bytes) const {Ref<NativeBlockPrefab> asset;Dictionary source;PackedByteArray blocks;return decode(bytes,asset,source)&&block_snapshot(asset,blocks);}
bool NativeAuthoringDocument::restore_state(const PackedByteArray &bytes) {
    if(pending_.is_valid()||bytes.size()>state_budget_)return false;Ref<NativeBlockPrefab> asset;Dictionary source;PackedByteArray blocks;
    if(!decode(bytes,asset,source)||!block_snapshot(asset,blocks))return false;
    asset_=asset;source_=source;blocks_=blocks;history_.clear();cursor_=0;selection_=AABB();selected_models_.clear();projected_=false;last_change_.clear();source_anchor_=change_limit_?source_anchor(source_):PackedByteArray();++revision_;return true;
}
Ref<NativeBlockPrefab> NativeAuthoringDocument::rebuild(const Ref<NativeBlockPrefab> &base,const PackedInt32Array &cells,const Array &models,AABB envelope) {
    Ref<NativeBlockPrefab> out=base->duplicate(true);
    if(out.is_null()||!out->configure(cells)||!out->configure_model_attachments(models)||!out->configure_attachment_envelope(envelope))return {};
    return out;
}
uint64_t NativeAuthoringDocument::history_bytes() const {uint64_t bytes=history_.capacity()*sizeof(Entry);for(const auto &entry:history_)bytes+=entry.bytes.capacity();return bytes;}
Dictionary NativeAuthoringDocument::publish(const Ref<NativeBlockPrefab> &candidate,const PackedByteArray &delta,bool remember,const Dictionary &next_source,bool backwards) {
    if(candidate.is_null()||!dependencies(candidate,next_source))return result(false,"invalid_edit_or_dependency");
    const auto encoded=encode(candidate,next_source,false);
    if(encoded.is_empty()||encoded.size()>state_budget_)return result(false,"document_state_limit");
    if(change_limit_&&!projected_&&(delta.is_empty()||delta.size()>change_limit_-CHANGE_HEADER))return result(false,"replication_change_limit");
    Entry entry;
    if(remember){entry.bytes=std::vector<uint8_t>(delta.ptr(),delta.ptr()+delta.size());if(entry.bytes.capacity()+history_.capacity()*sizeof(Entry)>HISTORY_LIMIT)return result(false,"history_limit");}
    PackedByteArray block_bytes;if(!block_snapshot(candidate,block_bytes))return result(false,"document_storage_limit");
    // Everything that can refuse precedes publication of geometry or history.
    if(remember){
        history_.erase(history_.begin()+cursor_,history_.end());
        while(!history_.empty()&&(history_.size()>=STEPS||history_bytes()+entry.bytes.capacity()>HISTORY_LIMIT))history_.erase(history_.begin());
        history_.push_back(std::move(entry));cursor_=int(history_.size());
    }
    last_from_=revision_;last_change_=change_limit_&&!projected_?delta:PackedByteArray();last_backwards_=backwards;
    asset_=candidate;source_=next_source;blocks_=block_bytes;selection_=AABB();selected_models_.clear();++revision_;return result(true,String(),true);
}
Dictionary NativeAuthoringDocument::apply(const PackedInt32Array &records,const Array &edits,int64_t expected,const Dictionary &definitions) {
    if(projected_)return result(false,"authority_required");
    if(pending_.is_valid()||asset_.is_null())return result(false,"document_unavailable");
    if(expected>=0&&uint64_t(expected)!=revision_)return result(false,"stale_revision");
    if(records.size()%4||records.size()>4*262144||edits.size()>4096)return result(false,"edit_limit");
    auto cells=cells_of(asset_->get_records());std::map<Key,int> requested;
    for(int64_t i=0;i<records.size();i+=4){
        int x=records[i],y=records[i+1],z=records[i+2],word=records[i+3];
        if(x<-4095||x>4095||y<-4095||y>4095||z<-4095||z>4095||!valid_block_word(word))return result(false,"invalid_cell");
        requested[{x,y,z}]=word;
    }
    PackedInt32Array before,after;
    for(const auto &[key,word]:requested){auto found=cells.find(key);int old=found==cells.end()?0:found->second;if(old==word)continue;record(before,key,old);record(after,key,word);if(word)cells[key]=word;else cells.erase(key);}
    Array previous=asset_->get_model_attachments(),models=previous.duplicate(true);AABB envelope=asset_->get_attachment_envelope();
    Dictionary bounds=source_.get("model_bounds",Dictionary()),additions;
    for(int i=0;i<edits.size();++i){
        if(edits[i].get_type()!=Variant::DICTIONARY)return result(false,"invalid_model_edit");
        Dictionary edit=edits[i];if(edit.size()!=2||edit.get("index",Variant()).get_type()!=Variant::INT||!edit.has("value"))return result(false,"invalid_model_edit");
        int64_t index=edit["index"];Variant value=edit["value"];
        if(index< -1||index>=models.size()||(index==-1&&value.get_type()==Variant::NIL))return result(false,"invalid_model_index");
        if(value.get_type()==Variant::NIL){models.remove_at(index);continue;}
        if(value.get_type()!=Variant::DICTIONARY)return result(false,"invalid_model_value");
        Dictionary item=value;if(item.get("model",Variant()).get_type()!=Variant::STRING)return result(false,"invalid_model_value");String key=item["model"];
        if(!bounds.has(key)) {
            if(!definitions.has(key)||definitions[key].get_type()!=Variant::AABB||!finite_box(definitions[key],false))return result(false,"missing_or_invalid_dependency");
            if(additions.is_empty())bounds=bounds.duplicate();
            bounds[key]=definitions[key];additions[key]=definitions[key];
        }
        if(!bounds.has(key)||bounds[key].get_type()!=Variant::AABB||!finite_box(bounds[key],false)||item.get("transform",Variant()).get_type()!=Variant::TRANSFORM3D)return result(false,"missing_or_invalid_dependency");
        Transform3D pose=item["transform"];AABB occupied=pose.xform(AABB(bounds[key]));
        envelope=envelope==AABB()?occupied:envelope.merge(occupied);
        if(index==-1)models.push_back(value);else models[index]=value;
    }
    if(before.is_empty()&&models==previous)return result(true);
    Ref<NativeBlockPrefab> candidate=rebuild(asset_,records_of(cells),models,envelope);
    int first=0;while(first<std::min(previous.size(),models.size())&&previous[first]==models[first])++first;
    int old_end=previous.size(),new_end=models.size();while(old_end>first&&new_end>first&&previous[old_end-1]==models[new_end-1]){--old_end;--new_end;}
    Dictionary delta;delta["before"]=before;delta["after"]=after;delta["first"]=first;delta["models_before"]=slice(previous,first,old_end);delta["models_after"]=slice(models,first,new_end);delta["envelope_before"]=asset_->get_attachment_envelope();delta["envelope_after"]=envelope;delta["bounds_additions"]=additions;
    Dictionary next_source=source_;
    if(!additions.is_empty()){next_source=source_.duplicate();next_source["model_bounds"]=bounds;}
    AABB selected_box=selection_;PackedInt32Array selected_models=selected_models_;bool stable_indices=true;
    for(int i=0;i<edits.size();++i){Dictionary edit=edits[i];if(int64_t(edit["index"])<0||edit["value"].get_type()==Variant::NIL)stable_indices=false;}
    Dictionary out=publish(candidate,UtilityFunctions::var_to_bytes(delta),true,next_source);
    if(out["ok"]==Variant(true)&&stable_indices){selection_=selected_box;selected_models_=selected_models;}
    return out;
}
Dictionary NativeAuthoringDocument::replay(bool backwards,int64_t expected) {
    if(projected_)return result(false,"authority_required");
    if(pending_.is_valid()||asset_.is_null())return result(false,"document_unavailable");
    if(expected>=0&&uint64_t(expected)!=revision_)return result(false,"stale_revision");
    if(backwards?cursor_==0:cursor_==int(history_.size()))return result(false,"history_empty");
    const auto &entry=history_[backwards?cursor_-1:cursor_];PackedByteArray packed;packed.resize(entry.bytes.size());std::copy(entry.bytes.begin(),entry.bytes.end(),packed.ptrw());
    Dictionary delta=UtilityFunctions::bytes_to_var(packed);
    Dictionary out=replay_delta(delta,backwards,change_limit_?packed:PackedByteArray());
    if(out["ok"]==Variant(true))cursor_+=backwards?-1:1;return out;
}
Dictionary NativeAuthoringDocument::replay_delta(const Dictionary &delta,bool backwards,const PackedByteArray &event) {
    if(asset_->get_attachment_envelope()!=AABB(delta[backwards?"envelope_after":"envelope_before"]))return result(false,"history_conflict");
    PackedInt32Array from=delta[backwards?"after":"before"],to=delta[backwards?"before":"after"];
    auto cells=cells_of(asset_->get_records());
    for(int64_t i=0;i<from.size();i+=4){Key key={from[i],from[i+1],from[i+2]};auto old=cells.find(key);if((old==cells.end()?0:old->second)!=from[i+3])return result(false,"history_conflict");if(to[i+3])cells[key]=to[i+3];else cells.erase(key);}
    Array previous=asset_->get_model_attachments(),expected_models=delta[backwards?"models_after":"models_before"],replacement=delta[backwards?"models_before":"models_after"];
    int first=delta["first"];if(first<0||first+expected_models.size()>previous.size()||slice(previous,first,first+expected_models.size())!=expected_models)return result(false,"history_conflict");
    Array models=slice(previous,0,first);append(models,replacement);append(models,slice(previous,first+expected_models.size(),previous.size()));
    Ref<NativeBlockPrefab> candidate=rebuild(asset_,records_of(cells),models,delta[backwards?"envelope_before":"envelope_after"]);
    Dictionary next_source=source_,additions=delta.get("bounds_additions",Dictionary());
    if(!additions.is_empty()) {
        Dictionary bounds=Dictionary(source_.get("model_bounds",Dictionary())).duplicate();Array keys=additions.keys();
        for(int i=0;i<keys.size();++i) {
            if(backwards){if(!bounds.has(keys[i])||bounds[keys[i]]!=additions[keys[i]])return result(false,"history_conflict");bounds.erase(keys[i]);}
            else {if(bounds.has(keys[i]))return result(false,"history_conflict");bounds[keys[i]]=additions[keys[i]];}
        }
        next_source=source_.duplicate();next_source["model_bounds"]=bounds;
    }
    return publish(candidate,event,false,next_source,backwards);
}
Dictionary NativeAuthoringDocument::select(AABB box,const PackedInt32Array &models) {
    if(asset_.is_null()||pending_.is_valid()||!finite_box(box))return result(false,"invalid_selection");
    int64_t volume=1;
    for(int a=0;a<3;++a){if(box.position[a]!=std::floor(box.position[a])||box.size[a]!=std::floor(box.size[a])||box.size[a]>256)return result(false,"selection_limit");volume*=int64_t(box.size[a]);}
    if(volume>262144||models.size()>4096)return result(false,"selection_limit");
    std::set<int> unique;int count=asset_->get_model_attachments().size();for(int i=0;i<models.size();++i)if(models[i]<0||models[i]>=count||!unique.insert(models[i]).second)return result(false,"invalid_model_index");
    selection_=box;selected_models_=models;return result(true);
}
Dictionary NativeAuthoringDocument::selection() const {Dictionary out;out["cells"]=selection_;out["models"]=selected_models_;return out;}
Dictionary NativeAuthoringDocument::transform_selection(Vector3i offset,int turns,bool duplicate,bool erase,int64_t expected) {
    if(asset_.is_null()||pending_.is_valid()||turns<0||turns>3)return result(false,"invalid_transform");
    if(expected>=0&&uint64_t(expected)!=revision_)return result(false,"stale_revision");
    if(std::abs(int64_t(offset.x))>8190||std::abs(int64_t(offset.y))>8190||std::abs(int64_t(offset.z))>8190)return result(false,"invalid_transform");
    auto all=cells_of(asset_->get_records());std::map<Key,int> selected;
    for(const auto &[key,word]:all)if(selection_.has_point(Vector3(std::get<0>(key)+.5,std::get<1>(key)+.5,std::get<2>(key)+.5)))selected[key]=word;
    if(selected.empty()&&selected_models_.is_empty())return result(false,"empty_selection");
    auto remaining=all;if(!duplicate||erase)for(const auto &[key,word]:selected)remaining.erase(key);
    PackedInt32Array changes;if(!duplicate||erase)for(const auto &[key,word]:selected)record(changes,key,0);
    if(!erase)for(const auto &[key,word]:selected){int x=std::get<0>(key),y=std::get<1>(key),z=std::get<2>(key);for(int i=0;i<turns;++i){int old=x;x=-z;z=old;}Key target={x+offset.x,y+offset.y,z+offset.z};if(remaining.count(target))return result(false,"occupied_destination");remaining[target]=yaw_block(word,turns);record(changes,target,yaw_block(word,turns));}
    Array models=asset_->get_model_attachments(),edits;std::vector<int> indices;
    for(int i=0;i<selected_models_.size();++i)indices.push_back(selected_models_[i]);std::sort(indices.rbegin(),indices.rend());
    Basis rotation(Vector3(0,1,0),-1.5707963267948966*turns);
    for(int index:indices){if(index>=models.size())return result(false,"stale_selection");Dictionary edit;edit["index"]=duplicate&&!erase?-1:index;if(erase)edit["value"]=Variant();else {Dictionary value=Dictionary(models[index]).duplicate(true);Transform3D pose=value["transform"];pose=Transform3D(rotation,Vector3(offset))*pose;value["transform"]=pose;edit["value"]=value;}edits.push_back(edit);}
    PackedInt32Array previous_models=selected_models_;int previous_count=models.size();
    Dictionary out=apply(changes,edits,expected);
    if(out["ok"]==Variant(true)&&!erase){
        bool have=false;Vector3 lo,hi;
        for(const auto &[key,word]:selected){int x=std::get<0>(key),y=std::get<1>(key),z=std::get<2>(key);for(int i=0;i<turns;++i){int old=x;x=-z;z=old;}Vector3 p=Vector3(x,y,z)+Vector3(offset);lo=have?lo.min(p):p;hi=have?hi.max(p+Vector3(1,1,1)):p+Vector3(1,1,1);have=true;}
        selection_=have?AABB(lo,hi-lo):AABB();selected_models_.clear();
        if(duplicate){for(int i=0;i<int(indices.size());++i)selected_models_.push_back(previous_count+i);}else selected_models_=previous_models;
    }
    return out;
}
Dictionary NativeAuthoringDocument::model_buffers() const {
    Dictionary result;if(asset_.is_null())return result;Array models=asset_->get_model_attachments();std::map<String,std::vector<float>> groups;
    for(int i=0;i<models.size();++i){Dictionary item=models[i];String key=item["model"];auto &packed=groups[key];Transform3D pose=item["transform"];
        for(int row=0;row<3;++row){for(int col=0;col<3;++col)packed.push_back(pose.basis.get_column(col)[row]);packed.push_back(pose.origin[row]);}
    }
    for(const auto &[key,values]:groups){PackedFloat32Array packed;packed.resize(values.size());std::copy(values.begin(),values.end(),packed.ptrw());result[key]=packed;}return result;
}
Dictionary NativeAuthoringDocument::pick_model(Vector3 from,Vector3 to) const {
    Dictionary out;out["index"]=-1;if(asset_.is_null()||!from.is_finite()||!to.is_finite())return out;
    Array models=asset_->get_model_attachments();Dictionary bounds=source_.get("model_bounds",Dictionary());double nearest=2;
    for(int i=0;i<models.size();++i){Dictionary item=models[i];String key=item["model"];if(!bounds.has(key))continue;
        Transform3D inverse=Transform3D(item["transform"]).affine_inverse();Vector3 start=inverse.xform(from),delta=inverse.xform(to)-start;AABB box=bounds[key];double low=0,high=1;
        for(int a=0;a<3;++a){if(std::abs(delta[a])<1e-12){if(start[a]<box.position[a]||start[a]>box.get_end()[a]){high=-1;break;}}
            else {double x=(box.position[a]-start[a])/delta[a],y=(box.get_end()[a]-start[a])/delta[a];if(x>y)std::swap(x,y);low=std::max(low,x);high=std::min(high,y);if(low>high)break;}}
        if(low<=high&&low<nearest){nearest=low;out["index"]=i;out["fraction"]=low;out["position"]=from+(to-from)*low;}
    }return out;
}
Dictionary NativeAuthoringDocument::stats() const {
    Dictionary out;out["revision"]=int64_t(revision_);out["pending"]=pending_.is_valid();out["cells"]=asset_.is_valid()?asset_->get_cell_count():0;out["models"]=asset_.is_valid()?asset_->get_model_attachments().size():0;
    AABB box=asset_.is_valid()?asset_->get_bounds():AABB();Dictionary prototypes=source_.get("model_bounds",Dictionary());
    if(asset_.is_valid()){Array models=asset_->get_model_attachments();for(int i=0;i<models.size();++i){Dictionary item=models[i];if(!prototypes.has(item["model"]))continue;AABB occupied=Transform3D(item["transform"]).xform(AABB(prototypes[item["model"]]));box=box==AABB()?occupied:box.merge(occupied);}}
    out["bounds"]=box;out["undo_steps"]=projected_?projected_undo_:cursor_;out["redo_steps"]=projected_?projected_redo_:int(history_.size())-cursor_;out["byte_limit"]=HISTORY_LIMIT;out["step_limit"]=STEPS;out["history_bytes"]=int64_t(projected_?projected_history_bytes_:history_bytes());out["state_bytes"]=capture_state().size();out["projected"]=projected_;return out;
}
}
