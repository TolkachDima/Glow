# Facebook CleanFeed

This branch contains Stage 1 of a crash-isolated replacement for Glow on **Facebook 536.0.0 (810658357)**.

## Stage 1: remove the main Reels/Video tab

Stage 0 passed its device launch test. Stage 1 still injects exactly one arm64 dylib, but adds one narrowly scoped runtime hook: `FBTabBarViewController -setMenuItems:`. The hook removes only an `FBBookmarkMenuItem` whose exact bookmark ID is `2392950137`, then lets Facebook perform its normal model and UI update.

The implementation validates the exact class, selector and Objective-C type encodings before installing. A mismatch fails open. It does not inspect localized labels, mutate a live tab bar, repair indexes, block routes, filter feed models, seed preferences, or use Glow/Substrate.

In Facebook 536, bookmark `2392950137` represents the combined Video Home surface. This means Stage 1 may remove ordinary Watch/Video access from the main tab bar together with Reels. It does not yet block Reels in profiles, the feed, search, notifications, or direct links.

Run **Actions → Build Facebook CleanFeed Stage 1 → Run workflow**. The workflow downloads and hash-checks the exact analyzed Facebook IPA and FBSharedFramework binary. Install `Facebook_536.0.0_CleanFeed_Stage1_MainTab.ipa`, cold-launch it three times, leave it open for 30 seconds, verify that the main Reels/Video tab is absent, then background and resume it.
