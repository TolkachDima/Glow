# Facebook Glow — Framework Stage F1

This branch is a one-hook device-test build for exact **Facebook 536.0.0 (810658357)** and **Glow 1.3.1**.

## Why this stage exists

Stage F0 proved on a real device that Facebook, Login, Glow, the supplied Apple Development signature, and an extensionless framework carrier can coexist. The user completed Login and normal app use without a crash.

Stage F1 preserves the same carrier path:

```text
Frameworks/
  Glow.dylib
  CleanFeedStageF0.framework/
    CleanFeedStageF0
    Info.plist
```

The candidate changes only the framework executable. It adds exactly one Objective-C runtime hook to Facebook's main-tab model setter:

```text
FBTabBarViewController -setMenuItems:
```

Before Facebook derives its tab-bar views and indexes, the hook removes an exact `FBBookmarkMenuItem` whose `bookmarkID` is `2392950137`. Runtime method encodings are checked before installation, all hook state is published before the implementation swap, the input order is preserved, an empty result fails open, and Facebook's original setter is called exactly once.

There is no Substrate dependency, delayed traversal, live tab mutation, selected-index repair, feed filtering, route interception, preference write, logging, or Facebook binary patch in this framework.

## Exact scope

In Facebook 536, `2392950137` is `kVideoHomeMenuItemIdentifier`: the combined Video Home/Watch surface. It is not a Reels-only bookmark.

Stage F1 therefore removes the main **Video/Watch shortcut together with Reels**. This is intentionally conservative for the first behavior-bearing framework test, but it also removes convenient tab-bar access to ordinary Watch videos. Ordinary videos can still be reached elsewhere.

Stage F1 does **not** yet block:

- Reels units inside feeds;
- profile/page Reels sub-tabs;
- Reels deep links, search results, notifications, or generic player routes;
- recommendations beyond Glow's own optional filters;
- Facebook Home ranking or force it into a strict Following-only feed.

## Reproducible A/B build

Run **Actions → Build Facebook Glow Framework Stage F1 → Run workflow**.

The workflow pins and verifies the exact Facebook IPA, Facebook framework hashes, Glow release, and cyan packager. It independently builds both outputs from one shared Glow-only baseline:

1. `Facebook_536.0.0_Glow_Framework_StageF0_Control.ipa` — the already proven inert framework.
2. `Facebook_536.0.0_Glow_Framework_StageF1_MainTab.ipa` — the identical framework path and Info.plist with the one guarded hook.

Both artifacts keep Glow before the carrier in the main executable's weak-load order. The workflow verifies that Facebook, FBShared, FBRarelyUsed, and Glow executable code remain unchanged; the only behavioral A/B difference is the carrier executable.

Actions outputs are pseudo-signed for TrollStore/AppSync. For ordinary installation, sign each final IPA independently with the same Apple Development certificate and provisioning profile. Keep bundle ID exactly `com.facebook.Facebook` so Glow's analyzed sideload compatibility path remains active.

## Device acceptance

Test the F1 candidate first:

1. clean-install and cold-launch three times;
2. complete Login, terminate, and relaunch;
3. confirm the Video/Watch shortcut is absent;
4. open every remaining main tab;
5. background and resume;
6. long-press a tab and confirm Glow settings still open;
7. open an ordinary video from a profile or direct link;
8. preserve any `.ips` before testing the F0 control.

Only a clean F1 device pass authorizes the next isolated stage. Feed, profile-tab, and route blocking must be introduced and tested separately rather than bundled into this experiment.
