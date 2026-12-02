# Desert prototype collider policy

R2, 2026-12-02. Use the existing native model provider with **one inset solid
core per asset**. No shared runtime edits, extra colliders, collision-budget
increases, dynamic bodies or per-instance scripts are introduced.

| Asset | Solid volume in authored local metres | Deliberately non-solid |
| --- | --- | --- |
| Dry shrub | Low woody crown, x/z +/-0.026, y 0–0.11 | Fine stems, twigs and canopy gaps |
| Deadwood | Inner main trunk, x -0.34–0.31, y 0.065–0.10, z -0.005–0.035 | Thin forks, broken ends and silhouette corners |
| Weathered rock | Inner body, x -0.23–0.36, y 0.01–0.34, z -0.18–0.16 | Peripheral facets outside the simplified core |

The boxes approximate actual dense material, not the complete rendering bounds.
Small woody cores allow normal step-over behavior to be qualified later; they
are not advertised as completely pass-through decorations. The rock remains a
solid obstacle. No collider follows individual branch segments or the stone's
triangulation. One material/mesh batch and one reusable box shape per admitted
asset instance keep the path bounded. Existing shape/body limits still apply.

The lifecycle check verifies one positive-volume core inside mesh bounds, below
30 percent of its AABB volume, and actual native physics rays hitting the core
while missing empty silhouette-corner space. The native collection must have
exactly one resident body for that placed test instance. Renderer/collision
orientation follows the same transformed local coordinates.

This settles the prototype proxy policy; it does not certify player traversal
on slopes, vehicle contact, terrain burial or complete dense-field readiness.
Those require production-world tests before placement integration. The measured
64-shape limit per collection is retained: deferred candidates remain explicit,
not silently discarded or fixed by raising limits. Collectible/harvest behavior,
destruction and paid recipes remain unadvertised. Existing saved poses/IDs and
legacy textures are unchanged; these source-only prototypes remain undiscovered.
Automatic scatter stays disabled through visual and performance review.
