#import <Foundation/Foundation.h>

#import "FollowingOnlyClassifier.h"

@interface FBFONormalModel : NSObject
@property(nonatomic, copy) NSString *identifier;
@property(nonatomic, copy) NSString *title;
@property(nonatomic, strong) id attachment;
@end

@implementation FBFONormalModel
@end

@interface FBFOSponsoredModel : FBFONormalModel
@property(nonatomic, assign) BOOL sponsored;
@end

@implementation FBFOSponsoredModel
- (BOOL)isSponsored {
    return self.sponsored;
}
@end

@interface FBFOMetadataModel : NSObject
@property(nonatomic, copy) NSString *category;
@property(nonatomic, strong) id sponsoredData;
@end

@implementation FBFOMetadataModel
@end

@interface FBFOMenuItem : NSObject
@property(nonatomic, copy) NSString *bookmarkID;
@property(nonatomic, copy) NSString *itemId;
@end

@implementation FBFOMenuItem
@end

static void FBFOAssert(BOOL condition, NSString *message) {
    if (!condition) {
        NSLog(@"FAIL: %@", message);
        exit(1);
    }
}

int main(void) {
    @autoreleasepool {
        NSArray<NSString *> *blocked = @[
            @"fb_shorts_tab",
            @"REELS_TAB",
            @"profile-reels-tab",
            @"newsfeed_infeed_recommendations",
            @"SuggestedStoryUnit",
            @"people_you_may_know",
            @"FEED_UNCONNECTED_STORY",
            @"SPONSORED",
            @"fb://shorts?id=42",
            @"SIF_ATS",
            @"MULTI_BUCKET_SIF_UNIT",
        ];
        for (NSString *marker in blocked) {
            FBFOAssert(FBFOContainsBlockedMarker(marker),
                       [NSString stringWithFormat:@"expected blocked marker: %@", marker]);
        }

        NSArray<NSString *> *allowed = @[
            @"NewsFeedFollowing",
            @"friend_story",
            @"group_feed",
            @"page_post",
            @"video_home",
            @"adventure_club",
            @"4748854339",
            @"2392950137",
        ];
        for (NSString *marker in allowed) {
            FBFOAssert(!FBFOContainsBlockedMarker(marker),
                       [NSString stringWithFormat:@"expected allowed marker: %@", marker]);
        }

        FBFONormalModel *normal = [FBFONormalModel new];
        normal.identifier = @"friend_story_123";
        normal.title = @"A followed friend wrote about making Reels";
        FBFOAssert(!FBFOShouldRemoveObject(normal), @"followed/friend story must remain");

        FBFOMenuItem *reelsMenuItem = [FBFOMenuItem new];
        reelsMenuItem.bookmarkID = @"2392950137";
        FBFOAssert(!FBFOShouldRemoveObject(reelsMenuItem),
                   @"Video Home numeric ID must not be blocked outside tab context");
        FBFOAssert(FBFOIsBlockedTabItem(reelsMenuItem), @"Reels bookmark must be removed from tabs");

        FBFOMenuItem *profileReelsItem = [FBFOMenuItem new];
        profileReelsItem.itemId = @"REELS";
        FBFOAssert(FBFOIsBlockedTabItem(profileReelsItem),
                   @"profile Reels subnav item must be removed");

        FBFOAssert(FBFOShouldRemoveObject([NSURL URLWithString:@"fb://shorts?id=42"]),
                   @"Shorts URL must be removed");
        FBFOAssert(!FBFOShouldRemoveObject([NSURL URLWithString:@"fb://watch?id=42"]),
                   @"ordinary video URL must remain");
        FBFOAssert(FBFOShouldRemoveObject([NSURL URLWithString:@"https://www.facebook.com/reel/42"]),
                   @"Facebook Reel web URL must be removed");
        FBFOAssert(!FBFOShouldRemoveObject([NSURL URLWithString:@"https://example.com/fishing-reels/"]),
                   @"external URL containing reels must remain");
        FBFOAssert(!FBFOShouldRemoveObject(@{@"action_link": @"https://example.com/suggested-products"}),
                   @"external action URL containing suggested must remain");
        FBFOAssert(!FBFOShouldRemoveObject(@{@"tracking_string": @"suggested-products"}),
                   @"opaque tracking text must not classify an organic post");
        FBFOAssert(FBFOShouldRemoveObject(@{@"tracking": @{@"category": @"FB_SHORTS"}}),
                   @"structured tracking metadata must still remove Shorts");

        FBFONormalModel *reel = [FBFONormalModel new];
        reel.identifier = @"fb_shorts_vod_newsfeed_unit";
        FBFOAssert(FBFOShouldRemoveObject(reel), @"Reels model must be removed");

        FBFONormalModel *nested = [FBFONormalModel new];
        nested.identifier = @"friend_story_456";
        nested.attachment = reel;
        FBFOAssert(FBFOShouldRemoveObject(nested), @"story containing a Reel must be removed");

        FBFOSponsoredModel *sponsored = [FBFOSponsoredModel new];
        sponsored.identifier = @"story_789";
        sponsored.sponsored = YES;
        FBFOAssert(FBFOShouldRemoveObject(sponsored), @"sponsored model must be removed");

        FBFOMetadataModel *engagement = [FBFOMetadataModel new];
        engagement.category = @"ENGAGEMENT";
        FBFOAssert(FBFOShouldRemoveObject(engagement), @"recommended ENGAGEMENT unit must be removed");

        FBFOMetadataModel *sponsoredData = [FBFOMetadataModel new];
        sponsoredData.category = @"CONNECTED_STORY";
        sponsoredData.sponsoredData = @{@"client_token": @"ad-token"};
        FBFOAssert(FBFOShouldRemoveObject(sponsoredData), @"sponsoredData must be removed");

        FBFOMetadataModel *emptySponsoredData = [FBFOMetadataModel new];
        emptySponsoredData.category = @"CONNECTED_STORY";
        emptySponsoredData.sponsoredData = @{};
        FBFOAssert(!FBFOShouldRemoveObject(emptySponsoredData),
                   @"empty sponsoredData must not remove an organic story");

        NSDictionary *falseFlags = @{
            @"is_sponsored": @NO,
            @"is_recommended": @NO,
            @"suggested_unit": NSNull.null,
        };
        FBFOAssert(!FBFOShouldRemoveObject(falseFlags), @"false schema flags must not remove a story");
        FBFOAssert(FBFOShouldRemoveObject(@{@"is_recommended": @YES}),
                   @"true recommendation flag must remove a story");

        NSArray *filtered = FBFOFilteredArray(@[normal, reel, sponsored, engagement]);
        FBFOAssert(filtered.count == 1 && filtered.firstObject == normal,
                   @"array filter must preserve only the followed story");

        NSLog(@"FollowingOnly classifier tests passed");
    }
    return 0;
}
