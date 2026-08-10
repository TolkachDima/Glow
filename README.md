# Facebook Glow — Framework Stage F2

This branch is a two-hook device-test build for exact **Facebook 536.0.0 (810658357)** and **Glow 1.3.1**.

## Why this stage exists

Stage F0 proved that Facebook, Login, Glow, the supplied Apple Development signature, and the extensionless framework carrier can coexist. Stage F1 then passed launch, Login, normal use, and removal of the combined Video Home/Watch main shortcut on a real device.

Stage F2 preserves the same carrier path and the complete F1 hook:

```text
Frameworks/
  Glow.dylib
  CleanFeedStageF0.framework/
    CleanFeedStageF0
    Info.plist
```

It adds exactly one new Objective-C runtime hook:

```text
FBNavigationItemSubnavRenderModel +readyWithItems:selectedIndex:
```

The hook removes exactly one `FBNavigationItemSubnavItem` whose `itemId` is `REELS`. It remaps the selected index in the same model-factory call. Runtime encodings and exact classes are checked before installation; invalid indexes, duplicate Reels items, unexpected classes, and empty results all fail open.

There is no Substrate dependency, delayed traversal, live UI mutation, asynchronous index repair, feed filtering, route interception, preference write, logging, or Facebook binary patch in this framework.

## Exact scope

F1 remains unchanged: it removes `kVideoHomeMenuItemIdentifier` (`2392950137`), which is the combined Video Home/Watch main shortcut rather than a Reels-only bookmark.

F2 additionally removes the exact `REELS` sub-navigation item used by Facebook's profile/page Reels surface. The factory is shared, so the same exact item is also removed if Facebook uses it in another sub-navigation model.

Stage F2 does **not** yet block:

- Reels units inside feeds;
- Reels deep links, search results, notifications, or generic player routes;
- recommendations beyond Glow's own optional filters;
- Facebook Home ranking or force it into a strict Following-only feed.

## Reproducible A/B build

Run **Actions → Build Facebook Glow Framework Stage F2 → Run workflow**.

The workflow pins and verifies the exact Facebook IPA, Facebook framework hashes, Glow release, and cyan packager. It independently builds both outputs from one shared Glow-only baseline:

1. `Facebook_536.0.0_Glow_Framework_StageF1_MainTab_Control.ipa` — a reproducibility build of the unchanged F1 source.
2. `Facebook_536.0.0_Glow_Framework_StageF2_ProfileTab.ipa` — F1 plus the one guarded `REELS` subnav hook.

Both artifacts are independently produced from one Glow-only baseline. They keep `FBSharedFramework < Glow < carrier` in load order. The workflow pins both carrier builds and verifies that every non-signature file except the carrier executable is identical, while Facebook, FBShared, FBRarelyUsed, and Glow executable code remain unchanged.

The literal device-passed signed F1 control is not rebuilt or repackaged. Its SHA-256 is `0bf791e567b9e48e3ef91ab42765f03adb77b70d7e3a5414b508e964e55f1915`.

Actions outputs are pseudo-signed for TrollStore/AppSync. For ordinary installation, sign each final IPA independently with the same Apple Development certificate and provisioning profile. Keep bundle ID exactly `com.facebook.Facebook` so Glow's analyzed sideload compatibility path remains active.

## Device acceptance

Test the F2 candidate first:

1. clean-install and cold-launch three times;
2. complete Login, terminate, and relaunch;
3. confirm the Video/Watch shortcut remains absent;
4. open a person and a Page profile and confirm the Reels subnav item is absent;
5. open every remaining main tab;
6. open an ordinary video from a profile or direct link;
7. background and resume;
8. long-press a tab and confirm Glow settings still open;
9. preserve any `.ips` before reinstalling the unchanged signed F1 control.

Only a clean F2 device pass authorizes the next isolated stage. Feed and route blocking remain separate experiments.
