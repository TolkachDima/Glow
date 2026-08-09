# Facebook CleanFeed

This branch starts a crash-isolated replacement for Glow on **Facebook 536.0.0 (810658357)**.

## Stage 0: launch control

Stage 0 injects exactly one inert arm64 dylib. Its empty pure-C initializer performs no work: no Objective-C, Foundation, UIKit, Substrate, preferences, dynamic lookup, or Facebook hooks. Glow and every previous companion dylib are absent.

This build intentionally does **not** remove Reels or recommendations. First it must prove that one custom image can cold-launch reliably. After the device launch check passes, later stages will add one narrowly scoped behavior at a time so any regression has one cause.

Run **Actions → Build Facebook CleanFeed Stage 0 → Run workflow**. The workflow downloads and hash-checks the exact analyzed Facebook IPA. Install the resulting `Facebook_536.0.0_CleanFeed_Stage0.ipa` with TrollStore/AppSync, cold-launch it three times, leave it open for 30 seconds, then background and resume it.
