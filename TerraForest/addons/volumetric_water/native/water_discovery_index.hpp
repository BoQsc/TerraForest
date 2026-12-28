// SPDX-License-Identifier: 0BSD
#pragma once
#include <array>
#include <cassert>
#include <cstdint>
#include <unordered_map>

namespace terraforest {
// One immutable set of 8x8x8 owners per solve. A cell belongs to at most
// one open component. Once committed, its temporary graph id is no longer
// needed, so the same slot can mark it closed for all subsequent seeds.
template<class Region, class Point, uint64_t (*key)(const Point &), int (*index)(const Point &)>
class WaterDiscoveryIndex {
    static constexpr int unseen = -1;
    static constexpr int closed = -2;
public:
    struct Block {
        const Region *region;
        std::array<int, 512> ids;
        explicit Block(const Region &source) : region(&source) { ids.fill(unseen); }
    };

    // An absent owner is different from an undiscovered cell in a known
    // owner. Neither contributes an adjacency id to the graph.
    class Slot {
        Block *block;
        int offset;
    public:
        Slot(Block *owner, const Point &p) : block(owner), offset(index(p)) {}
        const Region *region() const { return block ? block->region : nullptr; }
        bool settled() const { return block && block->ids[offset] == closed; }
        int id() const { return block && block->ids[offset] >= 0 ? block->ids[offset] : unseen; }
        int index_in_region() const { return offset; }
        void visit(int id) {
            assert(block && block->ids[offset] == unseen && id >= 0);
            block->ids[offset] = id;
        }
        void settle() {
            assert(block);
            block->ids[offset] = closed;
        }
        void discard() {
            assert(block && block->ids[offset] >= 0);
            block->ids[offset] = unseen;
        }
    };

    void bind(uint64_t owner, const Region &region) { blocks.try_emplace(owner, region); }
    Block *find(const Point &p) {
        auto it = blocks.find(key(p));
        return it == blocks.end() ? nullptr : &it->second;
    }
    Slot cell(const Point &p) { return {find(p), p}; }

    // Only use this for points inside the nonnegative water domain. Crossing
    // an owner boundary changes at least one bit above the local 3-bit axis.
    Slot neighbor(Block *owner, const Point &from, const Point &to) {
        assert(owner);
        if (((from.x ^ to.x) | (from.y ^ to.y) | (from.z ^ to.z)) >= 8) owner = find(to);
        return {owner, to};
    }

private:
    std::unordered_map<uint64_t, Block> blocks;
};
}
