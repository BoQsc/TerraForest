# Boat selection addon

Copy this folder into `addons/` beside `addon_boats`. Its manifest declares the
hard dependency; the host activates boats first and disables this addon first
when boats go away. `boat.fishing` exposes the actual `fishing_state.gd` provider.
Call `select_boat(id)` to remember an equipment/boat selection. The eight-byte
state and stable vehicle-kind reference survive disable, absence and restart.

This original 0BSD, AI-assisted example demonstrates dependent optional saved
state; it does not implement fish, inventory grants or a fishing game. No external
code/assets were copied. Its script supplies its own automatically reflected API.
