# Anidelux 2.8.0 — refinement after iPhone trial

Anidelux is an unofficial Anixart client, derived from AniSaturn (MIT; retain the upstream notices).

Acceptance checklist for iPhone testing:

- Open an announced title with no released episodes: the action is «Скоро», not a dead player entry. Open an airing title with a released episode: «Смотреть» still opens the voice/episode selection and Cinema player.
- At the top of a release-detail page, the poster-derived background reaches the safe areas and transitions into the scrolling background without a hard seam, even when art arrives asynchronously. Check a slow connection and scroll down/back.
- Open recommendation preferences from the home feed. Set status, category, genres and country; verify persisted options and results, including the empty-personalized-recommendations case. Clear filters and verify the default recommendations return. Do not invent catalogue results.
- Switch every home and bookmark category by tapping and swiping. The selected capsule is rounded, centered where scroll bounds permit, and never paints outside the glass rail. Nearby categories remain accessible.
- The new wordmark matches brand typography; a small custom crystal replaces the emoji snowflake. Header profile shows account avatar with fallback and opens profile on one tap.
- Continue watching appears once, with accessible title, episode, timestamp, play and close. Content scrolls beneath it, and player resume position remains accurate. Check multiple main tabs, opening the player and dismissing the banner.
- Choose another voice-over and episode. Verify the style matches the app and that the actual source changes; check back navigation.
- In Appearance choose new palette, effect, animation settings; inspect light/dark mode and other pages, force quit and reopen; verify color settings persist. Turn on Reduce Motion and Reduce Transparency; animations/blur should honor accessibility settings.
- Test signed installation on a real device; a successful unsigned compile is not a physical-device UI test.
