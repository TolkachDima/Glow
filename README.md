# Facebook Glow — Framework Stage F3

This branch is a minimal correction stage for exact **Facebook 536.0.0
(810658357)** and **Glow 1.3.1**.

## What F2 device testing proved

Stage F2 launched, completed Login, and remained usable, but the bottom Video
shortcut and Home Reels were still visible.

The main-tab hook and its ABI were correct. The predicate was not: Facebook 536
constructs bookmark `2392950137` as an exact `FBNativeMenuItem`, while F2 only
accepted `FBBookmarkMenuItem`. The hook therefore forwarded the original array.

## Stage F3 changes

The existing `FBTabBarViewController -setMenuItems:` hook now accepts exactly
two menu-item classes after validating `-bookmarkID` as `@16@0:8` on both:

- `FBNativeMenuItem`;
- `FBBookmarkMenuItem`.

It still removes only bookmark `2392950137`, fails open on unexpected models,
preserves order, and calls Facebook's original setter once.

Stage F3 also enables five existing Glow filters through Glow's public
persistent suite `com.dvntm.glow`:

- `noAds`;
- `noRecs`;
- `noReels`;
- `noPYMK`;
- `noStoryPYMK`.

This reuses Glow's already device-tested model hook instead of duplicating the
private `FBMemModelObject`/Pando ABI. The exact F2 profile-subnav hook remains
unchanged and removes one `FBNavigationItemSubnavItem` whose `itemId` is
`REELS`, with atomic selected-index remapping.

The carrier remains the extensionless framework proven by Stage F0:

```text
Frameworks/
  Glow.dylib
  CleanFeedStageF0.framework/
    CleanFeedStageF0
    Info.plist
```

There is no extra loose dylib, Substrate dependency, delayed view traversal,
live tab-array cleanup, route hook, private aggregate access, logging, network
code, or Facebook binary patch.

## Exact scope

Bookmark `2392950137` is the combined Video Home/Watch shortcut, not a
Reels-only bookmark. Stage F3 intentionally removes that bottom shortcut,
including ordinary Watch access from that entry point.

Glow 1.3.1 filters these known model signals:

- `SPONSORED` and non-null `sponsoredData`;
- `ENGAGEMENT`;
- `FB_SHORTS`;
- `ENGAGEMENT_QP`;
- `PYMK_STORY`.

This stage therefore targets the currently observed bottom shortcut, Home Reels
carousel, recommended units, ads, and People You May Know. It does **not** yet
prove removal of every vertical-video route, every server recommendation type,
search results, notifications, generic players, or a strict Following-only
query.

## Reproducible A/B build

Run **Actions → Build Facebook Glow Framework Stage F3 → Run workflow**.

The workflow pins Facebook, FBSharedFramework, FBRarelyUsedFramework, Glow, and
cyan. It reconstructs the prior F2 carrier from commit
`4b0a89e2b51a1c84c23b8062c4eaaada77b315c7`, then independently builds F2 and
F3 from one Glow-only base. It verifies carrier UUID/text hashes, initializer
order, `FBSharedFramework < Glow < carrier` load order, and unchanged Facebook
and Glow executable code.

Action outputs are pseudo-signed for TrollStore/AppSync. For ordinary install,
sign the final IPA with an Apple Development identity and provisioning profile,
keeping bundle ID exactly `com.facebook.Facebook`.

## Device acceptance

1. Install Stage F3 and cold-launch three times.
2. Complete Login, terminate, and relaunch.
3. Confirm the bottom Video/Watch shortcut is absent.
4. Scroll Home through locations that previously showed Reels and recommendations.
5. Open a person and a Page profile; confirm the exact Reels subnav is absent.
6. Open every remaining main tab and play an ordinary video from a profile.
7. Background and resume.
8. Long-press a tab and confirm Glow settings still open with the five filters enabled.
9. Preserve any `.ips`. To reproduce the old F2 behavior, delete Facebook and
   clean-install signed F2; installing it over F3 keeps F3's persisted Glow keys
   and is not a valid control.

Only a clean device pass authorizes a later isolated route or remaining-feed
stage.
