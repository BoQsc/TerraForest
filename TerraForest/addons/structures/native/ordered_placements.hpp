// SPDX-License-Identifier: 0BSD
#pragma once
#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <map>
#include <set>
#include <utility>

// One natural cover row belongs to one species in one newly arrived cell.
// Keep its records off the live indexes until the entire row has passed
// validation. IDs increase within the base and detail layers. Gaps may
// contain unrelated resident IDs, including every other cell's base layer.
namespace terraforest {
template<class Region>
class OrderedPlacements {
public:
    using Pose = std::array<float, 12>;
    using Records = std::map<int64_t, Pose>;
    using Groups = std::map<Region, std::set<int64_t>>;
    static constexpr std::size_t capacity = 1024;

    const Records &records() const { return pending; }
    const Groups &groups() const { return members; }

    // The callbacks check the owner's transform policy and derive its spatial
    // key. No pointer or iterator into the caller's data survives this call.
    template<class Valid, class Locate>
    bool prepare(const int64_t *ids, const float *values, std::size_t count,
                 Valid valid, Locate locate) {
        clear();
        if (!ids || !values || count == 0 || count > capacity) return false;
        int64_t last = 0;
        for (std::size_t i = 0; i < count; ++i) {
            const int64_t id = ids[i];
            const float *t = values + 12 * i;
            if (id <= last || !valid(t)) {
                clear();
                return false;
            }
            auto at = pending.emplace_hint(pending.end(), id, Pose{});
            std::copy_n(t, 12, at->second.begin());
            auto &group = members[locate(at->second)];
            group.emplace_hint(group.end(), id);
            last = id;
        }
        return true;
    }

    // Recheck the live indexes at the point of publication. A stale packet
    // must not replace an edited ID or extend a group with live draw slots.
    // The owner checks its own revision, capacity and locks before adoption.
    bool adopt(Records &live, Groups &regions) {
        if (pending.empty()) return false;
        for (const auto &group : members)
            if (regions.count(group.first)) return false;
        auto next = live.lower_bound(pending.begin()->first);
        for (const auto &entry : pending) {
            if (next != live.end() && next->first < entry.first)
                next = live.lower_bound(entry.first);
            if (next != live.end() && next->first == entry.first) return false;
        }
        // Transfer map nodes at the same ordered gaps. Do not copy transforms,
        // reallocate memberships or perform a tree search for each plant.
        next = live.lower_bound(pending.begin()->first);
        while (!pending.empty()) {
            auto first = pending.begin();
            if (next != live.end() && next->first < first->first)
                next = live.lower_bound(first->first);
            live.insert(next, pending.extract(first));
        }
        regions.merge(members);
        return true;
    }

private:
    void clear() {
        pending.clear();
        members.clear();
    }
    Records pending;
    Groups members;
};
} // namespace terraforest
