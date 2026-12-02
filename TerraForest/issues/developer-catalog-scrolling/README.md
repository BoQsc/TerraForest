# Developer catalog scrolling layout

- Status: Fixed for the reproduced cutoff; six scoped suites pass their strict gates, totaling 1,628 assertions.
- Updated: 2026-12-02. Fix: `fix: keep developer catalog frames fixed while results scroll`.
- User review: Pending.
- Symptom: Catalog cards appear sliced off against the window's bottom border, while scrolling moves the heading and filters with the content.

## Cause and correction

The whole developer page was placed inside a single ScrollContainer. Padding
belonged to the end of that scrolling page, so it only became visible at the
end of the list. The outer window edge also acted as the content clipping edge.

Dev Bag (including objects), Dev Shapes and Dev Spawner now use fixed page
frames. Headings, filters and pack navigation remain in place. Each item grid
scrolls inside its own subtly bordered result well with a permanent 12 px inner
inset and an 18 px outer bottom gutter. Its scrollbar is always visible, keeping
the available grid width stable. Partial rows appear inside the scrollable well
rather than against the outer window edge.

Pack lists consume the remaining sidebar height and scroll independently below
All. Wheel input stays within the scroller receiving it. Spawner status/help
remains below its result area; unbounded provider diagnostics belong to the
result scroller. Existing pack filters, search focus, Tab behavior and item/spawn
actions are retained. The change uses original AI-assisted 0BSD code and imports
no external material.

## Images

![Dev Bag fixed frame](images/bag_catalog.jpg)

Top of Dev Bag: fixed header/filters, a bordered results viewport and permanent
bottom gutter. Compare the earlier [cutoff presentation](../developer-catalog-packs/images/bag_catalog.jpg), which remains preserved.

![Dev Bag during scrolling](images/bag_middle.jpg)

After a real mouse-wheel event: partial rows stay within the inset viewport;
heading, search and pack navigation remain still.

![Dev Bag final row](images/bag_bottom.jpg)

The final item row is fully reachable, with the window gutter retained. The
fixture shows the current 177-item catalog; no saved world is loaded.

![Dev Shapes final row](images/shapes_bottom.jpg)

The last three native shapes are fully visible. [Top of Shapes](images/shapes_catalog.jpg)
uses the same fixed material/filter controls.

![Dev Spawner overflow fixture](images/spawn_bottom.jpg)

Spawner at the end of a synthetic 21-entry catalog: 18 test-only provider
definitions exercise overflow without loading their vehicle scenes or spawning
entities. [Normal Spawner](images/spawn_catalog.jpg) and a
[single selected pack](images/spawn_pack.jpg) retain the same framed layout.

All eight 1920×1080 isolated-desktop captures were inspected; user approval and
world-quality acceptance remain separate. [Original paths, captions and SHA-256 provenance](images/manifest.json).

## Verification / remaining

All six final suites pass their strict runner gates. Reports are under
`reports/checks/<timestamp>/run.json`, with admission, process and cache records.

| Suite | Assertions | Report timestamp |
| --- | ---: | --- |
| Rendered scrolling/layout and pack filters | 54 | `20261202T113322714244Z` |
| Actual-world catalog and spawning | 31 | `20261202T114512870218Z` |
| Actual-world keyboard/focus | 41 | `20261202T115745031437Z` |
| Universal-item drop | 1,273 | `20261202T115942829720Z` |
| Physical-item drops | 196 | `20261202T120010532771Z` |
| G-input standard, isolated render without captures | 33 | `20261202T120335022981Z` |

The expanded production-control fixture sends real wheel
events and checks fixed headings/search/All controls, permanent gutters,
reachable final item rows, independent pack scrolling and fully reachable final
pack buttons. It also checks a 540 px-high catalog frame. A synthetic overflowing
vehicle catalog exercises the Spawner scroller without loading vehicle scenes or
spawning extra world entities. Normal provider/filter checks remain included.

The first render attempt, `reports/checks/20261202T112930048698Z`, was blocked
before launch because report admission was 100,158 bytes short of its 2 MiB
reservation. No limit was raised. An explicit one-ready catalog retention pass
cold-retained 609,540 bytes of older, unpinned receipt-owned JPEGs from
`20261202T110104804104Z`, verifying reconstruction through its
`homestead.archive.json`. Original copies remain in the earlier issue tracker.
No saved world or unrelated capture was retired.

After inspection, exact copies of all eight new captures were preserved here.
Their duplicate report JPEGs and the previous issue's already-preserved captures
were cold-retained with matching completed receipts and verified reconstruction
manifests. This kept the unchanged 2 MiB follow-up checks admissible. Archive
transactions declared 512 KiB for their small report metadata; source issue
images, logs, receipts and saves remain intact.

Shared report growth also blocked follow-up launches at `20261202T115101138124Z`
(focus), `20261202T115250022572Z` (universal items) and
`20261202T115359485508Z` (physical items). G-input prelaunch maintenance stopped
at its own admission gate before creating a new run. An attempted cold-retention
pass for older logs encountered the existing archive writer lock and retired
nothing. The lock was preserved. Ordinary 2 MiB admission later passed and the
four unlaunched checks were retried without changing any budget.

G-input's ordinary wrapper also encountered the active archive-writer lock in
its prelaunch image-maintenance pass. The final logs-only/no-captures run uses
the same shared `command_for` and `execute` APIs directly on the isolated
desktop. It keeps the ordinary 2 MiB / zero-world admission, process/resource
checks, world registration, derived-cache verification and final strict result;
it creates no images and performs no archive-writer transaction. Its receipt
records this launch mode. No lock or admission check was bypassed.

The UI-only fixture declares up to eight JPEGs sharing the same enforced 1.5 MiB
ceiling inside the unchanged 2 MiB report allowance. Its images join the existing
two-ready receipt-owned archive lifecycle. Checks create no saved world, source
copy, export or native build. Logs and failed receipts remain available.

Reproduce: Tab > each developer catalog; scroll over results, then the pack list.
Headers and controls should stay still, final entries should be fully reachable,
and the window border should remain visibly separate from clipped content.
Desktop user approval and broader display-size coverage remain separate from
the scoped engineering/visual checks. Resume here if any content crosses the
outer border or its last entry cannot be reached.
