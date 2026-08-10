# Facebook Glow — Framework Stage F4

This branch adds a minimal Marketplace ads gate to exact **Facebook 536.0.0
(810658357)** and **Glow 1.3.1**. It is built directly on the device-tested
Stage F3 behavior.

## Preserved Stage F3 behavior

Stage F4 keeps the existing changes unchanged:

- Glow flags `noAds`, `noRecs`, `noReels`, `noPYMK`, and `noStoryPYMK` are
  enabled in the `com.dvntm.glow` suite;
- the combined Video Home/Watch bottom shortcut (`2392950137`) is removed when
  represented by the exact `FBNativeMenuItem` or `FBBookmarkMenuItem` classes;
- the exact profile/page subnav item whose `itemId` is `REELS` is removed with
  selected-index remapping.

The carrier remains the extensionless framework accepted by Glow's sideload
guard:

```text
Frameworks/
  Glow.dylib
  CleanFeedStageF0.framework/
    CleanFeedStageF0
    Info.plist
```

## Stage F4 Marketplace change

Marketplace Home is a React Native/Hermes/Relay surface, so Glow's normal
`FBMemModelObject` filters do not clean it. Stage F4 does not touch Marketplace
UI arrays, GraphQL payloads, network tasks, or Hermes bytecode. It intercepts
only these two exact values on `RCTMobileConfigNative`:

- `mp_home_data_fetch_2025:should_gate_out_ad_queries_until_user_scroll` →
  boxed `true`;
- `mp_home_data_fetch_2025:get_scroll_distance_for_ads_query` →
  `{ isSafe: true, value: 2147483647 }`.

Facebook's original getter is called first for both keys. The replacement is
used only after validating the original return type; every other MobileConfig
key is returned unchanged. Both methods and their ABI (`@24@0:8@16`) are
validated before either implementation is changed. The inert distance hook is
installed first, then the Boolean gate.

Static tracing of Facebook's Hermes bundle shows that these values keep the
Marketplace Ads, Themed Ads, and Boosted Listing Ads companion queries gated,
including after scrolling. Organic Marketplace data and pagination use a
separate path and remain enabled.

## Exact scope

Stage F4 targets the three known Marketplace advertising query companions. It
does not:

- redirect Marketplace to Following;
- make listings chronological or subscriptions-only;
- re-rank or remove ordinary organic listings;
- promise removal of every recommendation module;
- prove that a sponsored-looking tile can never be injected into an organic
  server response.

Search, filters, location, product details, Saved, Inbox, seller messaging,
selling flows, Your listings, and explicit Marketplace deep links are not
intercepted.

## Reproducible A/B build

Run **Actions → Build Facebook Glow Framework Stage F4 → Run workflow**.

The workflow reconstructs the exact Stage F3 control from commit
`2ba5b444bbbe92fe7c389f7ceb5dc7c8103c692a`, then independently creates Stage
F3 and Stage F4 from one Glow-only base. It pins Facebook, FBSharedFramework,
FBRarelyUsedFramework, Glow, Cyan, source hashes, carrier UUIDs, and executable
text hashes. It also verifies initializer and load order:

```text
FBSharedFramework < Glow < CleanFeedStageF0.framework
```

Action outputs are pseudo-signed for TrollStore/AppSync. For normal iOS
installation, sign the final IPA with an Apple Development identity and a
matching provisioning profile while keeping bundle ID
`com.facebook.Facebook`.

## Device acceptance

1. Cold-launch Stage F4 three times and complete Login/relaunch.
2. Open Marketplace, pull to refresh, and scroll through at least three
   pagination cycles.
3. Confirm organic listings continue and no Sponsored, Ad, Promoted, or
   Boosted card appears before or after scrolling.
4. Open a product and return; test Search, filters/location, Saved, Inbox and
   seller messaging, Sell/create draft, and Your listings.
5. Open an external product/search/inbox link and confirm its destination is
   preserved.
6. Switch tabs repeatedly, background/resume, and recheck the Stage F3 Home,
   bottom-tab, profile-Reels, and Glow-settings behavior.
7. Preserve any `.ips` if the app exits.

Only a clean device pass authorizes treating F4 as the new baseline.
