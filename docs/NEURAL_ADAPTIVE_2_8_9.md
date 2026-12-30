# Anidelux 2.8.9 — adaptive Neural Cinema trial

Separate app com bundle anidelux.tg.neuraladaptive, version 2.8.9 build25. Based on 2.8.8, no change to stable source. User's A16 measurement at 720p: Anime4K 15.7 ms, PiperSR 190.7 ms (single end-to-end frame samples, not sustained FPS). PiperSR then stopped after budget/thermal guard; iOS reported Serious at 360p even when case felt only warm.

## Adaptive behavior
- Selected CNN retained across thermal pause. Serious or Critical stops all CNN inference, native playback continues; after ten uninterrupted seconds in Nominal or Fair, resume the selected mode or its previous fallback. Critical safety is never overridden. Display actual iOS thermal category, not estimated temperature in Celsius.
- PiperSR or Neural Cinema exceeding five consecutive measured 45 ms deadlines, or failing to produce a frame, switches to trained Anime4K if available; a subsequent Anime4K overload holds native video until manual reselection. No repeated rapid trials, no arbitrary resolution changes, no stale-frame overlays.
- Neural Cinema mode uses real pretrained depth snapshots from Depth Anything V2 with confidence/scene-cut checking, depth-aware relighting, then actual Anime4K CNN reconstruction. When no useful depth estimate is available, only Anime4K runs, transparently labeled. Depth jobs for hybrid scheduled only in Nominal state and at least 0.55 s apart. This is not generative video-to-video or proof of photographic realism.
- Existing authorized decoded video, protected content safeguards, subtitle/PiP/AirPlay fallback, and playback unchanged.

## Tests
Portable policy regression checks mode selection, heat, critical, interrupted recovery, sustained ten-second recovery, fallback, hold, and manual reset. Native macOS CI verifies both separately trained networks and real hybrid composition. Device sustained performance, thermal behavior across a full episode, and subjective visual realism must be evaluated on A16; do not infer FPS from one timestamp.
