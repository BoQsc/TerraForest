# Live session beacon

Original code: 0BSD. This small addon demonstrates a new replicated component
family without changing the engine, session router or player code.

`entry.gd` binds an actual `NativeReplicatedValues` owner. That owner provides its
record description, binary validation, dirty records and durable snapshot. The
authority uses the saved owner; clients use a separate projection. An event
updates the small visual marker, so the addon needs no recurring script job.

Disable and reinstall retain the saved native data. A fresh family binding and
complete baseline restore subscriptions; stale numeric family IDs cannot create
a replacement owner. The gameplay and API proofs are recorded in the M06 tracker.

Use the native owner's reflected API and generated codec description when
extending this example. Do not copy its binary field layout into a script or
maintain another manual API/RPC definition.
