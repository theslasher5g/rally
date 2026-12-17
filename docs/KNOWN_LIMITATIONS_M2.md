# M2 (Look) - Known limitations
- Dirt is one value per kart (0..1). The dirt colour blends towards the current surface, so driving mud then sand shows a mixed tone rather than separate layers.
- Dirt mask is chosen per kart from the last dirty surface; only mud/sand/snow masks exist (`dirt_mask_dust` unused).
- Spray particles share one sprite sheet (mud) tinted per surface; sand/snow/water-specific sheets are not wired yet.
- Boost flame and drift spark sheets are not frame-animated (single soft sprite).
- Tire tracks use `Decal` nodes: forward+ / mobile renderer only (not Compatibility). Tracks are not synced over the network (M4).
- Splash/splat popups trigger only on surface change at speed; hit/boost/landing popups depend on M3 items sending `kart_hit`.
- Screenshots in CI come from software Vulkan (llvmpipe): look is representative, performance is not.
- Windows builds are deliberately not set up before M5.
