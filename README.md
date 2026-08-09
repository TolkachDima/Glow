# Facebook Glow — Framework Stage F0

This branch is a crash-isolation build for exact **Facebook 536.0.0 (810658357)** and **Glow 1.3.1**.

## Purpose

Glow deliberately aborts during its sideload initializer when another app-local file ending in `.dylib` is loaded. Previous `FollowingOnly.dylib` and `ReelsBlocker.dylib` builds therefore crashed before their Facebook hooks ran.

Static analysis shows that Glow only enumerates immediate files in the app root and `Frameworks`, retains names ending in `.dylib`, and compares loaded-image basenames against that list. Stage F0 tests the smallest alternative carrier:

```text
Frameworks/
  Glow.dylib
  CleanFeedStageF0.framework/
    CleanFeedStageF0
    Info.plist
```

`CleanFeedStageF0` is a valid arm64 Mach-O framework executable, but its source is intentionally empty. It has no initializer, Objective-C/Swift metadata, hooks, preferences, logging, filesystem access, network access, or dependency other than `libSystem`.

Stage F0 does **not** remove Reels or recommendations. Its only question is whether Facebook, Glow, Login, and signing remain stable with the framework mapped into the process.

## Reproducible A/B build

Run **Actions → Build Facebook Glow Framework Stage F0 → Run workflow**.

The workflow pins and verifies:

- Facebook `536.0.0`, build `810658357`, bundle ID `com.facebook.Facebook`;
- the exact decrypted IPA and Facebook framework hashes;
- Glow `1.3.1` and its release `.deb` hash;
- cyan `1.4.4` by commit and archive hash;
- the framework layout, install name, architecture, dependencies, absence of initializers, and signatures;
- unchanged Facebook, FBShared, FBRarelyUsed, and Glow executable code.

It creates two draft-release files:

1. `Facebook_536.0.0_GlowOnly_F0_Control.ipa` — Glow-only control.
2. `Facebook_536.0.0_Glow_Framework_StageF0.ipa` — the same control plus the inert framework.

Both Actions artifacts are pseudo-signed for TrollStore/AppSync. For ordinary installation, sign each IPA independently with the same Apple Development certificate and provisioning profile. Keep the bundle ID exactly `com.facebook.Facebook`; changing it disables the analyzed Glow sideload path and also changes Facebook login/keychain behavior.

## Device acceptance

Test the candidate before the control on a clean app installation:

1. launch it cold three times and leave it open for at least 30 seconds;
2. complete Login, terminate the app, and relaunch it;
3. background and resume it;
4. long-press a Facebook tab and confirm Glow settings open;
5. enable one harmless Glow setting and relaunch;
6. preserve any generated `.ips` before testing another build.

Passing Stage F0 only authorizes the next experiment: adding one narrow hook to this same framework. It is not evidence that broad feed/tab mutation is safe.
