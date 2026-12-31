# World generation standard

Adopted 31 December 2026. **Every supported seed must produce the full
gameplay promised by the chosen recipe, at the same quality.** This applies
to Shuffle, typed seeds, preview, Generate & play and hosted creation.
Implementation is incomplete. Track gaps and failed cases in the
[generator issue](../issues/world-generator/README.md#seed-reliability).

## Decide what the world owes the player

Before admitting a recipe or changing a Place, identify each dependency,
its minimum quantity, owner, usable access and permitted alternatives.
Use the strictest requirement of any consumer. A quest that relies on an
otherwise optional Place makes its function mandatory.

| Requirement | Examples | Allowed recovery |
| --- | --- | --- |
| Essential gameplay | Safe arrival, respawn, enabled trader, quest targets and return paths | Reserve first. Prove the actual interaction and return trip. |
| Required content | Requested districts, named sites, building mix, crossings and mine levels | Move, turn or use a reviewed equivalent with every required feature. |
| Flexible placement | Collectible coal, supplies, furniture and vehicles | Move within a suitable area. Keep quantity, ownership, access, value and identity. |
| Optional detail | Unpromised scenery or an independent bonus site | Omit only when explicitly optional, with no dangling dependencies or loss of required variety. Record the reason. |

Respect [Island](INHABITED_ISLAND.md) and [Metropolis](METROPOLIS_REGION.md)
counts, distribution and crossing rules. A Frontier expedition needs its
legal round trip. An island with a walking approach still needs a traversable
route with the promised supplies. A marker or straight-line distance alone
cannot establish access. Respect disabled features and existing saves.

## Construct and repair a plan

1. Keep the requested seed. Version the recipe, generator, asset definitions
   and recovery choices. Use stable IDs and deterministic ordering independent
   of cache hits, thread timing or elapsed time. Preserve a valid first choice.
2. Plan terrain and infrastructure together. Reserve viable basins, bridge
   banks, streets, the full mine volume, entrances and travel corridors before
   optional sites. Check the combined final terrain, including voids beneath
   support columns. Use the same native contact rules as publication.
3. On a geometric conflict, try a nearby legal position, rotation or
   equivalent layout. Then move the site, replan its dependent district and
   connections, and finally use a constructive regional layout. Try only
   relevant alternatives. Bound work by candidate counts, skip known failed
   choices and check cancellation. Keep unrelated valid work intact.
4. Every preset needs a feasible last layout by construction. Reserve the
   required land, water, grades and connections first, then vary the terrain
   within those constraints using the same seed. Document the bounds that
   make the layout feasible for every supported setting. A finite retry loop
   or a passing seed sample cannot supply this guarantee.
5. Apply the [world-building standard](WORLD_BUILDING_STANDARD.md) at every
   step, including 2 m fill and 3 m cut for ordinary sites. Preserve terrain
   character, diversity, structural support, collision, water, grade, road
   widths, entrances and navigation. Never flatten a region, raise budgets,
   change seeds or remove gameplay to get a pass.

## Publish one consistent result

Run native checks on the planned edits before expensive baking. Cover spawn,
routes in both directions, required resources, quest dependencies, footprint
and capacity limits, including command bytes and save sections. Preview and
creation must agree on the accepted plan. Include any alternative that changes
the plan in its versioned identity. Use [native jobs and binary records](NATIVE_GENERATION.md)
for generation work. Keep scene and UI coordination in the engine bridge.

When a conflict can only be observed on baked terrain, validate any local
replacement against that same terrain revision before mutation. Keep the
original intact on failure. Revalidate affected bounds, access, model and
block contacts and dependent content. Publish one coherent result through
the existing transactions. Persist actual placements and verify restoration.
Never rerun recovery over a player's saved edits.

Report real progress and allow cancellation. Normal placement recovery
requires no player decision. Record seed, versions, site, transform, failed
constraint, attempts, chosen alternative and cost in developer checks.
Do not treat invalid data, changed terrain, cancellation, unavailable
workers, I/O or corruption as geometric conflicts. Retain the final checks
and protect the previous save. Until all fallbacks exist, record exhausted
mandatory fits as defects and keep incomplete worlds unpublished.

## Acceptance

- Replay known failures, seed boundaries, default and extreme supported
  settings, then thousands of reproducibly sampled seeds per preset in
  native planning checks. Keep every failure as a regression case.
- Force each recovery level and its exhaustion. Check deterministic output,
  unchanged valid choices, no duplication or partial writes, cancellation,
  cold and cached previews, and stable identities across source and package.
- Bake representative difficult cases. Traverse from spawn, use the trader,
  reach and complete objectives, collect resources and return. Reopen in a
  fresh process, verify persistence and check host and guest agreement.
  Inspect ground-level and overview images separately for world quality.
- Follow [the cost comparison](FRAME_HEADROOM.md#comparing-system-cost).
  Compare two unchanged runs and matched candidate runs, including worst
  recovery work and downstream effects. Record scope and outstanding checks.
  Keep unqualified changes out of normal play.
