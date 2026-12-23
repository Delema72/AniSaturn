# Anidelux 2.8.1 — feedback fixes
- Own profile: rating cards and viewing dynamics use current palette rather than black defaults; data and statistics retained.
- Comment cards across the app (weekly, release, profile and replies): smaller, readable type, matching palette and actual author/date/actions.
- Feed: reorganized readable real article cards, controls and scrolling.
- Interactive page swipe: category highlight follows the gesture continuously; cancellation reverts.
- New bundle ID `anidelux.tg` (requested). iOS treats this as a separate app identity from `delta.cion.anisaturn`. Do not delete the old app before confirming access and data. Sign into the same server account. Account data stored on the server is distinct from app-local preferences, watch positions and login session; the new sandbox does not automatically access the old one's private storage.
- The old bundle ID remains an explicit GitHub workflow build option if a migration utility is later needed.
- Device verification: check the profile ratings/chart in dark and light palettes, weekly comments and replies, feed article open/read/vote, swipe both directions and cancel a swipe, and confirm the new app installs alongside the prior version.
