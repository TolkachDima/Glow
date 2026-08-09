#import "FollowingOnlyClassifier.h"

#import <objc/message.h>
#import <objc/runtime.h>

static const NSUInteger FBFOTraversalDepthLimit = 4;
static const NSUInteger FBFOTraversalObjectLimit = 96;
static const NSUInteger FBFOCollectionItemLimit = 48;

static NSString *FBFONormalizedMarker(NSString *value) {
    return [[value lowercaseString] stringByReplacingOccurrencesOfString:@"-" withString:@"_"];
}

BOOL FBFOContainsBlockedMarker(NSString *value) {
    if (![value isKindOfClass:NSString.class] || value.length == 0) {
        return NO;
    }

    NSString *marker = FBFONormalizedMarker(value);
    static NSArray<NSString *> *substrings;
    static NSSet<NSString *> *exactValues;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // These are Facebook's internal identifiers, not localized UI text.
        substrings = @[
            @"reels",
            @"reel_",
            @"_reel",
            @"fbshorts",
            @"fb_shorts",
            @"short_form_video",
            @"shorts_",
            @"_shorts",
            @"fb://shorts",
            @"recommendation",
            @"recommended",
            @"suggested",
            @"infeed_recommendations",
            @"people_you_may_know",
            @"peopleyoumayknow",
            @"pymk_",
            @"_pymk",
            @"fbpymk",
            @"fbsif",
            @"groups_you_should_join",
            @"pages_you_may_like",
            @"unconnected_story",
            @"sponsored",
            @"advertisement",
            @"feed_ads",
            @"feed_ad_",
        ];
        exactValues = [NSSet setWithArray:@[
            @"fb_shorts",
            @"fb_shorts_tab",
            @"fb_shorts_tab_event",
            @"fb_shorts_vod_newsfeed_unit",
            @"reels_tab",
            @"reels_tab_on_profile",
            @"profile_reels_tab",
            @"facebook_reels",
            @"fb_reels",
            @"fb_short_tab",
            @"fb_shorts_tab",
            @"engagement",
            @"engagement_qp",
            @"feed_unconnected_story",
            @"newsfeed_recommendations",
            @"pymk_story",
            @"pymk",
            @"sif",
            @"sif_ats",
            @"multi_bucket_sif_unit",
            @"sponsored",
        ]];
    });

    if ([exactValues containsObject:marker]) {
        return YES;
    }
    for (NSString *substring in substrings) {
        if ([marker containsString:substring]) {
            return YES;
        }
    }
    return NO;
}

static BOOL FBFOIsObjectGetter(id object, SEL selector) {
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    if (method == NULL || method_getNumberOfArguments(method) != 2) {
        return NO;
    }

    char returnType[16] = {0};
    method_getReturnType(method, returnType, sizeof(returnType));
    return returnType[0] == '@' || returnType[0] == '#';
}

static id _Nullable FBFOSafelyReadObject(id object, NSString *selectorName) {
    SEL selector = NSSelectorFromString(selectorName);
    if (![object respondsToSelector:selector] || !FBFOIsObjectGetter(object, selector)) {
        return nil;
    }

    @try {
        return ((id (*)(id, SEL))(void *)objc_msgSend)(object, selector);
    } @catch (__unused NSException *exception) {
        return nil;
    }
}

static BOOL FBFOIsBlockedRouteValue(id value) {
    NSString *URLString = nil;
    if ([value isKindOfClass:NSURL.class]) {
        URLString = [value absoluteString];
    } else if ([value isKindOfClass:NSString.class]) {
        URLString = value;
    } else {
        URLString = FBFOSafelyReadObject(value, @"absoluteString");
    }
    if (![URLString isKindOfClass:NSString.class] || URLString.length == 0) {
        return NO;
    }

    NSString *normalizedRoute = FBFONormalizedMarker(URLString);
    static NSSet<NSString *> *exactRouteIdentifiers;
    static dispatch_once_t routeIdentifierOnceToken;
    dispatch_once(&routeIdentifierOnceToken, ^{
        exactRouteIdentifiers = [NSSet setWithArray:@[
            @"reel", @"reels", @"shorts", @"reels_tab", @"reels_tab_social_tab",
            @"profile_reels_tab", @"fb_reels", @"fb_shorts", @"fb_shorts_tab",
        ]];
    });
    if ([exactRouteIdentifiers containsObject:normalizedRoute] ||
        [normalizedRoute hasPrefix:@"/reel/"] ||
        [normalizedRoute hasPrefix:@"/reels/"] ||
        [normalizedRoute hasPrefix:@"/shorts/"]) {
        return YES;
    }

    NSURLComponents *components = [NSURLComponents componentsWithString:URLString];
    NSString *scheme = components.scheme.lowercaseString;
    NSString *host = components.host.lowercaseString;
    if ([scheme isEqualToString:@"fb"] &&
        ([host isEqualToString:@"shorts"] || [host isEqualToString:@"reels"])) {
        return YES;
    }

    BOOL isFacebookWebURL =
        ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) &&
        ([host isEqualToString:@"facebook.com"] || [host hasSuffix:@".facebook.com"]);
    if (!isFacebookWebURL) {
        NSString *query = components.query;
        if (query.length == 0 && [URLString containsString:@"="]) {
            query = URLString;
        }
        if (query.length > 0) {
            NSURLComponents *queryComponents = [NSURLComponents
                componentsWithString:[@"fb://route?" stringByAppendingString:query]];
            for (NSURLQueryItem *item in queryComponents.queryItems) {
                if ([exactRouteIdentifiers containsObject:FBFONormalizedMarker(item.value)]) {
                    return YES;
                }
            }
        }
        return NO;
    }

    NSArray<NSString *> *pathComponents = components.URL.pathComponents;
    NSString *firstPathComponent = pathComponents.count > 1
        ? [pathComponents[1] lowercaseString]
        : nil;
    return [firstPathComponent isEqualToString:@"reel"] ||
        [firstPathComponent isEqualToString:@"reels"] ||
        [firstPathComponent isEqualToString:@"shorts"];
}

static BOOL FBFOSafelyReadBoolean(id object, NSString *selectorName) {
    SEL selector = NSSelectorFromString(selectorName);
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    if (![object respondsToSelector:selector] || method == NULL || method_getNumberOfArguments(method) != 2) {
        return NO;
    }

    char returnType[16] = {0};
    method_getReturnType(method, returnType, sizeof(returnType));
    if (returnType[0] != 'B' && returnType[0] != 'c' && returnType[0] != 'C') {
        return NO;
    }

    @try {
        return ((BOOL (*)(id, SEL))(void *)objc_msgSend)(object, selector);
    } @catch (__unused NSException *exception) {
        return NO;
    }
}

static BOOL FBFOIsMetadataDictionaryKey(NSString *key) {
    NSString *normalized = FBFONormalizedMarker(key);
    static NSArray<NSString *> *metadataParts;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        metadataParts = @[
            @"type", @"category", @"identifier", @"tracking", @"analytics",
            @"module", @"surface", @"entrypoint", @"entry_point", @"source",
            @"style", @"bucket", @"sponsor", @"recommend", @"suggest", @"reel",
            @"shorts", @"ad_", @"is_ad", @"url", @"deeplink", @"action_link",
        ];
    });
    for (NSString *part in metadataParts) {
        if ([normalized containsString:part]) {
            return YES;
        }
    }
    return NO;
}

static BOOL FBFOIsRouteDictionaryKey(NSString *key) {
    NSString *normalized = FBFONormalizedMarker(key);
    return [normalized isEqualToString:@"url"] ||
        [normalized hasSuffix:@"_url"] ||
        [normalized containsString:@"deeplink"] ||
        [normalized containsString:@"action_link"];
}

static BOOL FBFOInspectObject(id object,
                              NSUInteger depth,
                              NSMutableSet<NSValue *> *visited,
                              BOOL inspectString) {
    if (object == nil || depth > FBFOTraversalDepthLimit || visited.count >= FBFOTraversalObjectLimit) {
        return NO;
    }

    if ([object isKindOfClass:NSString.class]) {
        if ([object containsString:@"://"]) {
            return inspectString && FBFOIsBlockedRouteValue(object);
        }
        return inspectString && FBFOContainsBlockedMarker(object);
    }
    if ([object isKindOfClass:NSURL.class]) {
        return FBFOIsBlockedRouteValue(object);
    }
    if ([object isKindOfClass:NSNumber.class] ||
        [object isKindOfClass:NSData.class] ||
        object == NSNull.null) {
        return NO;
    }

    NSValue *identity = [NSValue valueWithPointer:(__bridge const void *)object];
    if ([visited containsObject:identity]) {
        return NO;
    }
    [visited addObject:identity];

    if (FBFOContainsBlockedMarker(NSStringFromClass(object_getClass(object)))) {
        return YES;
    }

    if ([object isKindOfClass:NSArray.class] || [object isKindOfClass:NSSet.class]) {
        NSUInteger inspected = 0;
        for (id value in object) {
            if (inspected++ >= FBFOCollectionItemLimit) {
                break;
            }
            if (FBFOInspectObject(value, depth + 1, visited, inspectString)) {
                return YES;
            }
        }
        return NO;
    }

    if ([object isKindOfClass:NSDictionary.class]) {
        NSUInteger inspected = 0;
        for (id rawKey in object) {
            if (inspected++ >= FBFOCollectionItemLimit) {
                break;
            }
            id value = object[rawKey];
            NSString *key = [rawKey isKindOfClass:NSString.class] ? rawKey : nil;
            if (key != nil && FBFOIsRouteDictionaryKey(key)) {
                if (FBFOIsBlockedRouteValue(value)) {
                    return YES;
                }
                continue;
            }
            BOOL metadataValue = key != nil && FBFOIsMetadataDictionaryKey(key);
            if (key != nil && FBFOContainsBlockedMarker(key) && [value isKindOfClass:NSNumber.class]) {
                if ([value boolValue]) {
                    return YES;
                }
            }
            NSString *normalizedKey = key == nil ? nil : FBFONormalizedMarker(key);
            if ([normalizedKey containsString:@"tracking"] &&
                [value isKindOfClass:NSString.class]) {
                // Opaque tracking blobs can contain arbitrary post URLs/text.
                // They are not a trustworthy classification signal by themselves.
                continue;
            }
            if ([normalizedKey containsString:@"sponsored_data"] &&
                value != nil &&
                value != NSNull.null &&
                (![value respondsToSelector:@selector(count)] || [value count] > 0)) {
                return YES;
            }
            if (metadataValue && FBFOInspectObject(value, depth + 1, visited, YES)) {
                return YES;
            }
            if (![value isKindOfClass:NSString.class] &&
                ![value isKindOfClass:NSNumber.class] &&
                FBFOInspectObject(value, depth + 1, visited, NO)) {
                return YES;
            }
        }
        return NO;
    }

    static NSArray<NSString *> *booleanSelectors;
    static NSArray<NSString *> *metadataSelectors;
    static NSArray<NSString *> *nestedModelSelectors;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        booleanSelectors = @[
            @"isSponsored", @"isSponsoredStory", @"isSuggested", @"isSuggestedStory",
            @"isRecommendation", @"isRecommended", @"isReel", @"isReels",
            @"isReelsFeedUnit", @"isShortFormVideo", @"isShortVideo",
            @"isPeopleYouMayKnow", @"isAdvertisement", @"isAd",
        ];
        metadataSelectors = @[
            @"identifier", @"accessibilityIdentifier", @"bookmarkID", @"surfaceLinkID", @"itemId",
            @"typeAttribute", @"category", @"storyBucketType", @"initialTab",
            @"feedUnitType", @"storyType", @"graphqlType", @"graphQLType",
            @"__typename", @"typeName", @"analyticsModule", @"moduleName", @"surface",
            @"entryPoint", @"entrypoint", @"referralSource", @"source",
        ];
        nestedModelSelectors = @[
            @"model", @"wrappedModel", @"node", @"story", @"feedUnit", @"unit",
            @"edge", @"metadata", @"tracking", @"trackingData", @"trackingInfo",
            @"trackingString", @"attachment", @"attachments",
            @"menuItem", @"target", @"initialMediaConfig", @"configuration",
        ];
    });

    for (NSString *selectorName in booleanSelectors) {
        if (FBFOSafelyReadBoolean(object, selectorName)) {
            return YES;
        }
    }

    // Non-empty sponsoredData is the signal used by Facebook's own model layer.
    id sponsoredData = FBFOSafelyReadObject(object, @"sponsoredData");
    if (sponsoredData != nil && sponsoredData != NSNull.null) {
        if (![sponsoredData respondsToSelector:@selector(count)] || [sponsoredData count] > 0) {
            return YES;
        }
    }

    for (NSString *selectorName in metadataSelectors) {
        id value = FBFOSafelyReadObject(object, selectorName);
        if (FBFOInspectObject(value, depth + 1, visited, YES)) {
            return YES;
        }
    }

    static NSArray<NSString *> *routeSelectors;
    static dispatch_once_t routeOnceToken;
    dispatch_once(&routeOnceToken, ^{
        routeSelectors = @[
            @"URL", @"url", @"absoluteString", @"actionLink", @"deeplinkQueryFragment",
        ];
    });
    for (NSString *selectorName in routeSelectors) {
        id value = FBFOSafelyReadObject(object, selectorName);
        if (FBFOIsBlockedRouteValue(value)) {
            return YES;
        }
    }

    for (NSString *selectorName in nestedModelSelectors) {
        id value = FBFOSafelyReadObject(object, selectorName);
        if (FBFOInspectObject(value, depth + 1, visited, NO)) {
            return YES;
        }
    }
    return NO;
}

BOOL FBFOShouldRemoveObject(id object) {
    NSMutableSet<NSValue *> *visited = [NSMutableSet set];
    return FBFOInspectObject(object, 0, visited, YES);
}

BOOL FBFOIsBlockedTabItem(id object) {
    if ([object isKindOfClass:NSString.class] || [object isKindOfClass:NSNumber.class]) {
        if ([[object description] isEqualToString:@"2392950137"]) {
            return YES;
        }
    }
    id bookmarkID = FBFOSafelyReadObject(object, @"bookmarkID");
    if ([[bookmarkID description] isEqualToString:@"2392950137"]) {
        return YES;
    }
    return FBFOShouldRemoveObject(object);
}

NSArray *FBFOFilteredArray(NSArray *items) {
    if (![items isKindOfClass:NSArray.class] || items.count == 0) {
        return items;
    }

    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:items.count];
    for (id item in items) {
        if (!FBFOShouldRemoveObject(item)) {
            [filtered addObject:item];
        }
    }
    return filtered.count == items.count ? items : [filtered copy];
}

NSArray *FBFOFilteredTabArray(NSArray *items) {
    if (![items isKindOfClass:NSArray.class] || items.count == 0) {
        return items;
    }

    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:items.count];
    for (id item in items) {
        if (!FBFOIsBlockedTabItem(item)) {
            [filtered addObject:item];
        }
    }
    return filtered.count == items.count ? items : [filtered copy];
}
