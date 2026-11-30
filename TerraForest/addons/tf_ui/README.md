# Package presentation scenes

A trusted addon may publish `presentation.scene` with its stable `id` and package-local `scene` (.tscn/.scn). Its root is an arbitrary Control. Optional `bind_session(session) -> bool` receives the actual persistent WorldSession; use its operations and the shared WorldLibrary/WorldLaunch independently of a fixed menu Control tree. No duplicate API member definitions.

The browser discovers metadata at startup, activates only the chosen presentation and dependencies, and falls back to its existing UI. With no explicit `terraforest/presentation` selection it uses the first available ID in sorted order; a continue request keeps its normal browser flow. `browser.select_presentation(id)` changes the view at runtime; empty selects the built-in UI. Active world jobs block a view switch. A missing/disabled selected package restores the original view, and reactivation restores the requested scene. The host frees the old scene, signals and focus on replacement. Trusted executable code has the same authority as other project scripts.

Only lifecycle changes scan metadata or load a scene; there is no per-frame discovery, event bus or simulation proxy. New original code is 0BSD. Test fixture scene layouts are original CC0 assets; see tests/fixtures/menu_proof. A finished new menu design is outside this proof.
