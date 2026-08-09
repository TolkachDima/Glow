# Facebook CleanFeed

This branch contains Stage 1 of a crash-isolated replacement for Glow on **Facebook 536.0.0 (810658357)**, plus an exact fix for Login after Apple re-signing.

## Stage 1: remove the main Reels/Video tab

Stage 0 passed its device launch test. Stage 1 still injects exactly one arm64 dylib, but adds one narrowly scoped runtime hook: `FBTabBarViewController -setMenuItems:`. The hook removes only an `FBBookmarkMenuItem` whose exact bookmark ID is `2392950137`, then lets Facebook perform its normal model and UI update.

The implementation validates the exact class, selector and Objective-C type encodings before installing. A mismatch fails open. It does not inspect localized labels, mutate a live tab bar, repair indexes, block routes, filter feed models, seed preferences, or use Glow/Substrate.

In Facebook 536, bookmark `2392950137` represents the combined Video Home surface. This means Stage 1 may remove ordinary Watch/Video access from the main tab bar together with Reels. It does not yet block Reels in profiles, the feed, search, notifications, or direct links.

## Apple-signed Login fix

The supplied wildcard provisioning profile cannot authorize Facebook's private `group.com.facebook.family` app group. On Login, unmodified Facebook asks for that group, receives `nil`, and aborts while constructing the attributes for its W3C device key. The crash occurs in Facebook's own `FBPaymentsW3CClientKitGetOrCreateDeviceBoundKeyPair`; the CleanFeed tab hook is not on the crashing stack.

For this exact Facebook binary, the workflow changes one instruction at the `FBPaymentsW3CClientKitGetOrCreateDeviceBoundKeyPair` entry point in `FBSharedFramework`. Every caller then selects Facebook's existing app-local key lookup/creation path instead of its unavailable Meta-family shared path. This keeps lookup and creation consistent in the default keychain group. It does not restore cross-app Meta key sharing, which is impossible with the third-party profile.

Run **Actions → Build Facebook CleanFeed Stage 1 Login Fix → Run workflow**. The workflow downloads and hash-checks the exact analyzed Facebook IPA and frameworks, verifies the old instruction, applies the one-byte patch, verifies the complete patched framework hash, injects the one CleanFeed dylib, and re-signs every modified binary. Install `Facebook_536.0.0_CleanFeed_Stage1_MainTab_LoginFix.ipa` as a clean install, test Login first, then verify that the main Reels/Video tab is absent, cold-launch three times, and background/resume.
