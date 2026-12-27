// SPDX-License-Identifier: 0BSD
#pragma once

#include <array>
#include <cstdint>

namespace terraforest {

// One persistent cursor per view. At most two uploads per cover group.
// First offer one page to each waiting group in circular order. Give the
// remaining slots to the longest queues, which would otherwise keep the
// view incomplete after the other groups drain. Do not retain page IDs.
class CoverSchedule {
public:
    static constexpr int GROUPS = 9;
    using Queues = std::array<uint32_t, GROUPS>;

    template <class Upload>
    int publish(const Queues &queued, int slots, Upload upload) {
        if (slots <= 0) return 0;
        int served = 0, count = 0;
        std::array<int, GROUPS> second;
        const int start = cursor;
        for (int j = 0; j < GROUPS; ++j) {
            const int i = (start + j) % GROUPS;
            if (!queued[i] || !upload(i)) continue;
            cursor = (i + 1) % GROUPS;
            if (++served == slots) return served;
            if (queued[i] > 1) second[count++] = i;
        }
        // Keep equal backlogs in circular order. This fixed, tiny list is
        // sorted only when some groups cannot receive a second page.
        if (count > slots - served) {
            for (int j = 1; j < count; ++j) {
                const int item = second[j];
                int k = j;
                while (k && queued[second[k - 1]] < queued[item]) {
                    second[k] = second[k - 1];
                    --k;
                }
                second[k] = item;
            }
        }
        for (int j = 0; j < count && served < slots; ++j) {
            const int i = second[j];
            if (upload(i)) {
                cursor = (i + 1) % GROUPS;
                ++served;
            }
        }
        return served;
    }

private:
    int cursor = 0;
};
} // namespace terraforest
