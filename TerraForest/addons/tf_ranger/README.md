# Ranger package

This package owns the supplied vehicle scene, model, textures, controller and
parked prototype. Its stable package identity remains `terraforest.vehicles`;
the vehicle type remains `terraforest.ranger.v1`. See [provenance](PROVENANCE.md)
and the inherited [0BSD license](LICENSE.txt).

The shared API-2 adapter receives explicit host collision services. Its manifest
requires `tf_vehicles`, which requires `tf_runtime`. Package and saved vehicle
identities are unchanged. The host owns physics cadence; Ranger retains its
120 Hz preference. Native code remains restart-only.

The original body binding remains available for API-1 callers, and the original
demo remains the comparison host. Dedicated-server transport, input scheduling,
headless presentation and capacity qualification remain in the migration tracker.
The API reference is generated from these source definitions and native bindings.
