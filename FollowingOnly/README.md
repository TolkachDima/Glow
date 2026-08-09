# FollowingOnly

`FollowingOnly.dylib` is a direct Objective-C runtime companion for the decrypted arm64 Facebook `536.0.0 (810658357)` app. It does not require Theos. Cyan injects it as a weak `@rpath/FollowingOnly.dylib` dependency alongside Glow and provides ElleKit's CydiaSubstrate-compatible hook runtime.

## Why this is separate from Glow

Glow v1.3.1 is distributed as a closed precompiled dylib. Its `RemoveReelsCarousel` setting filters only the `FB_SHORTS` feed category, and its recommendation filter covers the older `ENGAGEMENT` category. It does not remove the Reels tab and does not cover newer unconnected-feed markers in Facebook 536.

This companion is source-controlled and pinned to one Facebook build so every private selector and ABI can be reviewed.

## Runtime layers

1. **Connected feed:** Home requests are changed to Facebook's native chronological `NewsFeedMostRecent` / `MOST_RECENT_FEED_DEFAULT` Feeds configuration.
2. **Feed models:** news-feed edges and ranker output are filtered using non-localized model categories, type identifiers, and boolean flags. Visible post text is never inspected.
3. **Shorts validators:** the four Facebook 536 Shorts IFU validators return the app's `invalid` result (`4`).
4. **Navigation model:** Reels is removed through `FBAppSectionManager` using bookmark ID `2392950137` and `hideTab:`.
5. **Tab fallbacks:** `FBTabBar` removes the main Reels tab, while `FBNavigationItemSubnavController` removes profile/page Reels items by the exact `REELS` item ID.
6. **Routes:** `FBRootIntentHandler` drops Shorts/Reels targets; URL conversion rejects `fb://shorts` routes.
7. **Background work:** Reels-tab auto-refresh trigger builders are disabled.

All hooks install dynamically with the Objective-C runtime. Missing selectors fail open, while the exact Facebook bundle version is enforced both before injection and at dylib startup.

## Verification

```sh
scripts/test-following-only.sh
scripts/build-following-only.sh
scripts/verify-injected-ipa.sh Facebook_536.0.0_FollowingOnly_Glow_v1.3.1.ipa
```

The classifier tests cover stable Facebook identifiers, nested Reels attachments, `ENGAGEMENT` recommendations, `sponsoredData`, normal connected stories, and false-positive guards.

On-device acceptance should cover cold/warm launch, 200+ Home units, pagination, main/profile navigation, search, menu links, notifications, and `fb://shorts` deep links. Check device logs for the `[FollowingOnly]` prefix.
