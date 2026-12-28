// SPDX-License-Identifier: 0BSD
// Compile as a standalone C++17 test. No renderer or Godot process required.
#include "../../addons/structures/native/ordered_placements.hpp"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <limits>

namespace {
using Packet = terraforest::OrderedPlacements<int>;
using Records = Packet::Records;
using Groups = Packet::Groups;
using Pose = Packet::Pose;

void check(bool ok) {
    if (!ok) std::abort();
}
bool valid(const float *t) {
    for (int i = 0; i < 12; ++i)
        if (!std::isfinite(t[i]) || std::abs(t[i]) > 1048575) return false;
    return t[0] != 0 && t[5] != 0 && t[10] != 0;
}
int region(const Pose &t) {
    return int(std::floor(t[7] / 32));
}
constexpr Pose unit{1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0};

void invalid_rows() {
    Packet packet;
    Records live;
    Groups groups;
    int64_t ids[]{3, 5};
    float poses[24];
    std::copy(unit.begin(), unit.end(), poses);
    std::copy(unit.begin(), unit.end(), poses + 12);
    check(packet.prepare(ids, poses, 2, valid, region));
    for (int64_t last : {3, 1, 0, -4}) {
        ids[1] = last;
        check(!packet.prepare(ids, poses, 2, valid, region));
        check(packet.records().empty() && packet.groups().empty());
        check(!packet.adopt(live, groups) && live.empty() && groups.empty());
    }
    ids[1] = 5;
    poses[23] = std::numeric_limits<float>::quiet_NaN();
    check(!packet.prepare(ids, poses, 2, valid, region));
    check(!packet.prepare(ids, poses, 0, valid, region));
    check(!packet.prepare(ids, poses, Packet::capacity + 1, valid, region));
    check(!packet.prepare(nullptr, poses, 1, valid, region));
    check(!packet.prepare(ids, nullptr, 1, valid, region));
}

void publish(std::size_t count, int gap) {
    std::array<int64_t, Packet::capacity> ids{};
    std::array<float, 12 * Packet::capacity> raw{};
    Records live, expected;
    Groups groups, expected_groups;
    // Existing IDs below, above, and interleaved with both layers.
    for (int i = 0; i < int(count) + 2; ++i) {
        const int64_t id = 1 + gap * i;
        live.emplace(id, unit);
        groups[100].insert(id);
    }
    expected = live;
    expected_groups = groups;
    for (std::size_t i = 0; i < count; ++i) {
        ids[i] = 2 + gap * int64_t(i) + (i >= 64 ? 254016 : 0);
        auto pose = unit;
        pose[3] = float(i);
        pose[7] = float(int(i % 7) * 32 - 40);
        pose[11] = -float(i);
        std::copy(pose.begin(), pose.end(), raw.data() + i * 12);
        expected.emplace(ids[i], pose);
        expected_groups[region(pose)].insert(ids[i]);
    }
    Packet packet;
    check(packet.prepare(ids.data(), raw.data(), count, valid, region));
    const auto *node = &packet.records().begin()->second;
    const auto *member = &*packet.groups().begin()->second.begin();
    const auto first_region = packet.groups().begin()->first;
    raw.fill(0);
    // A competing edit at the last ID must leave every earlier ID private.
    live.emplace(ids[count - 1], unit);
    auto before = live;
    auto old_groups = groups;
    check(!packet.adopt(live, groups) && live == before && groups == old_groups);
    live.erase(ids[count - 1]);
    groups[first_region].insert(1);
    before = live;
    old_groups = groups;
    check(!packet.adopt(live, groups) && live == before && groups == old_groups);
    groups.erase(first_region);
    check(packet.adopt(live, groups));
    check(live == expected && groups == expected_groups);
    check(&live.at(ids.front()) == node);
    check(&*groups.at(first_region).begin() == member);
    check(packet.records().empty() && packet.groups().empty());
    check(!packet.adopt(live, groups));
}
} // namespace

int main() {
    invalid_rows();
    for (int count : {1, 2, 63, 64, 65, 512, 960, 1024})
        for (int gap : {2, 7, 37}) publish(count, gap);
    std::puts("ORDERED_PLACEMENTS_OK");
}
