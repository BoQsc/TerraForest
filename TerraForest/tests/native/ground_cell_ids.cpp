// SPDX-License-Identifier: 0BSD
// Standalone C++17 contract for checking all species of a cell together.
#include "../../addons/vegetation_runtime/native/ground_cell_ids.hpp"
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <unordered_set>

namespace {
void require(bool ok) {
    if (!ok) std::abort();
}

void check_cell(int key) {
    terraforest::GroundCellIds seen(key);
    const int64_t base = 1 + key * 64;
    const int64_t detail = 1 + 63 * 63 * 64 + key * 960;
    // The species split changes arrival order. Visit each of the 1,024
    // generated IDs exactly once in a permutation that crosses word edges.
    for (int j = 0; j < 1024; ++j) {
        const int i = (227 * j + 7) % 1024;
        const int64_t id = i < 64 ? base + i : detail + i - 64;
        require(seen.insert(id));
    }
    // A repeat may appear in a later species, after both ranges filled.
    for (int i = 0; i < 64; ++i) require(!seen.insert(base + i));
    for (int i = 0; i < 960; ++i) require(!seen.insert(detail + i));
    require(!seen.insert(0));
    require(!seen.insert(-1));
    require(!seen.insert(std::numeric_limits<int64_t>::min()));
    for (auto id : {base - 1, base + 64, detail - 1, detail + 960,
                    std::numeric_limits<int64_t>::max()}) {
        if (id > 0) require(seen.insert(id));
        require(!seen.insert(id));
    }
}

void mixed_packet() {
    // The old picker accepts arbitrary positive int64 IDs independent
    // of position. Check legacy records on both sides of the fast path.
    terraforest::GroundCellIds incoming(1920);
    std::unordered_set<int64_t> reference;
    for (int i = 0; i < 1280; ++i) {
        const int64_t id = i % 5 == 0 ? (int64_t(1) << 40) + i :
            i % 5 == 1 ? 1 + 1920 * 64 + i % 64 :
            i % 5 == 2 ? 1 + 3969 * 64 + 1920 * 960 + i % 960 : 3 + i % 11;
        require(incoming.insert(id) == reference.insert(id).second);
    }
    terraforest::GroundCellIds next(1920);
    for (auto id : reference) require(next.insert(id));
}
} // namespace

int main() {
    for (int key = 0; key < 63 * 63; ++key) check_cell(key);
    mixed_packet();
    std::puts("GROUND_CELL_IDS_OK");
}
