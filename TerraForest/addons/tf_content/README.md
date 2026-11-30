# Prepared world content

A provider extends model_provider.gd and supplies package-local models.json. Each namespaced model owns a NativeStaticBatch and optional save section. Definitions compile on activation; native code owns instances, collision, streaming and generation. place/erase are actor-aware operations discovered from actual callables.

A world.biome descriptor supplies id, name and four bounded parameters: broad scale, edge scale, threshold and gain. World creation compiles these into its native versioned recipe. Its saved compiled field remains usable if the defining pack is absent. These parameters shape the existing vegetation field; new climate, terrain or ecological simulation primitives require a reusable native extension and restart.

A model may name a biome for optional native outdoor generation. Ordinary recipes and the sealed legacy model codec remain unchanged. Active models join world overlap/focus/readiness queries through package-owned batches. Missing model packs retain opaque native poses and stable identities; reactivation restores before publication. Limits: eight models per provider, 64 optional world collections, existing global command/state admission limits, 128 nearby collision bodies per optional model and the existing 4096-placement generation cap. Large production content needs representative cost/quality qualification.
