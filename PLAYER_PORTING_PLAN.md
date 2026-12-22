# APK → iOS player port

Branch: `ios-player-v1`

## Implemented in v1

- Reads preferred video quality from `selected_video_quality` in UserDefaults, with 720p fallback.
- Falls back to the highest numeric quality when the preferred quality is unavailable.
- Enables native AVPlayer controls and Picture in Picture.
- Starts playback in full screen and pauses at the end.
- Uses AniSaturn metadata for the system Now Playing surface.
- Guards against an empty stream URL.

## APK features still to port

The Android APK exposes settings/strings for:

- subtitle selection and subtitle rendering;
- quality picker in the player overlay;
- source/player selection;
- rewind interval and double-tap/skip controls;
- playback speed;
- orientation lock;
- automatic next episode;
- download queue and download quality;
- DNS fallback and stream error recovery;
- first-episode and episode notifications.

## Required inputs before protected features

1. A permitted API/media backend and its documentation.
2. Confirmation that the supplied stream URLs may be used in the iOS client.
3. Product decisions for downloads (offline storage limits, DRM, and background transfers).
4. Apple Developer Team/certificates for a signed IPA. GitHub Actions can build an unsigned IPA without these secrets.

The current upstream project is MIT-licensed and keeps its original copyright notice. Keep the LICENSE file and attribution in redistributed builds.
