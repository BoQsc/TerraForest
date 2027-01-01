# Furnishings and SUV runtime art

CC0-1.0. Clyoan v2026.12.26 from [the release inventory](../../../authoring/clyoan/catalog.json)
provides the exact upstream archive, package and file SHA-256 digests. Retain the
[props terms](../../../authoring/clyoan/props/LICENSE.txt) and
[vehicle terms](../../../authoring/clyoan/vehicles/LICENSE.txt) and both adjacent PROVENANCE files.

* Walnut-Door-03-Animated supplies the leaf, hardware and lever and latch animation for door.res and door_motion.scn. The building supplies the jamb. The existing native hinge timing in hinge.json is retained for persisted saves.
* Walnut-Chair-01B, Walnut-Table-05 and Library-Bookcase-04 supply chair.res, table.res and shelf.res. The offline builder fits and combines their geometry and embeds a reduced set of PBR maps. Collision follows the fitted parts.
* SUV-06-Animated supplies the meshes and maps of ../../tf_ranger/assets/SUV.scn and its parked derivative. The vehicle controller owns wheel travel, steering, roll and driver door motion.
* chest.res and chest_motion.scn are original TerraForest assets dedicated under CC0-1.0. The boards, ironwork, studs, lid and grain are constructed by the project builder. No reference mesh, generated reconstruction or external texture is used for the chest.
