# Shared-session reconnect admission

- Status: Local optional-item/save restoration passes442 functional checks; actual two-client normal chest contention and original gameplay/save pass271. Native paid contention passes38 building checks within169 affected strict checks. Impaired cold T99, simultaneous gathering/collateral, crash/durability, costs and physical-device qualification remain open.
- Updated: 2026-12-07. Fix/build: uncommitted M07 candidate.
- User review: Not reviewed; physical-computer acceptance remains open.
- Symptom: A second normal Join into the same owned world fails with “Owned session cache admission refused.” A host-only stop also leaves its volatile profile binding until a deferred callback.

## Evidence

No appearance comparison is claimed. The actual failed second join and exact fresh-authority restoration assertions are retained in [the two-epoch receipt](../../reports/coop_gameplay/s02_profile_restart/20261205T131436Z/run.json). Its first epoch passes functionally; its second fails. The pre-existing single client shutdown leak remains independent.

## Changes and verification

Scene startup created `derived/` inside the immutable CAS. The native cache correctly refused that unexpected directory on reopening. Presentation and derived outputs now use owned siblings. Under a valid same-world exclusive lease, the native owner can relocate only those recognized legacy children; it preserves existing sibling data separately and continues rejecting foreign worlds, links and unknown directories. It never deletes or merges their bytes.

The [new native reproduction](../../reports/coop_gameplay/s02_cache_restart_before/20261205T132401Z/run.json) fails before correction (232 passes/one new failure). The [repair batch](../../reports/coop_gameplay/s02_cache_restart_after/20261205T132817Z/run.json) passes236 cache,66 profile and357 existing session/player/building assertions (659 total). [Compilation and reflected API](../../reports/coop_gameplay/s01_script_api/20261205T132842Z/run.json) pass. Profile source teardown now releases bindings synchronously. All4579 protected entries and working changes remain unchanged.

## Reproduced correction and remaining checks

The [repaired two-epoch repeat](../../reports/coop_gameplay/s02_profile_restart/20261205T133638Z/run.json) passes95 functional assertions: host24/client22, fresh host26/client23. It restores exact native profile/reward/progression and host inventory, the same credential/profile and inventory without starter refill, a successful warm join, another native inventory action and immediate zero active bindings after stop. Each epoch preserves all4579 protected entries and working/source identities. The [host-only stop proof](../../reports/coop_gameplay/s02_host_only_stop_after/20261205T134415Z/run.json) separately passes120 assertions, including the no-domain case. Broader moving-region/addon/impairment and physical-device recovery remain open. Keep the known strict exit leak explicit. Complete M07's unrelated remaining gates and PC01–PC12 before committing; this partial repair closes none of those gates.

## Reproduce / history

Run `python tools/run_coop_session.py --profile-restart` through its admitted receipt-owned lifecycle. It creates no island/export/source copy and uses one writable delta over the protected island plus isolated client userdata. Earlier failed evidence stays cold-restorable. Preserve personal saves.

Relevant source: [scene cache placement](../../demo/world.gd), [native CAS owner](../../addons/world_runtime/native/session_world.cpp), [profile lifecycle](../../addons/addon_coop_gameplay/gameplay_domain.gd), [inventory source](../../addons/addon_coop_gameplay/inventory_source.gd).

## Shared storage and persistent profiles — 2026-12-05

The [normal two-epoch repeat](../../reports/coop_gameplay/s02_profile_restart/20261205T174724Z/run.json) passes153 functional assertions (host25/client50, fresh host27/client51). Both clients use real E input to open and close a chest and the existing Take/Store controls. Exact shared contents, private inventory metadata and the same credential/profile survive actual authority save and fresh-process restoration. Both epochs preserve all4579 protected save entries and source/work hashes. Strict verification still records the independently reproduced client exit leak; this is one physical computer, without full-HUD, gathering or physical-device acceptance.

This proof exposed missing general static-object replay and a per-container revision mismatch after restoration. Static changes now use the existing native placement-patch codec and world journal, with bounded native scope closure and actual render/collider fences. Private storage frames carry the target container's revision; the global store revision only triggers dirty publication. The [native revision reproduction](../../reports/coop_gameplay/s03_container_revision_before/20261205T174056Z/run.json) fails before correction; [the corrected batch](../../reports/coop_gameplay/s03_container_revision_after/20261205T174132Z/run.json) passes258 checks. Earlier integration failures, including the interrupted Windows cleanup receipt, remain retained.

Scoped [legacy-lineage controls](../../reports/coop_gameplay/s02_lineage_fixed/20261205T180117Z/run.json) pass193 assertions. Explicit writable-host preparation initializes the existing native identity manifest before profiles bind, without inventing original-location archives. Clients receive no filesystem capability; an existing lineage-free prototype profile table is retained and refused instead of silently rekeyed. Managed scripts and reflected API pass at [the current compiler receipt](../../reports/coop_gameplay/s01_script_api/20261205T181054Z/run.json). Actual integration of that new preparation hook, remaining M07 gameplay/recovery checks and PC01–PC12 stay open.

<!-- M07-S04-NATURAL-CHECKPOINT -->
Current M07 gathering qualification remains open. The expanded run `reports/coop_gameplay/s02_profile_restart/20261205T220911Z/run.json` passes actual normal E collection but fails three hatchet/terrain outcome assertions; no second epoch ran. All4579 protected entries and source/work hashes remain unchanged. The inspected client capture shows the final terrain aim on a road surface; no successful excavation is claimed. Actual live-ray target preconditions and bounded command diagnostics are now added for the repeat.

A separate canonical capture-order defect is reproduced at `reports/coop_gameplay/s04_order_repro/20261205T221847Z/run.json`: a later direct ground action could overtake an earlier field/ground encoding job and the older companion could resurrect an authored plant. Monotonic capture order corrects the native reproduction and634 affected controls at `reports/coop_gameplay/s04_order_fixed/20261205T221925Z/run.json`; real integrated repetition remains required. Earlier187 functional profile/tree restart and92 functional shoreline proofs remain scoped historical evidence. No M07 commit or physical-device qualification.

## Dedicated forest readiness after harvest — 2026-12-06

Collision-only trunk removal retained its chunk reservation. Reconciliation tried to remove the already absent native trunk again and latched forest collision readiness false, freezing authoritative movement after gathering. The actual before-fix owner controls reproduce both reconciliation and retirement failures; [the correction](../../reports/coop_gameplay/s05_forest_harvest_fixed/20261206T150344Z/run.json) passes182 affected assertions. Native deletion remains strict. [One-client dedicated gameplay](../../reports/coop_gameplay/s05_dedicated_scene/20261206T151553Z/run.json) passes192 functional assertions, and [two independent clients](../../reports/coop_gameplay/s05_dedicated_pair/20261206T153547Z/run.json) pass216, including actual terrain/gather/craft/build/addon/save and private isolation. Every process exits0 with4579 protected entries and source/work hashes unchanged. The inherited strict client shutdown leak remains; broad recovery and physical-device acceptance are unfinished. Diagnostic images do not constitute user visual approval.

## Writable dedicated shoreline lifecycle — 2026-12-06

The writable data host incorrectly retained the pinned-reader water mode, allowing terrain changes without the native water settlement lifecycle. The before receipt retains2 failures. Writable hosts now bind the existing loading/settlement callbacks; immutable readers keep their query-only behavior. Native preparation also exposed an untyped empty-array retry in shared stroke submission; its failure remains retained. [Actual shoreline edit/save/reopen](../../reports/coop_gameplay/s05_authority_water/20261206T155540Z/run.json) passes15 strict assertions, [read-only authority](../../reports/game_session/s05_water_reader_after/20261206T155631Z/run.json)27, and [affected originals](../../reports/coop_gameplay/s05_water_originals_after/20261206T155719Z/run.json)1965. Exact terrain and27 changed water regions survive fresh data-host owners and all4579 protected entries/source/work guards pass. Current full network repetition and broader physical/fault qualification remain required; no visual/user approval is claimed.

## Current normal gameplay and fresh restart — 2026-12-06

[Current actual two-epoch validation](../../reports/coop_gameplay/s02_profile_restart/20261206T163905Z/run.json) passes323 functional assertions (37/163 then38/85), exact private/world restoration, all4 exits0 and4579 protected save/source/work guards. Strict client shutdown leaks remain. The corrected remote capture was inspected: capsule and held tool are visible and local first-person arms are excluded; no full-character/user visual acceptance is claimed. One earlier scene-preparation disconnect remains unattributed, with its failed receipt retained; the later pass does not close general admission reliability. Diagnostic callback and E-target fixture errors were separately reproduced/corrected. Physical cases, broader recovery/fault/interest/addon/cost and final audit gates remain open.

## Legacy worlds and missing-pack equipment — 2026-12-06

[Actual legacy save recovery](../../reports/coop_gameplay/s02_legacy_recovery/20261206T170745Z/run.json) passes19 strict assertions using a canonical leased/atomic native overlay, original products, ordinary hosting, profile issuance/save/fresh restoration and the same credential. Inventory remains exact; no location originals are fabricated. Missing-pack equipment factory validation used the wrong schema; [the before check](../../reports/coop_gameplay/s06_equipment_catalog_before/20261206T171053Z/run.json) fails, historical preparation fixes restore, and a second check exposes stale live catalog links. Native schema-root linking now validates every immutable contract before mutation; [1586 affected controls](../../reports/coop_gameplay/s06_equipment_catalog_fixed/20261206T171715Z/run.json) and [final60 inventory/111 profile checks](../../reports/coop_gameplay/s06_catalog_link_admission/20261206T171900Z/run.json) pass. Existing inventories/equipment observe later native contracts without per-item transport definitions. Final native matching, current integration and broader addon/fault/device gates remain open.

## Impaired cold join admission — 2026-12-06

[Actual moderate raw UDP pair](../../reports/coop_gameplay/s06_fault_moderate/20261206T174037Z/run.json) fails the existing120s world-admission deadline on both clients.554/521 datagrams dropped and1200/1087 duplicated; queues remained bounded69/68 datagrams. Gameplay and input blackout were not reached. Original saves/source/work guards pass. [Existing controls](../../reports/coop_gameplay/s06_transfer_before/20261206T174415Z/run.json) pass445 assertions. T99 remains an affected blocker; investigate application spans/transfer progress without raising timeouts or budgets.

Smaller-span candidate: [447 local controls](../../reports/coop_gameplay/s06_transfer_datagram_after/20261206T174809Z/run.json) pass, but [the actual repeat](../../reports/coop_gameplay/s06_fault_moderate/20261206T175141Z/run.json) again times out and transfers fewer bytes. Rejected; native transfer source restored exactly. T99 remains open. Separate gameplay-only impairments do not qualify cold bootstrap.

## Live gameplay impairment — 2026-12-06

[Moderate gameplay faults](../../reports/coop_gameplay/s06_fault_moderate_gameplay/20261206T180417Z/run.json) reach actual two-client play and paid block/addon placement. Recollection fails with cascading missing-tool/ground/observer assertions; blackout is not exercised. T100 remains open. Production E gives aimed ground cover priority, so the fixture now fences an ordinary upward aim and records/validates the collected item. Original native action/reach/metadata rules are unchanged; actual repeat is required before attribution. Protected saves/source/work guards pass; unrelated shutdown leaks remain separately retained.

## Profile command/projection fence — 2026-12-06

[Repeat](../../reports/coop_gameplay/s06_fault_moderate_gameplay/20261206T181828Z/run.json) restores exact actual pickaxe metadata and public removal; all23 observer checks pass. Skill readiness and a walking fixture stationary fence fail. [Headless before proof](../../reports/coop_gameplay/s06_profile_receipt_before/20261206T182815Z/run.json) reproduces two early-unlock defects: native crafting/clothing projections arrive before their command receipt, but the HUD enables another gesture while its command port remains pending. T101 is an affected M07 repair. The walking adapter also keeps strafe/jump held while waiting stationary; its ordinary input release is corrected separately. Integrated and blackout qualification remain open.

Shared profile completion repair: [268 affected controls](../../reports/coop_gameplay/s06_profile_receipt_fixed/20261206T183229Z/run.json) and [1532 original input/item regressions](../../reports/coop_gameplay/s06_profile_originals/20261206T183314Z/run.json) pass. Actual native delayed-XP and maximum-level zero-XP crafts and both receipt/component arrival orders are covered. [Intermediate control](../../reports/coop_gameplay/s06_profile_receipt_after/20261206T183047Z/run.json) lacked a positive equipment receipt; fixture corrected without changing original end-state expectations. Current compiler/API and real impaired gameplay/blackout qualification remain pending.

## In-flight cosmetic/user command arbitration — 2026-12-06

[Actual moderate repeat](../../reports/coop_gameplay/s06_fault_moderate_gameplay/20261206T184203Z/run.json) reaches play, but first drag collides with an in-flight carried-selection command and refuses before mutation. [Real ENet before proof](../../reports/coop_gameplay/s06_action_slot_before/20261206T185227Z/run.json) reproduces74 passes/1 failure using the original dispatcher and native inventory. T102 maps one bounded local pending intent, preserving wire/dispatcher/native queue limits and cancelling on prerequisite rejection or identity/view changes. Required actual gameplay/blackout qualification remains open; unrelated exit leaks stay separately retained.

Bounded gameplay arbitration: [current82 native/ENet controls and original item/input regressions](../../reports/coop_gameplay/s06_action_slot_cancellation/20261206T190036Z/run.json) pass, with [affected original domain/session controls](../../reports/coop_gameplay/s06_action_slot_api_after/20261206T185843Z/run.json). One local pending intent uses the original dispatcher/wire and encoding bounds. Overflow, quiescence, prerequisite refusal, view/generation changes and actual disconnect cancellation preserve native inventory. [Intermediate lifetime error](../../reports/coop_gameplay/s06_action_slot_after/20261206T185449Z/run.json) is retained; request identity is captured before replacing the slot. Current full-candidate live impairment/blackout and cold-join qualification remain required.

## Native bootstrap credits — 2026-12-06

[Current writer](../../reports/coop_gameplay/s06_fault_moderate_gameplay/20261206T190920Z/run.json) passes normal inventory/pickup/clothing/crafting/skill/building; observer admission fails with source input queue exhausted. [Native before controls](../../reports/coop_gameplay/s06_transfer_credit_reproduced/20261206T192443Z/run.json) reproduce premature end-credit release and input slots held after consumption during output I/O (234 passes/2 failures). Original53 manifest/163 transport controls pass. T103 maps explicit verified product completion and consumed-slot release plus16-request admission within unchanged64-job/256KiB bounds. Network frame version changes explicitly; canonical save/manifest formats stay compatible. Matched builds and actual pair/fault/blackout repeats remain required.

Native credit repair: [764 controls](../../reports/coop_gameplay/s06_transfer_credit_after/20261206T193137Z/run.json) and [completion/old-wire refusal checks](../../reports/coop_gameplay/s06_transfer_credit_refusal/20261206T193450Z/run.json) pass,766 distinct assertions in total. [All16 native targets](../../reports/coop_gameplay/s07_native_pairs/20261206T192856Z/run.json) match. Explicit verified completion retains end credits, consumed inputs release before output I/O, and16 request slots accompany48 frame credits inside the original64 jobs/256KiB. Wire version2 is explicit; canonical manifest/save formats remain1/unchanged. Full managed compilation and actual pair/fault/blackout validation remain required.

## Actual moderate gameplay and blackout — 2026-12-06

[Current run](../../reports/coop_gameplay/s06_fault_moderate_gameplay/20261206T194658Z/run.json) passes183 initiating/23 observer assertions, genuine2.7s input blackout (40 writer datagrams dropped), same connection/epoch/generation, fresh fenced view and exact private-data restoration. Host real save and saved2-profile assertion pass; no native queue refusal. Overall run still fails an early host fixture assertion (31 pass/1 fail), because observer readiness alone does not establish writer readiness. T104 now requires both actual private-baseline markers and an explicit final check that the unchanged exact2 body/profile assertion ran. Repeat required; existing client exit leaks remain separately retained.

## Current moderate gameplay repeat — 2026-12-06

[Current run](../../reports/coop_gameplay/s06_fault_moderate_gameplay/20261206T195746Z/run.json) passes all235 functional assertions (host33/writer179/observer23), all exits0 and every source/save/work guard. The two independent readiness markers exercise the original exact2-body/profile assertion and final save. Actual2.7s input blackout drops39 writer datagrams and recovers on the same connection/epoch/generation with a fresh fenced view and exact private state. Strict receipt remains false only for known client shutdown leaks. Gameplay-only loss after clean entry does not qualify impaired cold join, severe reliability or physical-device checks.

## Impaired cold join after credit correction — 2026-12-06

[Current run](../../reports/coop_gameplay/s06_fault_moderate/20261206T201323Z/run.json) still fails both real cold clients at the original120s world-admission deadline under50ms RTT/20ms jitter/1% loss/2% duplicates. No queue refusal, no playable entry, no gameplay or blackout. All preservation guards pass. T99 remains open; verified native credit correctness and clean admission do not establish impaired delivery speed.

## Severe gameplay and optional building lifecycle — 2026-12-06

[Current run](../../reports/coop_gameplay/s06_fault_severe_gameplay/20261206T203233Z/run.json) passes all240 functional assertions, all exits0 and preservation guards, under100ms RTT/20ms jitter/5% loss/2% duplicates and burst loss after clean entry. Ordinary live Disable/Remove/reinstall retains exact paid block/model placements, collision and private state. A2.7s input blackout drops22 writer datagrams and recovers a fresh fenced view on the same connection/epoch/generation. Host saves successfully. Strict known exit leaks remain; impaired cold admissionT99, host provider/item lifecycle, physical-device and performance gates are not closed.

## Cold delivery candidate — 2026-12-07

[Cache-only production repeat](../../reports/coop_gameplay/s06_fault_moderate/20261206T220250Z/run.json) still times out both cold clients at120s; all save/source/work guards match. [Wire3 native candidate](../../reports/coop_gameplay/s06_terminal_span_after/20261206T221727Z/run.json) passes781 affected assertions and exact128-product delivery in38 delayed rounds versus56 before;32/32 balancing alone was unchanged. Hash validation, atomic cache publication, explicit verified completion and full byte/frame credit limits remain. Save/manifest formats stay1; wire1/2 refuse. [Matched native builds](../../reports/coop_gameplay/s07_native_pairs/20261206T221534Z/run.json) and [full compilation/API](../../reports/coop_gameplay/s01_script_api/20261206T221848Z/run.json) pass. Actual current cold repeat, final workload/cost/fairness and two-device gates remain open.

## Actual wire3 impaired cold pair — 2026-12-07

[Current run](../../reports/coop_gameplay/s06_fault_moderate/20261206T222431Z/run.json) fails the pair: one cold client enters normal play/private profile; the initiating client hits120s admission timeout. Observer two-player/mutation checks and host watchdog/two-profile checks consequently fail; wrapper also records Win10054. No gameplay/blackout proof ran. All final protected/input/work guards pass. T99 stays open;781 native passes and56→38 simulated rounds do not establish reliable production cold entry or final performance. Clean gameplay/fresh-process restoration on this candidate remains required.

## Current clean gameplay and fresh-process restore — 2026-12-07

[Current wire3 run](../../reports/coop_gameplay/s02_profile_restart/20261206T223549Z/run.json) passes all335 functional assertions (37/170/38/90), all4 process exits0, both epoch and final source/save/work guards. Real saves and fresh host/client owners restore exact private inventory/equipment/progression/chests, public depletion/terrain, paid blocks and addon native identities/transforms without starter refill. Captured marker/held-tool/restored-chest views inspected for that scope. Strict known client leaks remain. Impaired coldT99, current dedicated severe repeat, crash/receipt/cost and physical-device gates stay open.

## Current severe recollection failure — 2026-12-07

[Current run](../../reports/coop_gameplay/s06_fault_severe_gameplay/20261206T225338Z/run.json) passes host32 functional checks/save but fails writer recollection (150 pass/5 fail) and observer consequences (18 pass/2 fail). No matching E receipt, item still dropped; blackout and addon lifecycle do not run. Root causeT107 remains unconfirmed. Test-only bounded request/local-terminal/receipt diagnostics added; production unchanged. Data-only authority startup also records wrong/null water render RIDs at lake_world:_stage_render_owner713/722 and one DummyMesh leakT108; attribution remains open. All final save/source/work guards pass. Earlier wire2 severe240 and current clean335 are scoped evidence, not current severe qualification.

## Recollection cause and bounded correction — 2026-12-07

[Diagnostic repeat](../../reports/coop_gameplay/s06_fault_severe_gameplay/20261206T231353Z/run.json) records drop4 success, obsolete same-slot selection5 refused Inventory changed, E6 cancelled locally with Previous action refused, then selection5 retry success. The authority already updates held contents after native inventory changes. Client now sends only slot changes and drops the unused item tracker; exact revision guards/cancellation remain. [Before](../../reports/coop_gameplay/s06_carried_slot_native_before/20261206T232835Z/run.json) reproduces the redundant request; [affected455](../../reports/coop_gameplay/s06_carried_slot_after/20261206T233036Z/run.json) and [original1532](../../reports/coop_gameplay/s06_carried_slot_originals/20261206T233215Z/run.json) pass1987 distinct assertions. Initial fixture/alternative failures stay retained. Full severe repeat, current API/compiler, water-renderT108 and coldT99 remain required.

## Headless water presentation correction — 2026-12-07

[Before](../../reports/coop_gameplay/s05_authority_water/20261206T233904Z/run.json) fails both no-scene-mesh authority expectations. The guard preserves native faces/bounds and water publication while skipping ArrayMesh/MeshInstance allocation headlessly. [Current shoreline17](../../reports/coop_gameplay/s05_authority_water/20261207T033507Z/run.json) and [original water/terrain/gather287](../../reports/coop_gameplay/s06_headless_water_originals/20261207T033758Z/run.json) pass, including native quantities, collision, real save and exact fresh reload. [Intermediate startup stall](../../reports/coop_gameplay/s05_authority_water/20261206T234135Z/run.json) remains unattributedT109:13 passes then fresh startup failure/outer watchdog; failure-only diagnostics were added, production unchanged for the successful repeat. Full current multiplayer/startup/teardown remains required; no general renderer/leak closure claimed.

## Gathering presentation caller correction

[Actual severe run](../../reports/coop_gameplay/s06_fault_severe_gameplay/20261207T040538Z/run.json) now recollects the correct pickaxe but stops on an introduced third-argument call left in begin_gather after the read-only selection API changed. [Actual-provider before regression](../../reports/coop_gameplay/s06_gather_presentation_before/20261207T041321Z/run.json) reproduces it. [Final532 affected assertions](../../reports/coop_gameplay/s06_gather_presentation_verified/20261207T041745Z/run.json) pass after correcting the caller and using the existing stop lifecycle for cleanup; the [intermediate fixture cleanup failure](../../reports/coop_gameplay/s06_gather_presentation_after/20261207T041415Z/run.json) remains retained. Full current severe replay and compiler/API remain required. Every final preservation guard passes; no milestone closure claimed.

## Current corrected severe pair

[Current244 functional assertions](../../reports/coop_gameplay/s06_fault_severe_gameplay/20261207T042527Z/run.json) pass on the corrected candidate:33 host/188 writer/23 observer, all exits0, real host save and final protection/source/work guards.100ms RTT/20ms jitter/5% loss/2% duplicates/bursts are applied;39 writer datagrams are dropped in the2.7s input blackout, with same connection/epoch/generation and exact private-state recovery. Ordinary live building Disable/Remove/reinstall preserves native identities/collision and private bytes. T107/T110 scoped corrections pass actual replay plus532 affected controls and [full compiler/API](../../reports/coop_gameplay/s01_script_api/20261207T041911Z/run.json). Strict receipt remains false only for known client ObjectDB shutdown leaks. ColdT99, broader addon/durability/performance and physical-device gates remain open. Rendered captures inspected only for their shown tool/building/HUD scope.

## Current impaired cold admission remains failed

[Current043613 repeat](../../reports/coop_gameplay/s06_fault_moderate/20261207T043613Z/run.json) admits the writer but the observer times out during transfer at the original120s deadline. All final protection/source/work guards pass. The driver continued gameplay after its peer failed, then touched a freed scene after the host watchdog; dependent gameplay now exits through normal Leave while retaining the original failure. Added bounded native transfer/window/cache and once-per-source codec diagnostics to attribute the admission cost before a production change. No timeout or storage limit changed; this run does not qualify pair gameplay or blackout.

## Water source amplification and current cold result

[Before source sample](../../reports/coop_gameplay/s06_water_source_before/20261207T045834Z/run.json) reads124,598,413bytes for764,454exact product bytes. [After](../../reports/coop_gameplay/s06_water_source_after/20261207T050241Z/run.json) reads764,454bytes with no retained whole pack; all10 checks pass, isolated elapsed380,653→8,590us. [822 original controls](../../reports/coop_gameplay/s06_water_span_originals/20261207T050303Z/run.json) cover source corruption/truncation/recovery/inherited-overlay, water save/query/lifecycle and transfer/scheduler. Full pack authentication at enumeration, exact source size and complete product hash remain. [Current actual cold pair](../../reports/coop_gameplay/s06_fault_moderate/20261207T051237Z/run.json) still fails one client at120s while the other prepares the world. Runner stops dependent owned processes without the previous script-error/Win10054 cascade; final saves/source/work guards pass. T111 is a scoped I/O correction, T99 remains an admission blocker. No timeout/format/budget change or physical/full-performance qualification inferred.


T113 scoped repair checkpoint: `s06_item_restore_baseline/20261207T080907Z` reproduced the strict startup rejection (36pass/1failure). `s06_item_restore_after/20261207T081630Z` passes315 and expanded `s06_item_restore_safety/20261207T081835Z` passes323, including47 item checks. Saved historical contracts now prepare isolated native validation owners before early backend admission; malformed/missing/conflicting contracts and truncated payloads remain rejected, real derived corpse/trader codecs retain their constraints, live state and exact original save bytes are unchanged. Matched native pairs081427 and full compiler/automatic API081916 pass. Actual fresh absent-package host/client restoration remains pending; no full M07 or physical-device closure.


T114 retained correction: production `s02_profile_restart/20261207T082444Z` rejected before gameplay because the first T113 projection copied the complete player schema into a distinct merchant schema. Real merchant fixture `s06_item_catalog_before/20261207T082811Z` reproduces41pass/4failures. The supplier now contributes only its owned historical addon contracts; existing merchant base contracts remain unchanged. `s06_item_catalog_after/20261207T082940Z` passes323 and `s06_item_drop_originals/20261207T083040Z` passes1532 universal/physical/original-size/G assertions, with exact original-save/source/work guards. Full compiler/API083200 passes. Clean actual absent-package host/client restart is still required.


T113/T114 production verification: `reports/coop_gameplay/s02_profile_restart/20261207T083400Z/run.json` passes390 functional assertions (44host/193client/41freshhost/112freshclient), all four exits0, both epochs and final original-save/source/work guards. Host removes the optional item package before real Save, then a fresh host restores historical contracts and exact native profiles/chest/paid construction with files absent. Fresh client resumes exact private state, worn item17, ordinary Take/Store and live reinstall; no second starter grant. Scoped startup repairs are verified. Strictfalse remains only the independently recorded client exit leaks. Inspected client_restart.jpg and host_restart.remote.jpg show chest/held-tool/HUD/placeholder scope; no broad visual/device acceptance. Future-item G/E and required provider/codec refusal remain open.


Future addon-item G/E proof `reports/coop_gameplay/s05_hud_scene/20261207T084856Z/run.json` passes268 functional assertions (44host/224client), both exits0 and all epoch/final preservation guards. The actual unknown worn addon item uses the original generic G/E path, host physics, exact metadata/private debit/recollection and normal chest reopen, then existing live package lifecycle and real Save. No item-specific production/router statement or extra image. Full compilation/API085432 passes; earlier084435 failed only report admission, retained alongside exact cold recovery085400. Known client exit leak remains. Current fresh-process repeat and required provider/codec refusal remain separate.


T115 retained fresh G/E repeat: `reports/coop_gameplay/s02_profile_restart/20261207T090104Z/run.json` passes the first269 functional checks and all final preservation guards, then fails the fresh client original KEY1 pickaxe/held-view assertion after optional tool equip. Unknown-item G/E and lifecycle themselves pass. Normal full-belt equip can displace an earlier item; test driver now restores its original belt fixture through real authoritative HUD transfers, preserving exact native metadata and original key expectations. Bounded belt/presentation diagnostics retained; no production cause assumed. Full compiler/API091522 passes. Corrected fresh production repeat still required.


Current addon G/E restart `reports/coop_gameplay/s02_profile_restart/20261207T092013Z/run.json` passes442 functional assertions (44host/217client/41freshhost/140freshclient), all four exits0, both saved epochs and all original-save/source/work guards. T115 diagnostic confirms the original pickaxe wear2/count1 displaced from belt0 to backpack10; ordinary authoritative HUD transfer restores its exact native row before the unchanged KEY1/held-view assertion, now passing. T113/T114/T115 scoped corrections are verified, normal addon G/E/lifecycle and absent-package save/reload work in this local scope. Strictfalse remains only known client exit leaks. Inspectedclient_restart.jpg shows normal held pickaxe/chest/HUD; no broad world-quality/device approval. Required provider/codec refusal and broader concurrency/durability/cost/device gates remain open.


T116 missing-required-addon verification `reports/coop_gameplay/s06_required_missing/20261207T100946Z/run.json` passes37 functional assertions (27host/10client), both exits0 and all epoch/final guards. Real missing required simulation source refuses with rawcodecs_mismatch, actionable game/addon-version notice, no authoritative remote body, normal browser/context/cache cleanup and no personal world. Host completes real Save. The old failure was the fixture reading consumedlast_error; actual refusal/cleanup worked. Event-based observer correction is verified; runtime cleanup was not changed. Strictfalse remains the known client exit leak. Actual incompatible codec case remains required.


Required incompatible-source verification `reports/coop_gameplay/s06_required_incompatible/20261207T104520Z/run.json` passes39 functional assertions (27host/12client), both exits0 and all epoch/final guards. Actual joining-context publication captures NativePlayerReplica, codec terraforest.player/version2, under the same required source identity; host uses NativeReplicatedValues. Normal codecs_mismatch/actionable notice, never-admitted authority body, browser/cache/context cleanup and real host Save pass. T116 late native-owner observer followed normal source.stop before the error; publication-time capture fixes the fixture without production autoload/cleanup changes. Missing37 and incompatible39 scopes are verified locally; known client exit leak and broader/device gates remain.

## Actual two-player contention checkpoint — 2026-12-07

[Native building contention](../../reports/coop_gameplay/s06_concurrency_after/20261207T105921Z/run.json) passes169 strict assertions versus158 before: two private native owners prepare one site, exactly one complete block/model winner pays, the loser keeps byte-exact inventory and can later place normally. Save quiescence remains closed through actual journal publication. This fixed-context proof does not qualify simultaneous network input.

[The unchanged actual dedicated pair](../../reports/coop_gameplay/s05_dedicated_pair/20261207T111303Z/run.json) passes225 functional checks (33 host,169 writer,23 observer), all exits0 and every epoch/final preservation guard. Strict results retain only known client exit leaks.

[First normal chest contender run](../../reports/coop_gameplay/s06_container_contention/20261207T112821Z/run.json) verifies exactly one last item across actual independent client inventories and byte-exact loser inventory, but fails the new driver reply observation and Store continuation. T117 corrects the driver to observe the request ID already retained by the actual container owner and wait for private/heartbeat readiness. No production transport/container change is made; Store and the complete follow-on proof require repetition. Failed evidence is cold-retained exactly; all4579 protected entries and source/work guards passed.

[Corrected normal two-client contention](../../reports/coop_gameplay/s06_container_contention/20261207T115914Z/run.json) passes271 functional assertions (36 host,189 writer,46 observer), all exits0 and every epoch/final save/source/work guard. Both normal Take commands queue: one native winner and a stale-view loser with byte-exact inventory. Ordinary HUD belt-to-backpack transfer makes the won item selectable in the existing chest panel; normal Store restores both private totals and exact shared stock, independently checked by the actual authority. Both clients then finish original gathering/crafting/paid buildings and real Save. T117 is verified in this fixture scope; both failed attempts remain retained. No production container/UI/transport repair. Strict false remains only the known client exit leaks; no physical/milestone closure.

## Completed-Save crash recovery — 2026-12-07

[Actual two-epoch crash proof](../../reports/coop_gameplay/s06_crash_saved_restart/20261207T122226Z/run.json) passes335 functional assertions. After normal gameplay and completed native compound Save, the test verifies the actual owned host PID and saved-root hash, then terminates only that process handle before graceful owner teardown. The explicit first-host exit1 is intentional; the other three processes exit0. Fresh normal host/client processes reopen the same test delta/private userdata and restore exact saved world/profile/inventory state without another starter grant. Both epochs and every final4579-entry/source/work guard pass. Strict results retain only known client exit leaks. No production save/codec/transaction-framework change. Unsaved rollback, before-publication, lost-acknowledgment/new-authority cases and physical-device qualification remain open.

## Controlled unsaved rollback — 2026-12-07

[Actual controlled fault proof](../../reports/coop_gameplay/s06_crash_unsaved_restart/20261207T142359Z/run.json) passes268 functional assertions. The ordinary baseline Save includes the admitted player; existing per-scene autosave pause holds only the owned unsaved fault window. Real gather/craft/paid-block/addon actions change live native state while the earlier716966-byte checkpoint stays exact. After intentional termination of only the verified host handle, fresh native authority and normal client recover the pre-action terrain/cover, private inventory/equipment/progression and paid geometry together. The saved-root hash is checked before reopening; fresh writable host normal autosave resumes. Expected first-host exit1 and other three exits0, both epochs/final4582-entry/source/work guards pass. Strict false remains known client exit leaks. T118 incorrect test decoder owner andT119 unpaused15-second autosave are corrected in the fixture; prior failures remain retained. No production save/format/default change. Before-publication, lost-ack/new-authority and physical cases remain open.

An additive guard now preserves all4579 original hashes plus three inactive Copper_Glen preparation/lock files. Both old and new protection receipts remain pinned; no userdata was deleted or ignored. [Reconciliation evidence](../../reports/coop_gameplay/s00_protection_reconciliation/20261207T140819Z/run.json).


### M07 lost acknowledgment — 2026-12-07

Applied-before-acknowledgment interruption151243 passes111 functional assertions (32 first host,29 first client,28 fresh host,22 fresh client). The actual normal inventory drag mutates its native owner, then the existing synchronous command_applied callback holds the owned host before receipt send; only its verified handle is terminated. No successful ACK reaches the client, normal browser/cache cleanup passes, and fresh normal processes restore the exact saved admitted profile/private inventory/equipment/progression without a starter refill. The new authority epoch differs and the existing public submit boundary refuses the captured old epoch. T120 corrects only the test observer: it now requires a newly submitted native snapshot and matches its saved StateProvider payload before releasing gameplay. Both admitted profiles are present. All4582-entry, source and work guards pass for both epochs and finally; strict false remains only known client ObjectDB exit leaks. Actual remote forged-frame rejection and before-publication interruption remain open.

Evidence: [reports/coop_gameplay/s06_crash_unacknowledged_restart/20261207T151243Z/run.json](../../reports/coop_gameplay/s06_crash_unacknowledged_restart/20261207T151243Z/run.json). First failed T120 evidence remains retained.


### M07 real remote stale command — 2026-12-07

Real remote old-epoch refusal152627 passes121 functional assertions (32 first host,29 first client,33 fresh host,27 fresh client). Following exact checkpoint restoration, the actual client deliberately bypasses its tested local submit guard and sends the captured old inner frame through the retained ENet domain under the new outer authority session. The real host removes gameplay admission before command dispatch; no command_applied event occurs, native inventory/equipment/progression and profile count stay exact, and the physical connection remains available for normal Leave. Completed normal Save and both epoch/final4582-entry, source and work guards pass. Strict false remains only known client exit leaks. Full managed compilation152434 and342 focused controls pass. Before-publication interruption and final same-candidate/device durability remain open.

Evidence: [reports/coop_gameplay/s06_crash_unacknowledged_restart/20261207T152627Z/run.json](../../reports/coop_gameplay/s06_crash_unacknowledged_restart/20261207T152627Z/run.json).


### M07 moderate impaired cold join — 2026-12-07

Moderate impaired cold join154232 passes242 functional assertions (33 dedicated host,186 writer,23 observer). Both independent normal clients download and enter the actual world under50ms RTT/20ms jitter/1% loss/2% duplicates at the original120s deadline. Actual links record1280 lost and2754 duplicated datagrams, plus40 dropped in the controlled2.7s input blackout; same-connection/view/private-state recovery and ordinary gathering, crafting, paid block/addon convergence and real compound Save pass. All three exits are0 and epoch/final4582-entry, source and work guards pass. Strict false remains only known client ObjectDB exit leaks. The existing native scheduler uses separate incoming directions within the original64-job/256KiB ceiling, with32 product requests; source/wire/hash/COMMITTED/cache/deadline/bandwidth/storage/worker limits stay unchanged. This qualifies the moderate local cold-join case only. Severe cold/warm/far-interest recovery, five matched cost/fairness/startup/action-view pairs and two physical computers remain required.

Evidence: [reports/coop_gameplay/s06_fault_moderate/20261207T154232Z/run.json](../../reports/coop_gameplay/s06_fault_moderate/20261207T154232Z/run.json). Earlier failed T99 receipts remain retained; no severe or physical promotion.


### M07 severe cold still blocked — 2026-12-07

Severe cold155715 fails both clients at the unchanged120s admission deadline (100ms RTT/20ms jitter/5% loss/2% duplicates plus bursts). Last10s-sampled host counters show about12.8 MB sent per peer; client sampled verified bytes are about9.1/9.6MB against32.94MB critical. No application queue rejection or native transfer error is reported. Actual links drop3827 datagrams and duplicate885; gameplay/blackout are not exercised because no actor is admitted. Dependent ensemble stops; final4582/source/work guards allTRUE. Moderate154232242-functional scope remains verified; severe reliability and final timings remain blocked. Cause is not yet attributed; no deadline, budget, source/wire/save format or storage limit is changed.

Evidence: [severe155715](../../reports/coop_gameplay/s06_fault_severe/20261207T155715Z/run.json).


### M07 gathering fixture selection — 2026-12-07

First actual natural-gathering race161053 stops before any E action: initial writer scan finds no matching reachable undepleted resource within3m of its camera. Host21/client10/observer10 checks pass; client target assertion fails and dependent ensemble stops. Final4582/source/work guards allTRUE. Test-only fixture now chooses the nearest existing flat/unobstructed natural target within24m, walks through ordinary replicated controls, then requires actual pickup_probe to match before publishing target observation. No grants, removals, teleport, production owner or protocol changes. Bounded selection diagnostics added; actual repeat required before attributing cause or claiming gathering conservation.

Evidence: [first race161053](../../reports/coop_gameplay/s04_gather_contention/20261207T161053Z/run.json).


### M07 actual natural-resource contention — 2026-12-07

Actual natural-resource contention162517 passes272 functional assertions (38 dedicated host,188 writer,46 observer). Two independently admitted clients walk and aim at the same existing fern about9.6m from spawn. Both normal E requests queue before controlled owned-host polling resumes. Actual native authority confirms one yield/one depletion, byte-exact losing inventory/progression and unchanged legacy host inventory; both real client views agree and stay on the same connection/epoch. The same processes complete original normal gathering, crafting, paid block/addon convergence and real compound Save. All three exits0, epoch/final4582-entry, source and work guards pass. Strict false remains only known client exit leaks. T121 corrects only the fixture initial3m selection limit: ordinary walking and actual live pickup-probe verification suffice; no game code/grant/deletion/teleport change. This proves normal natural collection; simultaneous tool/mining and PC03 remain separate.

Evidence: [normal E race162517](../../reports/coop_gameplay/s04_gather_contention/20261207T162517Z/run.json). The failed161053 fixture receipt remains retained.


### M07 native pre-publication interruption — 2026-12-07

Actual pre-publication interruption165614 passes251 functional assertions (34 first host,163 first client,31 fresh host,23 fresh client). Normal gather/craft/paid-block gameplay completes before a newly submitted and verified native Save. Ordinary addon right click then creates a real native preparing job; existing logical-port polling observes unchanged private materials and closed quiescence before native source advancement/payment/publication. The launcher verifies only its owned PID9640 and717599-byte completed root, intentionally terminates that handle, rechecks the exact root hash, and opens fresh normal processes on the same owned delta/private userdata. Exact saved profile/inventory/equipment/progression, gathered terrain/cover, earlier paid block and pre-placement native geometry all restore; no unpaid addon or new starter grant appears. Expected first-host exit1 and other three exits0; both epoch/final4582-entry, source and work guards pass. Strict false remains only the known fresh-client ObjectDB exit leak. No production hook, save/wire format, default autosave or limit change was required.

Evidence: [pre-publication165614](../../reports/coop_gameplay/s06_crash_prepublication_restart/20261207T165614Z/run.json).


### M07 early severe-join disconnect — 2026-12-07

The severe cold-join diagnostic171735 fails before admission: observer reports disconnected, while the host still has approximately100 seconds of its original world-admission deadline.17 host and4 checks per client pass before dependent-ensemble cleanup; no gameplay or blackout is reached. Sampled native transfer error and application queue rejection counters remain zero. Read-only ENet counters show continuing writer traffic and disappearance of the observer, with RTT118–143 in the preceding host sample; raw loss values are retained without assuming a scale. This evidence does not distinguish an application packet rejection from an ENet disconnect. A test-only existing peer-left signal observer now records bounded function/line call stacks, without packet/token contents, to identify that path. No production transport, wire, deadline, bandwidth, storage or save change. All4582 protected entries, source and work guards pass. Earlier severe155715 deadline failures and moderate154232 functional success remain separate; severe qualification is open.

Evidence: [severe171735](../../reports/coop_gameplay/s06_fault_severe/20261207T171735Z/run.json).


### M07 observed admission deadlines — 2026-12-07

Severe diagnostic173025 repeats the unchanged120s admission failure in both clients. Existing peer-left call stacks show host _disconnected after the client World admission timed out messages, without an application _reject call or host refusal. The earlier171735 early disconnect remains unattributed and retained; it is not retroactively called a timeout. This run records3260 lost/747 duplicated datagrams with no proxy error or gameplay blackout; all4582/source/work guards pass. Actual datagrams reach1392 bytes while native spans are4096 plus framing, so a bounded smaller-frame experiment will compare actual impaired joins; fragmentation is a hypothesis, not an established cause. The opt-in experiment must preserve64 incoming jobs/256KiB,32 requests, transport/cache/save/wire/deadline limits and standalone native defaults. Baseline and after native controls plus full compiler/API are required before actual replay; a losing candidate will be reverted without touching existing changes.

Evidence: [severe173025](../../reports/coop_gameplay/s06_fault_severe/20261207T173025Z/run.json).


### M07 preservation checkpoint and validation tooling — 2026-12-07

Read-only checkpoint192317 passes: all4582 protected entries and working changes unchanged,47 dirty paths all mapped among579, matching UID companions, exact tracker mirrors, current full-compiler697eb646/reflected API23e1bd0d identities and empty Git index. This launches no engine/build and does not qualify unfinished runtime gates. The next751-control frame-granularity baseline was rejected before execution because automatic approval review could not run with exhausted workspace credits; this is a tooling/credit failure, not a safety determination or a regression result. No smaller-frame production experiment has been implemented. Resume the queued baseline when approval service is available, then validate any candidate before actual impaired replay. Remaining estimated effort is roughly30%; severe cold/warm/far-interest, collateral/rejection barriers, final addon/durability reconciliation, five matched cost/fairness/startup/action-view pairs, three planned launcher/device files, final audits and all12 physical cases remain open. No stage or commit gate is promoted.

Evidence: [read-only checkpoint192317](../../reports/coop_gameplay/s07_readonly_checkpoint/20261207T192317Z/run.json).


### M07 smaller-span experiment rejected — 2026-12-07

Actual1KiB severe cold-join194317 still fails both original120s admission deadlines, before gameplay/blackout. All4582/source/work guards pass; no native transfer or application rejection error. The source experiment is rejected and removed: world_transfer.gd, session_transfer.hpp and coop_world_scheduler.gd exactly match HEAD again, while session_transfer.cpp retains the earlier approved64-job input-window candidate. Every world-native source hash matches the verified153456 source manifest. No smaller-span API/config/test remains in the current source, and no throughput improvement is claimed from this unmatched failed run. Historical763 controls/T122 correction and the failed actual receipt remain retained. Matching baseline binaries/API/compiler and751 original controls must be revalidated after source restoration. Next diagnose transport in a bounded controlled fixture before another production change; severe, other M07 qualifications and physical-device gates remain open.

Evidence: [severe194317](../../reports/coop_gameplay/s06_fault_severe/20261207T194317Z/run.json).


### M07 controlled transport diagnosis — 2026-12-07

Controlled direct transport195932 passes36 strict assertions over identical128 native products (2,105,280 bytes), exact cached bytes and unchanged64-job/256KiB/32-request limits. Single observations: clean1 channel1.131498s, severe1 channel9.358032s, severe4 channels7.795283s, clean4 channels1.130712s. Severe cases actually lose248/255 datagrams and duplicate57/60, with zero engine diagnostics and all4582/source/work guards. This bypasses game-session framing, the I/O-worker bridge, world/physics/render startup and actual public manifest size; it is not the required whole-world five-pair performance or device evidence. A single observed channel difference does not justify a production transport rewrite or establish the full-scene root cause.751 original controls195826 and full compiler584ba051/reflected APIf4521c76 pass. Next audit startup data ownership: actual water is27,353,044 bytes out of32,941,526 critical bytes (decimal MB, not MiB). Current whole-water reconstruction requires all regions; simply making missing water optional would violate readiness. No water/cache/transport behavior has been changed by this audit. Severe full-world and all remaining M07 gates stay open.

Evidence: [direct transport195932](../../reports/coop_gameplay/s06_bulk_transport/20261207T195932Z/run.json).


### M07 record-granularity diagnosis and next experiment — 2026-12-07

The actual direct/worker and unique-small/catalog comparisons preserve exact data and all guards. Small-product severe transfer20.29s versus larger-product8.88s motivates a bounded native physical-bundle experiment, not a deadline/queue change or relaxed water readiness. The complete plan, file map and required before/after checks are tracked in `execution_checkpoint.public_record_bundles` of [the M07 map](../../docs/COOP_GAMEPLAY_FILE_MAP.json). Grouping is not implemented or qualified. Actual severe/world/performance/physical checks stay open.


### M07 bounded record bundles rejected — 2026-12-07

The bounded bundle experiment is rejected and removed after actual severe214457 fails both original120s admission deadlines, before gameplay/blackout. Last host samples send22,883,638/22,959,738 bytes with about7.2s remaining; this does not establish improved full-world joining. All4582/source/work guards pass. Controlled catalog timing14.879069s severe versus19.172397s before was insufficient, and clean2.627291s versus1.955680s was slower. No bundle API/profile2/cache cleanup/production opt-in/new unit tests remain. Every prior world-native source hash matches194832, preserving the original input-window correction. Matched baseline binaries/API/compiler/original751 controls are being restored. Historical785 native and18 controlled assertions remain retained as rejected-candidate evidence, not current production qualification.

Evidence: [actual severe replay](../../reports/coop_gameplay/s06_fault_severe/20261207T214457Z/run.json).


### Normal two-client pickaxe proof — 2026-12-08

Actual normal two-client pickaxe224219 passes268 functional checks (37dedicated host/188writer/43observer), including overlapping authored windups, independent native ore/progression, exactly one wear, owner-private contact delivery, original storage/drop/gather/terrain/craft/paid-block/addon gameplay and real completed authority compound Save. All three exits are0 and all4582/source/work guards pass. Strict verification remains false only for the two independently pre-existing client ObjectDB exit warnings; neither is fixed or hidden. T124 quiet marker reads and T125 post-tool native XP fixture hash are scoped verified; both failed attempts remain retained. Existing captured client/observer images were inspected: ordinary held pickaxes, paid/addon construction and independent inventory views; they do not capture simultaneous contact timing or qualify performance, shoreline or two physical devices. Nonempty terrain/vegetation collateral, remaining rejection/refund/save barriers, severe/warm/far recovery, five matched costs, final reconciliation and physical validation remain open.

Evidence: [normal two-client tool/shared-gameplay/Save](../../reports/coop_gameplay/s04_tool_contention/20261207T224219Z/run.json).


### Nonempty terrain collateral — 2026-12-08

Actual nonempty terrain-collateral230257 passes102 functional checks (44host/58client). Existing tree15435 and ground110439 at(793.1974,46.8801,882.1787) are present before the original terrain-facade edit; phase1 changes both native masks and carries their records in the same field journal commit. Client cold catch-up and second live edit match selected removals, exact density/block/mask bytes, collider and all27 native dry-water regions; full canonical public-water readiness is unchanged. This actual case is inland/dry (bothwater_regions0), supplementing the separate wet shoreline proof rather than qualifying it. Real compound Save/reload preserves exact field/cubes/water and tree/ground exclusions. Both exits0/all4582/source/work guards pass. Strict false only for the existing1ObjectDBclient exit warning, not repaired.178 native originals pass before225245/after225835; full compiler225637/APId2063925 pass. Host/client JPEGs were inspected but frame the entry overview/sky rather than the edited forest site: target-site visual acceptance stays OPEN for the final affected replay/PC11 capture. No visual/performance/two-device completion claim.

Evidence: [actual catch-up/live replay/Save-reload](../../reports/coop_gameplay/s04_terrain_collateral/20261207T230257Z/run.json).


### Interrupted capture reconciliation — 2026-12-10

Dec10 recovery finds no owned runtime/build process. Framed collateral231912 was interrupted before final receipt/host reload and preservation checks; its original Running receipt is backed up and it is now Interrupted, never a pass. Client logs have58 functional assertions but broader RID/shader/resource/ObjectDB shutdown diagnostics, distinct from the known single-instance warning; host reaches39 assertions/completed Save but no completed reload. OnlyREADME differs in its input manifest at recovery, and that new user documentation is preserved. Earlier102 collateral and268 normal-tool functional/Save proofs remain their separate qualified local scopes. A lightweight test-only capture helper will remove the client preload of the full host SceneTree fixture; root cause remains unproven until controlled rerun. No production networking rewrite or unrelated fix.

Evidence: [recovery and additive protection](../../reports/coop_gameplay/s00_protection_reconciliation/20261210T115119Z/run.json).


### Edited-site capture and dependency qualification — 2026-12-10

Dec10 framed collateral120525 passes102 functional checks, both exits0, actual compound Save/reload and every7462/source/work guard. Both existing JPEGs were inspected at the same edited site: terrain shape and cleared vegetation agree on the live client and reloaded host; only the live remote avatar differs as expected after Leave. This closes the scoped edited-site framing review, not universal world-quality/performance/physical acceptance. Moving camera helpers out of the host SceneTree removes the extra RID/shader/resource/515ObjectDB diagnostics in this repeat; strict verification remains false only for the independently known single-client ObjectDB warning. No production networking changes or unrelated leak fix. Old interrupted231912 remains unqualified and exactly cold-retained.

Evidence: [framed replay and Save/reload](../../reports/coop_gameplay/s04_terrain_collateral/20261210T120525Z/run.json).


### Actual warm rejoin — 2026-12-10

Dec10 actual two-epoch warm rejoin122419 passes334 functional assertions, four zero exits, real gathering/crafting/paid construction and compound Save/reload/private profile restoration. Native admission observations prove stable public world lineage, a fresh authority epoch and an actually retained cache: received41,668,960 cold versus1,630,053 warm bytes. Both native critical fences remain required. Local time-to-admission95.492s/67.822s is one observation only, not the five matched local-baseline warm+3s target, fairness or two-device qualification. All7462/source/work guards pass. Strict false is only the independently recorded single ObjectDB warning on each client exit; no unrelated fix or production networking change.

Evidence: [two-epoch receipt](../../reports/coop_gameplay/s06_warm_rejoin/20261210T122419Z/run.json).


### Current-source impaired cold baseline — 2026-12-10

Current-source severe cold123827 reproduces BOTH unchanged120s admission timeouts before gameplay. Last host samples show13,324,996/13,974,446 application bytes sent,134,732/160,019 bytes in flight,24/28 pending records and native peer RTT129/124ms; both need32,941,526 critical bytes. Fault links exercised the declared100ms RTT/20ms jitter/5% independent loss plus deterministic bursts/2%duplicates; maximum observed delivery lateness16.805/17.047ms, queue peaks75/66 datagrams, no link errors. Post-entry blackout/gameplay/Save were NOT reached or qualified. All7462/source/work guards pass. This remains a related admission blocker, not hardware attribution or permission to raise deadlines. Exact cause and correction remain open.

Evidence: [dedicated pair](../../reports/coop_gameplay/s06_fault_severe/20261210T123827Z/run.json).


### Pre-activation native delivery failure — 2026-12-10

First actual direct profile3 diagnosis133632 fails its original60s limit after legacy clean1.248104s/severe17.913024s controls pass. Native profile3 verifies692,977/2,129,664 bytes, no native cache/hash/error diagnostic,17,236 sender/9,614 receiver retries and1088-byte maximum packets. The unit/fake-clock controls did not qualify real-link recovery. Last native record counts44sender/32receiver require diagnosis. All7462/source/work guards pass; public joins were never opted in. Clean profile3 was NOT reached, so no clean-path result is inferred.

Evidence: [direct comparison](../../reports/coop_gameplay/s06_bulk_transport/20261210T133632Z/run.json).


### Verified native delivery rejection/restoration — 2026-12-10

The pre-activation T127 policy is rejected and removed: clean6.382568s versus original1.431567s, severe60s failure versus original15.608314s. Exact source/matched DLLs and failed receipts are archived. All four native source hashes match215012; build140813 verifies all16 native signatures. Original751+289 controls and full compiler141725/automatic API45050e92 pass every7462/source/work guard. Public joins were never opted in. Native canonical water startup and related severe world admission remain open; no missing-data or timeout waiver.


### Startup-water footprint measured — 2026-12-10

The read-only native census passes400 before/408 after controls, paired water debug/release/all16 signatures and full managed compilation/automatic API4261cd5b. Actual existing island source inspection144910 passes14 assertions with all7462/source/work guards:27,754,156 canonical water bytes;401,112 metadata; representative town256m spatial lower bound9,106,170 bytes. This is not partial-load readiness or a join-time improvement. Full canonical startup remains required, and severe admission123827 still fails. The file map now records the native regional projection/readiness follow-up and required unavailable-water/halo/lifetime/moving-view checks before any source flag change. No transport/save/cache/readiness waiver.


### Asynchronous building refusal and shared Save barrier — 2026-12-10

The first actual run150454 exposed both a test observer identity lookup error (T128) and an actual missing Save preflight (T129). Six new focused checks reproduce the Save gap while the original40 stay intact. The shared state-provider readiness/default and Save-store/backend propagation now pass523 affected assertions. Actual [152450](../../reports/coop_gameplay/s06_build_refusal/20261210T152450Z/run.json) passes223 functional assertions (47 host/176 client), both exits0 and every7462/source/work/epoch/final guard: ordinary client right-click starts native preparation; actual optional-definition withdrawal refuses it; exact private materials and geometry/journal survive; real Save waits, then completes; reactivation permits a new ordinary paid placement. Strict false is only the existing1 client ObjectDB warning. The actual client paid-marker render was inspected, with no whole-world/performance/device claim. First failed receipts remain exactly cold-retained with reconstruction manifests. Remaining M07 fault/moving/cost/final/physical gates are unchanged.


### Fresh authority and retained reconnect after Save correction — 2026-12-10

[154126](../../reports/coop_gameplay/s06_warm_rejoin/20261210T154126Z/run.json) passes342 functional assertions/four zero exits and all7462/epoch/final/source/work guards after the shared capture fix. Actual saved world/profile/inventory state restores, public lineage stays stable, authority epoch changes and cached reconnect receives1,630,061 bytes versus41,668,960 cold. Strict false is only the existing1 ObjectDB warning per client. Admission80.089s cold/111.757s warm is one observation with slower warm entry; no performance improvement or five-pair qualification is established. Severe admission, moving/far views, final matrix and all12 physical cases remain open. No save, timeout, validation or quota waiver.


### M07 impaired-join / moving-view checkpoint — 2026-12-10

Rejected offset-retry delivery is removed after actual severe failure and clean regression; exact source/DLL evidence is archived. Original sources, matched16 binaries,751 transfer controls and compiler/API are restored. Public delivery is unchanged. See `docs/COOP_GAMEPLAY_FILE_MAP.json` entriesT133–T136 and linked receipts.

Normal-input128m outward/return173300 crosses3 cells with actual host agreement and unchanged private/cache/connection state. The inspected far image is scoped evidence; the receipt fails only its JSON64-bit epoch observer, now corrected to a decimal string and compiled. Combined gameplay/Save repeat remains pending. Earlier172506 native disconnect before traversal stays unattributed and open. Severe cold, beyond-initial far/model recovery, five matched cost pairs and all12 physical cases remain open. No M07 completion commit.


### M07 verified local movement — 2026-12-10

Actual128m174551 passes335 functional assertions; actual384m181353 passes353, beyond the declared256m view radius across7 terrain cells, with independent host/epoch/return agreement, unchanged private/cache state, original gathering/building/real compound Save and all7462 final guards. Both processes exit0. Both image pairs were inspected. Strict false remains solely the known1 client ObjectDB exit warning. Far movement is scoped local evidence; missing-model recovery, severe cold, T135 unattributed disconnect, five matched cost pairs and all12 physical cases remain open. No completion commit. Failed route/epoch/deadline attempts and corrections remain in the canonical map.

<!-- M07-DEC10-WATER-CHECKPOINT -->

Current Dec11 checkpoint: dedicated separated-player terrain scheduling is scoped corrected. The existing native service flag was missing on the dedicated coordinator; a second player beyond128m invalidated the single-player policy. [Actual authority30](../../reports/game_session/s06_dedicated_interest/20261211T072732Z/run.json) and [full dedicated normal far373](../../reports/coop_gameplay/s06_streamed_water_far/20261211T075858Z/run.json) pass:384m out/return, seven cells, authority368.010m/return1.559m,428 native water installs, original gather/craft/paid normal+addon building/private observer and real compound Save. All three exits0 and7462/source/work epoch/final guards pass. Strict false remains known one ObjectDB warning per client. Reviewed captures: `client_far.jpg` shows continuous hillside/vegetation and held pickaxe; `client.jpg` shows returned paid brick/addon construction; `client_observer.jpg` shows independent private HUD and a separate remote-player indicator. Captures and raw failures are reconstructible through the receipt’s hash-verified cold archive; this is no art/performance/physical-device approval.

Severe cold remains open: [081151](../../reports/coop_gameplay/s06_streamed_water_session/20261211T081151Z/run.json) admits both clients from incomplete caches at180/204s under the unchanged separate120s bootstrap/120s scene stages, then ordinary G has no world intent/receipt(T150). [082347](../../reports/coop_gameplay/s06_streamed_water_session/20261211T082347Z/run.json) fails the final5s admission. [Initial checkpoint075546](../../reports/coop_gameplay/s06_streamed_water_far/20261211T075546Z/run.json) failed before public source pinning(T149); successful373 repeat does not attribute it. Bounded existing-owner diagnostics are added; no drop/deadline bypass. Original failures stay open.

Bulk-return classification was tested with783 strict controls before/after but [actual083916](../../reports/coop_gameplay/s06_streamed_water_session/20261211T083916Z/run.json) fails scene admission. Rejected/removed: exact original source restored; [783 restoration controls](../../reports/coop_gameplay/s06_bulk_return_restored/20261211T084700Z/run.json) and [current full managed/automatic API](../../reports/coop_gameplay/s01_script_api/20261211T084746Z/run.json) pass. No new wire/channel/routing API/deadline/budget is retained. Native799, warm343, moderate244, severe-gameplay250, cancellation35, shoreline/live102 and model-network356 remain scoped historical evidence. T135/T140/T143/T145/T149/T150 are not waived by successful repeats.

Local two-computer launcher startup/shutdown smoke and14 collector controls pass; actual connected/controller continuity and all12 physical PC cases remain unqualified. Five whole-world cost pairs and final affected/native/API/UID/notices/save/index reconciliation also remain. Production is canonical/full; partial source remains opt-in. No completion commit. [Current contract/tracker](../../docs/COOP_GAMEPLAY_MILESTONE.md).


Latest corrected-candidate checkpoint —2026-12-11: model spatial readiness88 and atomic world-view/catch-up339 strict controls pass. Full compiler1e5d8264/APIc38aec64 pass. The actual normal dedicated384m route, return, shared gameplay and compound Save pass371 functional assertions at [095649 receipt](../../reports/coop_gameplay/s06_streamed_water_far/20261211T095649Z/run.json), all exits0 and7462/source/work guards. Inspected far/returned-building/observer frames retain their original bounded scope; one shutdown leak per rendered client keeps strict verification failed. This updates current-build statements above; it does not close severe reliability or physical acceptance.

Severe [093518](../../reports/coop_gameplay/s06_streamed_water_session/20261211T093518Z/run.json) confirms the profile but withholds all four baselines while view5 is not ready. The original host could send view_begin then return while world publication was busy, without a continuation; the retained correction publishes a complete current view after readiness. Subsequent [095005](../../reports/coop_gameplay/s06_streamed_water_session/20261211T095005Z/run.json) fails before writer profile admission (disconnect; lastCoverage6/7), so it does not qualify that correction under loss. The disconnect cause remains open. T149/T150 and earlier unattributed failures remain open; no deadline, privacy gate, protocol, quota or unrelated failure was changed.


Prepared-catalog checkpoint2026-12-11: original render-bake14 controls pass [114237](../../reports/coop_gameplay/s06_render_preflight/20261211T114237Z/run.json); raw M07/device launchers now use the same automatic compiler preflight as normal startup, without changing source recipes/fingerprints. The actual severe [115221](../../reports/coop_gameplay/s06_streamed_water_session/20261211T115221Z/run.json) reduces observed building registration from13929.522ms to1524.58ms but still times out at terrainCoverage6/7/collision9/9. All7462/catalog/source/work guards pass. No complete severe gameplay proof. Current compiler028e1641/API0df6fd28 pass115057. Warm343 and strict inland tree/ground/terrain+water replay105 are separate scoped proofs; shoreline and combined impaired-far acceptance remain open.


Current checkpoint2026-12-11: required-region scheduling786 and exact routing-restoration783 strict checks pass, and full1910-script compiler79ce2973/APIa3fedf3d pass. Severe final catalog/admission remains open (123307/124536/125952); the narrow BULK-return retest was rejected and restored, including its added assertions. Impaired384m133310 still fails the unchanged360s outer limit during return; no complete shared gameplay/Save proof. Both clients enter and the outward journey is observed, with no engine-script/freed-scene errors and all7462/catalog/source/work guards unchanged. Far image inspected; HUD1FPS is not performance acceptance or diagnosed hardware attribution. SeeM07-T151–T154 in the canonical map.

Computer B is available on Windows and needs setup. A verified bounded dirty-file overlay against published baseline d3cd3a73 is being prepared; no save/cache/report/history copy or final commit. Severe reliability, full route, final affected/cost matrix, connected controller lifecycle andPC01–PC12 remain unqualified. Source audit also corrects earlier wording: fault_phase is the start of impairment; restoration occurs after ordinary gameplay/blackout, not automatically on entry. Historical scopes/results remain preserved.


Maintainer-requested Git sharing checkpoint2026-12-11: share current source so computer B can pull it. M07 remains incomplete with the failures and final/device gates above. The verified transfer overlay is superseded; no physical success is claimed.


Maintainer-requested Git sharing checkpoint2026-12-11: share current source so computer B can pull it. M07 remains incomplete with the failures and final/device gates above. The verified transfer overlay is superseded; no physical success is claimed.

<!-- M07-DEC10-WATER-CHECKPOINT-END -->
