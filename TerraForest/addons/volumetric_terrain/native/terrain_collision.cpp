// SPDX-License-Identifier: 0BSD
#include "terrain_collision.hpp"
#include <godot_cpp/classes/concave_polygon_shape3d.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <tuple>
#include <map>
#include <vector>

namespace terraforest {
using namespace godot;
static Dictionary failure(const char *message) {
    Dictionary out; out["ok"]=false; out["error"]=message; return out;
}
namespace {
// Returned stream packets can share buffers with a resident tile, but
// pointer identity is only a shortcut. Even signed zero must match the
// serialized geometry. Compare the ordered packed elements in place.
template<class Buffer>
bool same_payload(const Buffer &a, const Buffer &b) {
    if (a.size() != b.size()) return false;
    if (a.is_empty() || a.ptr() == b.ptr()) return true;
    const auto *left = reinterpret_cast<const unsigned char *>(a.ptr());
    const auto *right = reinterpret_cast<const unsigned char *>(b.ptr());
    size_t bytes = size_t(a.size()) * sizeof(*a.ptr());
    // The pinned runtime's variable-length memcmp scans one byte at a
    // time. Load fixed blocks safely even for unaligned packed channels.
    while (bytes >= 32) {
        uint64_t x[4], y[4];
        std::memcpy(x, left, sizeof(x));
        std::memcpy(y, right, sizeof(y));
        if (((x[0] ^ y[0]) | (x[1] ^ y[1]) | (x[2] ^ y[2]) | (x[3] ^ y[3])) != 0) return false;
        left += sizeof(x);
        right += sizeof(y);
        bytes -= sizeof(x);
    }
    return bytes == 0 || std::memcmp(left, right, bytes) == 0;
}

bool same_terrain_surface(const Array &a, const Array &b) {
    if (a.size() != Mesh::ARRAY_MAX || b.size() != Mesh::ARRAY_MAX) return false;
    for (int i = 0; i < Mesh::ARRAY_MAX; ++i) {
        const Variant &x = a[i], &y = b[i];
        if (x.get_type() != y.get_type()) return false;
        // The channel types are the mesh codec's uncompressed layout.
        // Unknown layouts must take the ordinary upload path.
        switch (x.get_type()) {
            case Variant::NIL: break;
            case Variant::PACKED_VECTOR3_ARRAY:
                if (!same_payload<PackedVector3Array>(x, y)) return false;
                break;
            case Variant::PACKED_VECTOR2_ARRAY:
                if (!same_payload<PackedVector2Array>(x, y)) return false;
                break;
            case Variant::PACKED_COLOR_ARRAY:
                if (!same_payload<PackedColorArray>(x, y)) return false;
                break;
            case Variant::PACKED_INT32_ARRAY:
                if (!same_payload<PackedInt32Array>(x, y)) return false;
                break;
            default: return false;
        }
    }
    return true;
}

// CPU-only upload packet for the terrain renderer's uncompressed format.
// Device creation, material binding and scene publication stay on the main thread.
Dictionary pack_terrain_surface(const Array &arrays){
    if(sizeof(real_t)!=4||arrays.size()!=Mesh::ARRAY_MAX)return {};
    for(int slot=0;slot<Mesh::ARRAY_MAX;++slot){
        if(slot==Mesh::ARRAY_VERTEX||slot==Mesh::ARRAY_NORMAL||slot==Mesh::ARRAY_COLOR||
           slot==Mesh::ARRAY_TEX_UV||slot==Mesh::ARRAY_TEX_UV2||slot==Mesh::ARRAY_INDEX)continue;
        if(arrays[slot].get_type()!=Variant::NIL)return {};
    }
    const PackedVector3Array p=arrays[Mesh::ARRAY_VERTEX],n=arrays[Mesh::ARRAY_NORMAL];
    const PackedVector2Array uv=arrays[Mesh::ARRAY_TEX_UV],uv2=arrays[Mesh::ARRAY_TEX_UV2];
    const PackedColorArray colors=arrays[Mesh::ARRAY_COLOR];
    const PackedInt32Array ix=arrays[Mesh::ARRAY_INDEX];
    const int64_t count=p.size();
    if(!count||!ix.size()||ix.size()%3||n.size()!=count||uv.size()!=count||uv2.size()!=count||colors.size()!=count)return {};
    PackedByteArray vertices,attributes,indices;
    const int index_bytes=count<=65536?2:4;
    if(vertices.resize(count*20)!=OK||attributes.resize(count*20)!=OK||indices.resize(ix.size()*index_bytes)!=OK)return {};
    auto *directions=vertices.ptrw()+12*count,*attrs=attributes.ptrw(),*index_data=indices.ptrw();
    const Vector3 *positions=p.ptr(),*normals=n.ptr();
    const Vector2 *tex=uv.ptr(),*tex2=uv2.ptr();
    const Color *color=colors.ptr();
    const int32_t *elements=ix.ptr();
    std::memcpy(vertices.ptrw(),positions,12*count);
    AABB bounds(positions[0],Vector3(0.00001f,0.00001f,0.00001f));
    auto unorm16=[](real_t f){return uint16_t(std::clamp(f,real_t(0),real_t(1))*65535);};
    for(int64_t i=0;i<count;++i){
        bounds.expand_to(positions[i]);
        const Vector3 normal=normals[i];
        if(!positions[i].is_finite()||!normal.is_finite()||normal.length_squared()==0||
           !tex[i].is_finite()||!tex2[i].is_finite())return {};
        const Vector2 direction=normal.octahedron_encode();
        const Vector3 basis(normal.z,-normal.x,normal.y);
        const Vector2 tangent=basis.cross(normal.normalized()).normalized().octahedron_tangent_encode(1);
        uint16_t frame[]={unorm16(direction.x),unorm16(direction.y),unorm16(tangent.x),unorm16(tangent.y)};
        if(frame[2]==0&&frame[3]==65535)frame[2]=65535;
        std::memcpy(directions+i*8,frame,sizeof(frame));
        for(int c=0;c<4;++c){
            if(!std::isfinite(color[i][c]))return {};
            attrs[i*20+c]=uint8_t(std::clamp(color[i][c],0.f,1.f)*255.f);
        }
        std::memcpy(attrs+i*20+4,tex+i,8);
        std::memcpy(attrs+i*20+12,tex2+i,8);
    }
    for(int64_t i=0;i<ix.size();++i){
        if(elements[i]<0||elements[i]>=count)return {};
        if(index_bytes==2){uint16_t index=uint16_t(elements[i]);std::memcpy(index_data+2*i,&index,2);}
    }
    if(index_bytes==4)std::memcpy(index_data,elements,ix.size()*4);
    const int64_t format=int64_t(RenderingServer::ARRAY_FLAG_FORMAT_VERSION_2)|Mesh::ARRAY_FLAG_USE_DYNAMIC_UPDATE|
        Mesh::ARRAY_FORMAT_VERTEX|Mesh::ARRAY_FORMAT_NORMAL|Mesh::ARRAY_FORMAT_TANGENT|Mesh::ARRAY_FORMAT_COLOR|
        Mesh::ARRAY_FORMAT_TEX_UV|Mesh::ARRAY_FORMAT_TEX_UV2|Mesh::ARRAY_FORMAT_INDEX;
    Dictionary out;out["format"]=format;out["primitive"]=Mesh::PRIMITIVE_TRIANGLES;out["aabb"]=bounds;
    out["vertex_count"]=count;out["index_count"]=ix.size();out["vertex_data"]=vertices;
    out["attribute_data"]=attributes;out["index_data"]=indices;return out;
}
struct Rectangle {
    int first, axis, winding;
    float plane, bottom, top, left, right;
    auto row() const { return std::tie(axis, winding, plane, bottom, top); }
};

// Accept only two same-winding triangles covering opposite halves of one
// axis-aligned rectangle. Each vertex must be an exact bounding-box corner.
bool rectangle_pair(const Vector3 *p, Rectangle &r) {
    Vector3 lo=p[0], hi=p[0];
    for(int i=1;i<6;++i) { lo=lo.min(p[i]); hi=hi.max(p[i]); }
    for(int axis=0;axis<3;++axis) {
        const int u=(axis+1)%3, v=(axis+2)%3;
        if(lo[axis]!=hi[axis] || lo[u]>=hi[u] || lo[v]>=hi[v])continue;
        int mask[2]={}, corner[6];
        for(int i=0;i<6;++i) {
            if((p[i][u]!=lo[u] && p[i][u]!=hi[u]) || (p[i][v]!=lo[v] && p[i][v]!=hi[v]))return false;
            corner[i]=(p[i][u]==hi[u]?1:0)+(p[i][v]==hi[v]?2:0);
            mask[i/3]|=1<<corner[i];
        }
        int shared=mask[0]&mask[1];
        if((mask[0]|mask[1])!=15 || (shared!=6 && shared!=9))return false;
        auto winding=[&](int i) {
            int a=corner[i], b=corner[i+1], c=corner[i+2];
            return ((b&1)-(a&1))*((c>>1)-(a>>1))-((c&1)-(a&1))*((b>>1)-(a>>1));
        };
        int orientation=winding(0);
        if(!orientation || orientation!=winding(3))return false;
        r.axis=axis; r.winding=orientation; r.plane=lo[axis];
        r.bottom=lo[v]; r.top=hi[v]; r.left=lo[u]; r.right=hi[u];
        return true;
    }
    return false;
}

PackedVector3Array merge_planar_faces(const PackedVector3Array &faces) {
    const int64_t count=faces.size();
    if(count<12 || count%3 || count>120000)return faces;
    const Vector3 *p=faces.ptr();
    std::vector<Rectangle> rects;
    for(int i=0;i+6<=count;) {
        // The first triangle must already lie in a coordinate plane.
        // On natural slopes skip the six-point rectangle test entirely.
        const auto &a=p[i], &b=p[i+1], &c=p[i+2];
        if(!((a.x==b.x && a.x==c.x) || (a.y==b.y && a.y==c.y) || (a.z==b.z && a.z==c.z))) {
            i+=3;
            continue;
        }
        Rectangle r{}; r.first=i;
        if(rectangle_pair(p+i,r)) { rects.push_back(r); i+=6; }
        else i+=3;
    }
    if(rects.size()<2)return faces;
    // Nothing has been ordered or rewritten yet. An invalid point anywhere,
    // including an unrelated slope, must still veto the whole reduction.
    for(int i=0;i<count;++i)if(!p[i].is_finite())return faces;
    auto row_order=[](const Rectangle &a,const Rectangle &b) {
        if(a.row()!=b.row())return a.row()<b.row();
        return std::tie(a.left,a.first)<std::tie(b.left,b.first);
    };
    if(!std::is_sorted(rects.begin(),rects.end(),row_order))
        std::sort(rects.begin(),rects.end(),row_order);
    PackedVector3Array result=faces;
    std::vector<bool> omit(count/3);
    bool changed=false;
    size_t rows=0;
    for(size_t at=0;at<rects.size();) {
        Rectangle r=rects[at++];
        float right=r.right;
        while(at<rects.size() && rects[at].row()==r.row() && rects[at].left==right) {
            const auto &next=rects[at++];
            omit[next.first/3]=omit[next.first/3+1]=true;
            right=next.right;
        }
        if(right!=r.right){
            changed=true;
            const int axis=(r.axis+1)%3;
            auto *vertices=result.ptrw();
            for(int j=r.first;j<r.first+6;++j)
                if(p[j][axis]==r.right)vertices[j][axis]=right;
            r.right=right;
        }
        rects[rows++]=r;
    }
    // Join strips only across a complete common edge. A narrower strip
    // beside a hole must keep its own collider, even on the same plane.
    rects.resize(rows);
    auto column=[](const Rectangle &r){return std::tie(r.axis,r.winding,r.plane,r.left,r.right);};
    std::sort(rects.begin(),rects.end(),[&](const Rectangle &a,const Rectangle &b){
        if(column(a)!=column(b))return column(a)<column(b);
        return std::tie(a.bottom,a.first)<std::tie(b.bottom,b.first);
    });
    for(size_t at=0;at<rects.size();) {
        const Rectangle &r=rects[at++];
        float top=r.top;
        while(at<rects.size() && column(rects[at])==column(r) && rects[at].bottom==top){
            const auto &next=rects[at++];
            omit[next.first/3]=omit[next.first/3+1]=true;
            top=next.top;
        }
        if(top==r.top)continue;
        changed=true;
        const int axis=(r.axis+2)%3;
        auto *vertices=result.ptrw();
        for(int j=r.first;j<r.first+6;++j)
            if(p[j][axis]==r.top)vertices[j][axis]=top;
    }
    if(!changed)return faces;
    auto *out=result.ptrw();
    int used=0;
    for(int i=0;i<count;++i)if(!omit[i/3])out[used++]=out[i];
    result.resize(used);
    return result;
}
// Stable spatial ownership survives vertex renumbering and triangle insertion.
// Each page uses local indices but preserves the original shader inputs and winding.
Array triangle_pages(Vector3i key,const Array &source){
    Array result;
    if((key.z!=16 && key.z!=32)||source.size()!=Mesh::ARRAY_MAX)return result;
    const PackedVector3Array positions=source[Mesh::ARRAY_VERTEX], normals=source[Mesh::ARRAY_NORMAL];
    const PackedVector2Array uv=source[Mesh::ARRAY_TEX_UV],uv2=source[Mesh::ARRAY_TEX_UV2];
    const PackedColorArray colors=source[Mesh::ARRAY_COLOR];
    const PackedInt32Array indices=source[Mesh::ARRAY_INDEX];
    const int count=positions.size();
    if(indices.size()%3 || normals.size()!=count || colors.size()!=count || uv.size()!=count || uv2.size()!=count)return result;
    const int columns=key.z/8;
    std::vector<std::vector<int>> owners(columns*columns);
    for(int at=0;at<indices.size();at+=3){
        const int a=indices[at],b=indices[at+1],c=indices[at+2];
        if(a<0||a>=count||b<0||b>=count||c<0||c>=count)return Array();
        const Vector3 center=(positions[a]+positions[b]+positions[c])/3;
        const int x=std::clamp(int(Math::floor((center.x-key.x)/8)),0,columns-1);
        const int z=std::clamp(int(Math::floor((center.z-key.y)/8)),0,columns-1);
        owners[x+columns*z].push_back(at);
    }
    std::vector<int> remap(count,-1);
    for(int owner=0;owner<int(owners.size());++owner){
        PackedVector3Array vertices,ns,faces;
        PackedVector2Array tex,tex2; PackedColorArray cs; PackedInt32Array local;
        std::vector<int> used;
        for(int start:owners[owner])for(int j=0;j<3;++j){
            const int v=indices[start+j];
            if(remap[v]<0){
                remap[v]=vertices.size();used.push_back(v);
                vertices.push_back(positions[v]);ns.push_back(normals[v]);
                tex.push_back(uv[v]);tex2.push_back(uv2[v]);cs.push_back(colors[v]);
            }
            local.push_back(remap[v]);faces.push_back(positions[v]);
        }
        for(int v:used)remap[v]=-1;
        Array arrays;arrays.resize(Mesh::ARRAY_MAX);
        arrays[Mesh::ARRAY_VERTEX]=vertices;arrays[Mesh::ARRAY_NORMAL]=ns;
        arrays[Mesh::ARRAY_COLOR]=cs;arrays[Mesh::ARRAY_TEX_UV]=tex;
        arrays[Mesh::ARRAY_TEX_UV2]=tex2;arrays[Mesh::ARRAY_INDEX]=local;
        Dictionary page;page["arrays"]=arrays;page["faces"]=faces;page["brick_bottom"]=owner;
        page["key"]=key;page["step"]=1;page["triangles"]=local.size()/3;
        page["bytes"]=vertices.size()*56+local.size()*4;result.push_back(page);
    }
    return result;
}
// Surface-net quads straddle the owner's sample boundary. Compare the
// complete triangles within two lattice samples of each face. A different
// triangle order conservatively couples owners even if their surfaces match.
Array triangle_page_rim(Vector3i key,const Array &pages){
    PackedVector3Array points;
    PackedInt32Array indices;
    for(int page=0;page<pages.size();++page){
        const Array arrays=pages[page];
        if(arrays.size()!=Mesh::ARRAY_MAX)return {};
        const PackedVector3Array p=arrays[Mesh::ARRAY_VERTEX];
        const PackedInt32Array ix=arrays[Mesh::ARRAY_INDEX];
        if(ix.size()%3)return {};
        for(int i=0;i<ix.size();i+=3){
            Vector3 face[3];bool near=false;
            for(int j=0;j<3;++j){
                if(ix[i+j]<0||ix[i+j]>=p.size())return {};
                face[j]=p[ix[i+j]];
                near|=face[j].x<=key.x+2||face[j].x>=key.x+key.z-2||
                      face[j].z<=key.y+2||face[j].z>=key.y+key.z-2;
            }
            if(near)for(auto &v:face){indices.push_back(points.size());points.push_back(v);}
        }
    }
    Array result;result.push_back(points);result.push_back(indices);return result;
}
int changed_rims(Vector3i key,const PackedVector3Array &a,const PackedInt32Array &ai,
                 const PackedVector3Array &b,const PackedInt32Array &bi) {
    if((key.z!=16 && key.z!=32) || ai.size()%3 || bi.size()%3)return 15;
    int mask=0;
    for(int side=0;side<4;++side){
        const int axis=side<2?0:2;
        const float limit=(axis==0?key.x:key.y)+(side%2?key.z-2:2);
        auto next=[&](const PackedVector3Array &points,const PackedInt32Array &indices,
                      int &cursor,Vector3 (&triangle)[3]){
            while(cursor<indices.size()){
                bool near=false;
                for(int j=0;j<3;++j){
                    const int i=indices[cursor++];
                    if(i<0 || i>=points.size())return -1;
                    triangle[j]=points[i];
                    near|=side%2?triangle[j][axis]>=limit:triangle[j][axis]<=limit;
                }
                if(near)return 1;
            }
            return 0;
        };
        int old_cursor=0,new_cursor=0;
        for(;;){
            Vector3 old_face[3],new_face[3];
            const int old_status=next(a,ai,old_cursor,old_face);
            const int new_status=next(b,bi,new_cursor,new_face);
            if(old_status==0 && new_status==0)break;
            if(old_status!=1 || new_status!=1 || old_face[0]!=new_face[0] ||
               old_face[1]!=new_face[1] || old_face[2]!=new_face[2]){
                mask|=1<<side;break;
            }
        }
    }
    return mask;
}
// A replacement may triangulate its interior differently. Its oriented open
// edges are the contract with neighbouring owners. Cancel internal pairs.
bool matching_cut_boundary(Vector3i key,int sides,const PackedVector3Array &before,const PackedInt32Array &old_indices,
                           const PackedVector3Array &after,const PackedInt32Array &new_indices){
    using Edge=std::pair<Vector3,Vector3>;
    std::map<Edge,int> difference;
    auto accumulate=[&](const PackedVector3Array &points,const PackedInt32Array &indices,int sign){
        if(indices.size()%3)return false;
        for(int i=0;i<indices.size();i+=3){
            Vector3 face[3];
            for(int j=0;j<3;j++){
                int index=indices[i+j];
                if(index<0||index>=points.size()||!points[index].is_finite())return false;
                face[j]=points[index];
            }
            for(int j=0;j<3;j++){
                auto a=face[j],b=face[(j+1)%3];
                if(a==b)continue;
                const bool near=((sides&1)&&MAX(a.x,b.x)<=key.x+2)||((sides&2)&&MIN(a.x,b.x)>=key.x+key.z-2)||
                                ((sides&4)&&MAX(a.z,b.z)<=key.y+2)||((sides&8)&&MIN(a.z,b.z)>=key.y+key.z-2);
                if(!near)continue;
                auto edge=std::minmax(a,b);
                difference[Edge(edge.first,edge.second)]+=a<b?sign:-sign;
            }
        }
        return true;
    };
    if(!accumulate(before,old_indices,1)||!accumulate(after,new_indices,-1))return false;
    return std::all_of(difference.begin(),difference.end(),[](const auto &row){return row.second==0;});
}

}
void NativeTerrainCollision::_bind_methods() {
    ClassDB::bind_static_method("NativeTerrainCollision", D_METHOD("same_terrain_faces", "a", "b"), &same_payload<PackedVector3Array>);
    ClassDB::bind_static_method("NativeTerrainCollision", D_METHOD("same_terrain_surface", "a", "b"), &same_terrain_surface);
    ClassDB::bind_static_method("NativeTerrainCollision",D_METHOD("triangle_pages","key","arrays"),&triangle_pages);
    ClassDB::bind_static_method("NativeTerrainCollision",D_METHOD("pack_terrain_surface","arrays"),&pack_terrain_surface);
    ClassDB::bind_static_method("NativeTerrainCollision",D_METHOD("triangle_page_rim","key","pages"),&triangle_page_rim);
    ClassDB::bind_static_method("NativeTerrainCollision",D_METHOD("matching_cut_boundary","key","sides","old_points","old_indices","points","indices"),&matching_cut_boundary);
    ClassDB::bind_static_method("NativeTerrainCollision",D_METHOD("changed_rims","key","old_points","old_indices","points","indices"),&changed_rims);
    ClassDB::bind_static_method("NativeTerrainCollision",D_METHOD("merge_planar_faces","faces"),&merge_planar_faces);
    ClassDB::bind_method(D_METHOD("prepare","faces","triangles_per_piece"), &NativeTerrainCollision::prepare);
}
void NativeTerrainCollisionPiece::_bind_methods() {
    ClassDB::bind_method(D_METHOD("get_faces"), &NativeTerrainCollisionPiece::get_faces);
    ClassDB::bind_method(D_METHOD("get_token"), &NativeTerrainCollisionPiece::get_token);
    ClassDB::bind_method(D_METHOD("resolve","previous"), &NativeTerrainCollisionPiece::resolve);
}
Dictionary NativeTerrainCollision::prepare(const PackedVector3Array &faces, int64_t triangles_per_piece) const {
    const auto begin=Time::get_singleton()->get_ticks_usec();
    const int64_t face_count=faces.size();
    // Bounds limit transient memory and worst-case uninterrupted worker work.
    if(triangles_per_piece<256 || triangles_per_piece>1024 || face_count%3 || face_count>12000000LL)
        return failure("Invalid collision recipe size (256..1024 triangles/piece, at most 4000000 triangles).");
    const auto *vertices=faces.ptr();
    for(int64_t i=0;i<face_count;++i)
        if(!vertices[i].is_finite())return failure("Nonfinite collision vertex.");
    Array pieces;
    const int64_t stride=triangles_per_piece*3;
    for(int64_t at=0;at<face_count;at+=stride) {
        Ref<NativeTerrainCollisionPiece> piece; piece.instantiate();
        piece->faces_=faces.slice(at,MIN(at+stride,face_count));
        const auto bytes=piece->faces_.to_byte_array();
        const auto *raw=bytes.ptr();
        const int64_t byte_count=bytes.size();
        uint64_t hash=14695981039346656037ULL;
        for(int64_t i=0;i<byte_count;++i) { hash^=raw[i]; hash*=1099511628211ULL; }
        // Digest is only a bucket key. resolve() ALWAYS verifies exact faces.
        piece->token_="native-v1:"+String::num_uint64(hash,16);
        pieces.push_back(piece);
    }
    Dictionary out; out["ok"]=true; out["pieces"]=pieces;
    out["prepare_ms"]=double(Time::get_singleton()->get_ticks_usec()-begin)/1000.0;
    return out;
}
Dictionary NativeTerrainCollisionPiece::resolve(const Dictionary &previous) const {
    if(OS::get_singleton()->get_thread_caller_id()!=OS::get_singleton()->get_main_thread_id())
        return failure("Collision shape resolution requires the main thread.");
    if(faces_.is_empty() || token_.is_empty())return failure("Uninitialized collision recipe.");
    const auto begin=Time::get_singleton()->get_ticks_usec();
    Ref<ConcavePolygonShape3D> shape;
    const Variant candidate=previous.get(token_,Variant());
    if(candidate.get_type()==Variant::OBJECT)shape=candidate;
    const bool reused=shape.is_valid() && shape->is_backface_collision_enabled() && shape->get_faces()==faces_;
    const auto matched=Time::get_singleton()->get_ticks_usec();
    if(!reused) {
        shape.instantiate();
        shape->set_backface_collision_enabled(true);
        shape->set_faces(faces_);
    }
    Dictionary out; out["ok"]=true; out["shape"]=shape; out["reused"]=reused; out["token"]=token_;
    out["match_ms"]=double(matched-begin)/1000.0;
    out["cook_ms"]=double(Time::get_singleton()->get_ticks_usec()-matched)/1000.0;
    return out;
}
}
