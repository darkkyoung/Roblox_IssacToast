# SharedGriddle V3 — video-inspired click cooking

Reference: user-supplied 15.27-second video (2026-12-13). Observed: oblique first-person cooking view, visible hands and utensil, adjacent ingredients, griddle and assembly area. Mouse button mechanics are specified by the owner, not independently established by the video.

- Normal mode: click toggle multi-carry (4 slots), unchanged. E enters cooking; WASD exits.
- Cooking: click ingredient once to pick up; move pointer freely, click destination to place. Mouse-up does nothing. E flips food under pointer; Q discards selected ingredient; exiting or invalid drop restores its source. Server take/drop tokens, heat retention and bin reservation are retained.
- Cooking camera: fixed operator position, adjustable yaw/pitch; right-mouse drag or edge pan, mobile swipe. No camera motion is forced by a left click. Local arms and spatula are visual-only; no avatar joint mutation. No hover color.
- General rack assembly and physical 4/6/8-slot expansion preserved. This remains a sandbox, not the final restaurant.
- Creator Store candidates: Bread. by greendino111, 629942549 (raw bread visual); Spatula by Chris12902, 230504041 (flip visual). Public listing checked, actual geometry/load not verified. The server attempts AssetService:LoadAssetAsync only for these IDs, sanitizes geometry before replication, never executes asset scripts, retains original fallback geometry on failure. Studio's Security > Allow Loading Third Party Assets may be needed; do not publish or buy assets for this test. Realistic Restaurant Kitchen Props by NocturnoTV (77907233726353) is a candidate for manual selection later, not imported. See https://create.roblox.com/docs/reference/engine/classes/AssetService.
- Existing exact food layers, griddle and rack are still custom visuals; no claim that all third-party assets are imported. No engine execution here; verify real camera, click pickup and place, viewmodel, asset access, and 2-player state in Studio.

- Metal tray rims are generated as non-interactive visuals. Visual parts cannot intercept the existing server station targets.
