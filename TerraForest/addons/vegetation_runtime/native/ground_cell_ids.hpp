// SPDX-License-Identifier: 0BSD
#pragma once
#include <array>
#include <cstdint>
#include <unordered_set>

namespace terraforest {
// Duplicate detection for one incoming cell, across all nine species.
// These are the two disjoint ID ranges produced by ground_scatter.hpp.
// Ownership is still checked by the picker using the actual world transform.
// Authored roots and arbitrary legacy IDs retain the full positive int64 range.
class GroundCellIds {
    static constexpr int64_t base_count = 64;
    static constexpr int64_t detail_count = 15 * base_count;
    static constexpr int64_t cells = 63 * 63;
    const int64_t base;
    const int64_t detail;
    std::array<uint64_t, 16> occupied{};
    std::unordered_set<int64_t> other;

public:
    explicit GroundCellIds(int owner)
        : base(1 + owner * base_count),
          detail(1 + cells * base_count + owner * detail_count) {}

    bool insert(int64_t id) {
        if (id <= 0) return false;
        int64_t slot;
        if (id >= base && id < base + base_count)
            slot = id - base;
        else if (id >= detail && id < detail + detail_count)
            slot = base_count + id - detail;
        else
            return other.insert(id).second;
        auto &word = occupied[slot / 64];
        const uint64_t bit = uint64_t(1) << (slot % 64);
        if (word & bit) return false;
        word |= bit;
        return true;
    }
};
} // namespace terraforest
