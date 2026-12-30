# SPDX-License-Identifier: 0BSD
"""Derive NativeBlockPrefab roof ownership from local block coordinates.

A covered top must be a real cube. A clear column also needs a floor.
The full native bake then checks soil over the roof and air below it.
"""


def full_cube(word):
    # Shape 1, any yaw or material, in the three stock block word families.
    return (0 < word < 128 and word & 7 == 1 or 0x800 <= word < 0x880 and word & 7 < 7
            or 0x4000 <= word < 0x4080)


def rectangles(areas, key):
    if not isinstance(areas, list) or not 1 <= len(areas) <= 64:
        raise ValueError(f"{key} needs 1 to 64 rectangles")
    points = set()
    for area in areas:
        if not (isinstance(area, list) and len(area) == 4 and
                all(type(v) is int and -96 <= v <= 96 for v in area)):
            raise ValueError(f"Expected integer cell corners in {key}")
        x, z, end_x, end_z = area
        if x >= end_x or z >= end_z:
            raise ValueError(f"Empty or reversed rectangle in {key}")
        points.update((a, b) for a in range(x, end_x) for b in range(z, end_z))
    return points


def columns(cover):
    top, floor = cover["roof_top_y"], cover["lower_floor_y"]
    if not (type(top) is int and type(floor) is int and -96 < top <= -1 and
            max(-96, top-33) <= floor < top-1):
        raise ValueError("Check the buried roof top and interior floor height")
    roof = rectangles(cover["roof_xz"], "roof_xz")
    interior = rectangles(cover["clear_floor_xz"], "clear_floor_xz")
    if not interior.issubset(roof):
        raise ValueError("Interior clearance extends outside the roof")
    return top-1, floor, roof, interior


def owners(cells, cover, *, surveyed=False):
    height, floor, roof, interior = columns(cover)
    result = []
    for x, z in sorted(roof):
        pos = x, height, z
        # The older survey encloses intentional stair openings and masonry.
        # New stock recipes use the exact footprint and leave openings out.
        if surveyed and (pos not in cells or (x, height+1, z) in cells):
            continue
        if not full_cube(cells.get(pos, 0)) or (x, height+1, z) in cells:
            raise ValueError(f"Missing, obstructed or non-cube roof at {pos}")
        low = floor if (x, z) in interior else height
        if not surveyed and low < height and (x, low-1, z) not in cells:
            raise ValueError(f"Missing floor below {(x, low, z)}")
        result.extend((x, height, z, low))
    if len(result) != 4*cover["expected_cells"]:
        raise ValueError(f"Buried roof ownership changed. Expected {cover['expected_cells']}, found {len(result)//4}")
    return result
