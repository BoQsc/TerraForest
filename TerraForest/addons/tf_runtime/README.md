# TerraForest runtime

`engine/` owns package discovery, transactions, world lifetime and opaque saved
sections. `api/` exposes actual commands, queries, inspection and owned services.
The manifest is the package identity; public definitions are discovered from
source and native bindings. There is no separate API member list.

Supply a world context and lifecycle owner in your host. See
`docs/ADDON_WORKFLOW.md` in the project for the small addon examples, prepared
asset packaging, minimal host and measured scope. Compatible script/data addons
can activate live; native ABI changes require process restart. Reflection does
not grant remote authority or certify networking performance.

Original runtime code is0BSD. The native library links the existing MIT Godot
C++ bindings; retain `GODOT_CPP_LICENSE.md` when sharing it. Inherited component
notices and project provenance remain applicable.

Runtime2.2 adds native component records, bounded replication scheduling and
immutable checkpoint-generation readers while retaining existing exclusive
storage ownership and save formats. A component supplies one canonical native
codec and one source binding; authority, relevance and update policy belong to
that binding. `api/replication_source.gd` is the actual extension interface.
The normal launcher/build preparation generates API JSON and Markdown by source
and native reflection into `.build/api_reference`, reusing matching identities.
No parallel API member list or RPC schema needs to be maintained.
