# Facebook Glow — Framework Stage F5

This branch adds native single-video viewing to exact **Facebook 536.0.0
(810658357)** and **Glow 1.3.1**. It is built directly on Stage F4.

## Preserved behavior

Stage F5 keeps every earlier change:

- Glow flags `noAds`, `noRecs`, `noReels`, `noPYMK`, and `noStoryPYMK` are
  enabled in the `com.dvntm.glow` suite;
- the combined Video Home/Watch bottom shortcut (`2392950137`) is removed when
  represented by the exact `FBNativeMenuItem` or `FBBookmarkMenuItem` classes;
- the exact profile/page subnav item whose `itemId` is `REELS` is removed with
  selected-index remapping;
- the known Marketplace Ads, Themed Ads, and Boosted Listing Ads companion
  queries remain gated, while organic Marketplace pagination stays enabled.

The carrier remains the extensionless framework accepted by Glow's sideload
guard. No second loose `.dylib` or additional framework is introduced:

```text
Frameworks/
  Glow.dylib
  CleanFeedStageF0.framework/
    CleanFeedStageF0
    Info.plist
```

## Stage F5 single-video change

Facebook already has a native Boolean that decides whether its vertical VDD
viewer constructs a next-video chain. Stage F5 changes only this exact method:

```text
FBVideoHomeShortsVDDExperimentConfiguration
  -isChainingDisabled    B16@0:8    -> YES
```

The class is required to come from `FBSharedFramework`, and the method and ABI
must match Facebook 536 exactly. Any mismatch fails open without installing the
hook.

Static tracing shows this value is consumed while constructing the vertical
Shorts/VDD surface and by its auto-advance/fetch policy. The root story/video is
carried separately. The intended native no-chain behavior therefore keeps the
selected video while preventing construction or advancement to a following
video.

This stage does not intercept gestures, mutate pager arrays, cancel fetches,
patch the large intent struct, or hook UIKit. The single scalar method is the
only new runtime change.

## Exact scope

The change applies to every entry point that uses this exact Shorts/VDD
configuration, not only videos opened from News Feed. It does not remove inline
videos from Home. A one-card viewer may still rubber-band when swiped, but it
must not reveal another video. Generic or legacy full-screen viewers that do not
consult this exact configuration are left untouched unless device testing proves
that one needs an isolated later stage.

## Reproducible A/B build

Run **Actions → Build Facebook Glow Framework Stage F5 → Run workflow**.

The workflow reconstructs the exact Stage F4 control from commit
`e13e4041366feae1d5c76b3d56aa1566586ba001`, then independently creates Stage
F4 and Stage F5 from one Glow-only base. It pins Facebook, FBSharedFramework,
FBRarelyUsedFramework, Glow, Cyan, source hashes, carrier UUIDs, executable text
hashes, initializer order, and load order:

```text
FBSharedFramework < Glow < CleanFeedStageF0.framework
```

Action outputs are pseudo-signed for TrollStore/AppSync. For ordinary iOS
installation, sign the final IPA with an Apple Development identity and a
matching provisioning profile while keeping bundle ID `com.facebook.Facebook`.

## Device acceptance

1. Cold-launch Stage F5 three times and complete Login/relaunch.
2. Open a vertical video from Home and confirm the selected video starts at the
   expected item/time.
3. Swipe up and down at least three times and let playback finish. No different
   video may appear or auto-advance.
4. Confirm Back restores the prior feed position; test comments, Share, menu,
   portrait/landscape, and background/resume.
5. Confirm normal inline videos still play, then recheck Marketplace pagination
   and the earlier Home, main-tab, profile, and Glow behavior.
6. Preserve any `.ips` if the app exits.

Only a clean device pass authorizes treating F5 as the new baseline.
