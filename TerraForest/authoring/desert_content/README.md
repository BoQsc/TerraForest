# Desert content authoring

The bundled runtime package now lives in `addons/addon_desert_content/` (0.4.0).
Editable original geometry and generated source-texture provenance remain here.
Stable model IDs, the shrub/rock geometry, R6c deadwood and prepared textures
retain their reviewed identities. The package uses existing native model batches
and contributes one bounded native `world.beach` pass during new island creation.
Existing worlds restore their retained model records without a scatter pass.

From the project directory:

```text
python tools/check_desert_content.py
python tools/check_desert_content.py --bake --deadwood-only
python tools/check_desert_coastal.py
python tools/review_desert_beach.py --scatter
```

The bake remains offline only. Scoped deadwood baking rejects changes to other
assets. Shared meshes/materials retain one surface each and 738 combined source
triangles. Two 512-square prepared mipmapped S3TC albedo resources total 350,364
bytes. There are no per-instance scripts, custom shaders or runtime mesh builds.
New code is 0BSD; original assets retain CC0 and the adjacent provenance notices.

Read `docs/DESERT_COASTAL_GENERATION.md` for bounds, save behavior, native
live/frozen parity, measurements and remaining production qualification. Earlier
prototype and rejected geometry comparisons remain in the milestone/visual issue.
Grim Vision surfaces, atmosphere and sky remain separate work.
