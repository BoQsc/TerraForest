// SPDX-License-Identifier: 0BSD
// Called once, with the exact active set, before publishing any visible blocks.
// Persistent IDs are independent of dense per-world GPU layers.
bool NativeBlockWorld::bind_capacity_surfaces(const PackedInt32Array &ids,const TypedArray<Image> &images,
                                                const PackedInt32Array &metals) {
    if(collision_only||capacity_layers||!chunks.empty()||ids.is_empty()||ids.size()>240||
       ids.size()!=images.size()||ids.size()!=metals.size())return false;
    std::array<int,240> slots{};
    for(int i=0;i<ids.size();++i) {
        if(ids[i]<15||ids[i]>=BLOCK_APPEARANCE_COUNT||slots[ids[i]-15]||unsigned(metals[i])>1)return false;
        Ref<Image> image=images[i];
        if(image.is_null()||image->get_width()!=512||image->get_height()!=512||
           image->get_format()!=Image::FORMAT_RGB8||!image->has_mipmaps())return false;
        slots[ids[i]-15]=capacity_code(i)+1024*metals[i];
    }
    Ref<Texture2DArray> textures;textures.instantiate();
    if(textures->create_from_images(images)!=OK)return false;
    ensure_material();
    Ref<Shader> shader=material->get_shader();
    shader->set_code(String("#define CAPACITY_ARRAY 1\n")+shader->get_code());
    material->set_shader_parameter("capacity_tiles",textures);
    capacity_slots=slots;
    capacity_layers=ids.size();
    return true;
}
int NativeBlockWorld::published_code(int code,uint64_t &codes) const {
    if(code<64) {
        codes|=uint64_t(1)<<(code&~16);
        return code;
    }
    const int slot=capacity_slots[capacity_index(code)];
    return slot?slot|(code&16):-1;
}
