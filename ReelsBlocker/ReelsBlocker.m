#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <stdint.h>
#import <string.h>

#if !defined(RB_TEST)
#import <UIKit/UIKit.h>
#endif

static NSString *const RBFacebookVersion = @"536.0.0";
static NSString *const RBFacebookBuild = @"810658357";
static NSString *const RBFacebookBundleID = @"com.facebook.Facebook";
static NSString *const RBVideoHomeBookmarkID = @"2392950137";

static id RBObjectValue(id object, const char *selectorName) {
    if (object == nil) {
        return nil;
    }

    SEL selector = sel_registerName(selectorName);
    if (![object respondsToSelector:selector]) {
        return nil;
    }

    Method method = class_getInstanceMethod(object_getClass(object), selector);
    if (method == NULL) {
        return nil;
    }

    char returnType[8] = {0};
    method_getReturnType(method, returnType, sizeof(returnType));
    if (returnType[0] != '@' && returnType[0] != '#') {
        return nil;
    }

    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

static NSString *RBStringValue(id value) {
    if ([value isKindOfClass:NSString.class]) {
        return value;
    }
    if ([value isKindOfClass:NSNumber.class]) {
        return [value stringValue];
    }
    return nil;
}

static BOOL RBIsReelsIdentifier(id value) {
    NSString *string = RBStringValue(value);
    if (string.length == 0) {
        return NO;
    }

    NSString *normalized = [[string stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet] uppercaseString];
    static NSSet<NSString *> *identifiers;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        identifiers = [NSSet setWithArray:@[
            @"REEL",
            @"REELS",
            @"SHORTS",
            @"REELS_TAB",
            @"REELS_TAB_SOCIAL_TAB",
            @"PROFILE_REELS_TAB",
            @"PROFILE_UNIFIED_REELS_TAB",
            @"REELS_TAB_ON_PROFILE",
            @"FB_SHORTS_PROFILE_REELS_TAB",
            @"FB_REELS",
            @"FB_SHORTS",
            @"FB_SHORTS_TAB",
        ]];
    });
    return [identifiers containsObject:normalized];
}

static BOOL RBIsFacebookHost(NSString *host) {
    NSString *normalized = host.lowercaseString;
    return [normalized isEqualToString:@"facebook.com"] ||
           [normalized hasSuffix:@".facebook.com"];
}

static BOOL RBQueryItemsContainReels(NSArray<NSURLQueryItem *> *queryItems) {
    static NSSet<NSString *> *allowedKeys;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        allowedKeys = [NSSet setWithArray:@[
            @"content_type", @"destination", @"initial_tab",
            @"render_location", @"source", @"surface", @"tab",
        ]];
    });

    for (NSURLQueryItem *item in queryItems) {
        if ([allowedKeys containsObject:item.name.lowercaseString] &&
            RBIsReelsIdentifier(item.value)) {
            return YES;
        }
    }
    return NO;
}

static BOOL RBIsReelsQueryFragment(id value) {
    if (![value isKindOfClass:NSString.class] || [value length] == 0) {
        return NO;
    }
    if (RBIsReelsIdentifier(value)) {
        return YES;
    }

    NSString *urlString = [@"fb://placeholder?" stringByAppendingString:value];
    NSURLComponents *components = [NSURLComponents componentsWithString:urlString];
    return RBQueryItemsContainReels(components.queryItems ?: @[]);
}

static NSURL *RBURLValue(id value) {
    if ([value isKindOfClass:NSURL.class]) {
        return value;
    }
    if ([value isKindOfClass:NSString.class]) {
        return [NSURL URLWithString:value];
    }
    return nil;
}

static BOOL RBIsStrictReelsRoute(id value) {
    NSURL *url = RBURLValue(value);
    if (url == nil) {
        return NO;
    }

    NSString *scheme = url.scheme.lowercaseString;
    NSString *host = url.host.lowercaseString;
    if ([scheme isEqualToString:@"fb"] &&
        ([@[@"reel", @"reels", @"shorts", @"shorts_aggregation_profile"] containsObject:host])) {
        return YES;
    }

    NSArray<NSString *> *components = [url.pathComponents filteredArrayUsingPredicate:
        [NSPredicate predicateWithBlock:^BOOL(NSString *component, NSDictionary *bindings) {
            (void)bindings;
            return ![component isEqualToString:@"/"] && component.length > 0;
        }]];
    if (([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) &&
        RBIsFacebookHost(host)) {
        NSString *first = components.firstObject.lowercaseString;
        if ([@[@"reel", @"reels", @"shorts"] containsObject:first]) {
            return YES;
        }
        if (components.count >= 2 &&
            [first isEqualToString:@"share"] &&
            [components[1].lowercaseString isEqualToString:@"r"]) {
            return YES;
        }
    }
    return NO;
}

static BOOL RBIsReelsURL(id value) {
    NSURL *url = nil;
    if ([value isKindOfClass:NSURL.class]) {
        url = value;
    } else if ([value isKindOfClass:NSString.class]) {
        if (RBIsReelsIdentifier(value)) {
            return YES;
        }
        url = [NSURL URLWithString:value];
    }
    if (url == nil) {
        return NO;
    }
    if (RBIsStrictReelsRoute(url)) {
        return YES;
    }

    NSString *scheme = url.scheme.lowercaseString;
    NSString *host = url.host.lowercaseString;
    BOOL ownedURL = [scheme isEqualToString:@"fb"] ||
                    (([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) &&
                     RBIsFacebookHost(host));
    if (!ownedURL) {
        return NO;
    }

    NSArray<NSString *> *components = [url.pathComponents filteredArrayUsingPredicate:
        [NSPredicate predicateWithBlock:^BOOL(NSString *component, NSDictionary *bindings) {
            (void)bindings;
            return ![component isEqualToString:@"/"] && component.length > 0;
        }]];
    NSString *first = components.firstObject.lowercaseString;
    BOOL videoRoute = ([scheme isEqualToString:@"fb"] &&
                       [@[@"video", @"videos", @"watch"] containsObject:host]) ||
                      (([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) &&
                       RBIsFacebookHost(host) &&
                       ([@[@"video", @"videos", @"watch"] containsObject:first] ||
                        (components.count >= 2 && [first isEqualToString:@"share"] &&
                         [components[1].lowercaseString isEqualToString:@"v"])));
    if (videoRoute) {
        return NO;
    }
    NSURLComponents *urlComponents = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    return RBQueryItemsContainReels(urlComponents.queryItems ?: @[]);
}

static BOOL RBUnifiedConfigSlotsContainReels(const uint8_t *configBytes) {
    uintptr_t urlBits = 0;
    uintptr_t targetTypeBits = 0;
    memcpy(&urlBits, configBytes + 48, sizeof(urlBits));
    memcpy(&targetTypeBits, configBytes + 408, sizeof(targetTypeBits));

    __unsafe_unretained id targetURL = (__bridge id)(void *)urlBits;
    __unsafe_unretained id targetType = (__bridge id)(void *)targetTypeBits;
    BOOL validURLObject = [targetURL isKindOfClass:NSURL.class] ||
                          [targetURL isKindOfClass:NSString.class];
    BOOL validTypeObject = [targetType isKindOfClass:NSString.class] ||
                           [targetType isKindOfClass:NSNumber.class];
    return (validURLObject && RBIsStrictReelsRoute(targetURL)) ||
           (validTypeObject && RBIsReelsIdentifier(targetType));
}

static BOOL RBIsBlockedTargetClassName(NSString *className) {
    if (className.length == 0) {
        return NO;
    }

    NSString *simpleName = className.pathExtension.length > 0 ? className.pathExtension : className;
    static NSSet<NSString *> *classes;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        classes = [NSSet setWithArray:@[
            @"FBInspirationShortFormVideoACRPreviewIntentTarget",
            @"FBInspirationShortFormVideoCameraIntentTarget",
            @"FBInspirationShortFormVideoTemplatesPickerIntentTarget",
            @"FBShortsAIGCDeeplinkIntentTarget",
            @"FBShortsAggregationPageIntentTarget",
            @"FBShortsDVTPageIntentTarget",
            @"FBShortsInspirationHubIntentTarget",
            @"FBShortsInspirationPageIntentTarget",
            @"FBShortsLaunchCameraWithStickerIntentTarget",
            @"FBShortsTabUtilityListIntentTarget",
            @"_TtC32FBShortsAIGCDeeplinkIntentTarget32FBShortsAIGCDeeplinkIntentTarget",
        ]];
    });
    return [classes containsObject:className] || [classes containsObject:simpleName];
}

static BOOL RBIsMainReelsItem(id item) {
    id menuItem = RBObjectValue(item, "menuItem");
    NSArray *candidates = menuItem == nil ? @[item] : @[item, menuItem];
    for (id candidate in candidates) {
        for (NSString *selectorName in @[@"bookmarkID", @"bookmarkId", @"surfaceLinkID"]) {
            NSString *identifier = RBStringValue(RBObjectValue(candidate, selectorName.UTF8String));
            if ([identifier isEqualToString:RBVideoHomeBookmarkID]) {
                return YES;
            }
        }
        for (NSString *selectorName in @[@"identifier", @"accessibilityIdentifier", @"typeAttribute"]) {
            if (RBIsReelsIdentifier(RBObjectValue(candidate, selectorName.UTF8String))) {
                return YES;
            }
        }
        for (NSString *selectorName in @[@"URL", @"url"]) {
            if (RBIsReelsURL(RBObjectValue(candidate, selectorName.UTF8String))) {
                return YES;
            }
        }
    }
    return NO;
}

static BOOL RBIsProfileReelsItem(id item) {
    return RBIsReelsIdentifier(RBObjectValue(item, "itemId")) ||
           RBIsReelsIdentifier(RBObjectValue(item, "itemID"));
}

static NSArray *RBFilteredItems(NSArray *items, BOOL mainTab, NSUInteger *removedCount) {
    if (![items isKindOfClass:NSArray.class] || items.count == 0) {
        if (removedCount != NULL) {
            *removedCount = 0;
        }
        return items;
    }

    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:items.count];
    NSUInteger removed = 0;
    for (id item in items) {
        BOOL blocked = mainTab ? RBIsMainReelsItem(item) : RBIsProfileReelsItem(item);
        if (blocked) {
            removed++;
        } else {
            [filtered addObject:item];
        }
    }

    if (removed == 0 || filtered.count == 0) {
        removed = 0;
        filtered = nil;
    }
    if (removedCount != NULL) {
        *removedCount = removed;
    }
    return removed == 0 ? items : [filtered copy];
}

static NSInteger RBRemappedIndex(NSArray *source, NSArray *filtered, NSInteger oldIndex) {
    if (filtered.count == 0) {
        return 0;
    }
    if (oldIndex < 0 || (NSUInteger)oldIndex >= source.count) {
        return 0;
    }

    id selectedItem = source[(NSUInteger)oldIndex];
    NSUInteger newIndex = [filtered indexOfObjectIdenticalTo:selectedItem];
    return newIndex == NSNotFound ? 0 : (NSInteger)newIndex;
}

#if defined(RB_TEST)

@interface RBTestMenuItem : NSObject
@property(nonatomic, copy) NSString *bookmarkID;
@end
@implementation RBTestMenuItem
@end

@interface RBTestTabItem : NSObject
@property(nonatomic, strong) RBTestMenuItem *menuItem;
@property(nonatomic, copy) NSString *identifier;
@property(nonatomic, copy) NSString *itemId;
@end
@implementation RBTestTabItem
@end

int main(void) {
    @autoreleasepool {
        NSCAssert(RBIsReelsIdentifier(@"REELS"), @"exact Reels marker must be blocked");
        NSCAssert(RBIsReelsIdentifier(@"profile_reels_tab"), @"profile marker must be blocked");
        NSCAssert(!RBIsReelsIdentifier(@"my_reels_collection"), @"substrings must not be blocked");

        NSCAssert(RBIsReelsURL(@"fb://shorts?id=1"), @"Shorts URL must be blocked");
        NSCAssert(RBIsReelsURL(@"https://www.facebook.com/reel/123"), @"Facebook Reel URL must be blocked");
        NSCAssert(RBIsReelsURL(@"https://www.facebook.com/share/r/123"), @"shared Reel URL must be blocked");
        NSCAssert(!RBIsReelsURL(@"https://www.facebook.com/watch/123"), @"Watch must remain available");
        NSCAssert(!RBIsReelsURL(@"https://www.facebook.com/watch/123?source=FB_REELS"),
                  @"Reels-origin Watch URLs must remain available");
        NSCAssert(!RBIsReelsURL(@"https://example.com/reels"), @"external URLs must remain available");
        NSCAssert(!RBIsReelsURL(@"https://example.com/?tab=reels"), @"external queries must remain available");
        NSCAssert(!RBIsStrictReelsRoute(@"https://www.facebook.com/watch/123?source=FB_REELS"),
                  @"Reels-origin Watch URLs must remain available");
        NSCAssert(RBIsReelsQueryFragment(@"render_location=REELS_TAB"), @"Reels query must be blocked");
        NSCAssert(!RBIsReelsQueryFragment(@"source=watch"), @"Watch query must remain available");

        NSCAssert(RBIsBlockedTargetClassName(@"FBShortsDVTPageIntentTarget"), @"Shorts target must be blocked");
        NSCAssert(!RBIsBlockedTargetClassName(@"FBVideoHomeIntentTarget"), @"ordinary video target must remain");

        RBTestTabItem *home = [RBTestTabItem new];
        home.identifier = @"home";
        RBTestTabItem *reels = [RBTestTabItem new];
        reels.menuItem = [RBTestMenuItem new];
        reels.menuItem.bookmarkID = @"2392950137";
        RBTestTabItem *profile = [RBTestTabItem new];
        profile.itemId = @"REELS";

        NSUInteger removed = 0;
        NSArray *mainFiltered = RBFilteredItems(@[home, reels], YES, &removed);
        NSCAssert(removed == 1 && mainFiltered.count == 1 && mainFiltered.firstObject == home,
                  @"main Reels tab must be removed");
        NSArray *profileFiltered = RBFilteredItems(@[home, profile, reels], NO, &removed);
        NSCAssert(removed == 1 && profileFiltered.count == 2, @"profile Reels tab must be removed");
        NSCAssert(RBRemappedIndex(@[home, profile, reels], profileFiltered, 2) == 1,
                  @"surviving selection must be remapped");
        NSCAssert(RBRemappedIndex(@[home, profile, reels], profileFiltered, 1) == 0,
                  @"removed selection must fall back safely");

        uint8_t unifiedConfig[560] = {0};
        uintptr_t targetURL = (uintptr_t)(__bridge void *)@"fb://shorts?id=1";
        memcpy(unifiedConfig + 48, &targetURL, sizeof(targetURL));
        NSCAssert(RBUnifiedConfigSlotsContainReels(unifiedConfig),
                  @"unified-player Shorts URL must be blocked");
        memset(unifiedConfig, 0, sizeof(unifiedConfig));
        uintptr_t watchURL = (uintptr_t)(__bridge void *)
            @"https://www.facebook.com/watch/123?source=FB_REELS";
        memcpy(unifiedConfig + 48, &watchURL, sizeof(watchURL));
        NSCAssert(!RBUnifiedConfigSlotsContainReels(unifiedConfig),
                  @"unified-player Watch URL must remain available");
        uintptr_t targetType = (uintptr_t)(__bridge void *)@"REELS";
        memcpy(unifiedConfig + 408, &targetType, sizeof(targetType));
        NSCAssert(RBUnifiedConfigSlotsContainReels(unifiedConfig),
                  @"unified-player Reels target type must be blocked");
    }
    return 0;
}

#else

static void (*RBOriginalRootHandleIntent)(id, SEL, id);
static void (*RBOriginalTabSetItems)(id, SEL, NSArray *);
static void (*RBOriginalTabSetItemsAnimated)(id, SEL, NSArray *, BOOL);
static void (*RBOriginalSubnavSetItems)(id, SEL, NSArray *);
static void (*RBSetSubnavIndexSilently)(id, NSInteger, BOOL, BOOL);

static BOOL RBGetInteger(id object, const char *selectorName, NSInteger *value) {
    SEL selector = sel_registerName(selectorName);
    if (object == nil || ![object respondsToSelector:selector]) {
        return NO;
    }
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    const char *types = method == NULL ? NULL : method_getTypeEncoding(method);
    if (types == NULL || (types[0] != 'q' && types[0] != 'Q')) {
        return NO;
    }
    *value = ((NSInteger (*)(id, SEL))objc_msgSend)(object, selector);
    return YES;
}

static BOOL RBSetObject(id object, const char *selectorName, id value) {
    SEL selector = sel_registerName(selectorName);
    if (object == nil || ![object respondsToSelector:selector]) {
        return NO;
    }
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    const char *types = method == NULL ? NULL : method_getTypeEncoding(method);
    if (types == NULL || strcmp(types, "v24@0:8@16") != 0) {
        return NO;
    }
    ((void (*)(id, SEL, id))objc_msgSend)(object, selector, value);
    return YES;
}

static BOOL RBTargetIsBlocked(id target) {
    if (target == nil) {
        return NO;
    }

    NSString *className = NSStringFromClass(object_getClass(target));
    if (RBIsBlockedTargetClassName(className)) {
        return YES;
    }

    if ([className isEqualToString:@"FBVideoHomeUnifiedPlayerIntentTarget"]) {
        // ponytail: Read two pinned object slots; never copy this nontrivial 560-byte struct.
        Class targetClass = object_getClass(target);
        Ivar config = class_getInstanceVariable(targetClass, "_config");
        const char *type = config == NULL ? NULL : ivar_getTypeEncoding(config);
        static const char configPrefix[] = "{FBVideoHomeUnifiedPlayerIntentTargetConfig=";
        if (class_getInstanceSize(targetClass) == 576 &&
            config != NULL && ivar_getOffset(config) == 16 &&
            type != NULL && strncmp(type, configPrefix, sizeof(configPrefix) - 1) == 0 &&
            strstr(type, "\"targetURL\"@\"NSURL\"") != NULL &&
            strstr(type, "\"targetType\"@\"NSString\"") != NULL) {
            const uint8_t *objectBytes = (__bridge const void *)target;
            if (RBUnifiedConfigSlotsContainReels(objectBytes + 16)) {
                return YES;
            }
        }
    }

    for (NSString *selectorName in @[@"URL", @"url", @"actionLink"]) {
        id value = RBObjectValue(target, selectorName.UTF8String);
        if (RBIsReelsURL(value)) {
            return YES;
        }
        id nestedURL = RBObjectValue(value, "URL");
        if (nestedURL != value && RBIsReelsURL(nestedURL)) {
            return YES;
        }
    }
    if (RBIsReelsQueryFragment(RBObjectValue(target, "deeplinkQueryFragment"))) {
        return YES;
    }

    if ([className hasPrefix:@"FBProfile"]) {
        if (RBIsReelsIdentifier(RBObjectValue(target, "initialTab"))) {
            return YES;
        }
        id configuration = RBObjectValue(target, "configuration");
        if (RBIsReelsIdentifier(RBObjectValue(configuration, "initialTab"))) {
            return YES;
        }
    }
    return NO;
}

static void RBRootHandleIntent(id self, SEL selector, id intent) {
    id target = RBObjectValue(intent, "target");
    if (!RBTargetIsBlocked(target)) {
        RBOriginalRootHandleIntent(self, selector, intent);
    }
}

static void RBScheduleTabCleanup(id tabBar) {
    if (RBOriginalTabSetItems == NULL) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        NSArray *currentItems = RBObjectValue(tabBar, "items");
        NSUInteger removed = 0;
        NSArray *filtered = RBFilteredItems(currentItems, YES, &removed);
        if (removed == 0) {
            return;
        }

        id selectedItem = RBObjectValue(tabBar, "selectedItem");
        if (RBIsMainReelsItem(selectedItem) &&
            !RBSetObject(tabBar, "setSelectedItem:", filtered.firstObject)) {
            return;
        }
        RBOriginalTabSetItems(tabBar, sel_registerName("setItems:"), filtered);
    });
}

static void RBTabSetItems(id self, SEL selector, NSArray *items) {
    RBOriginalTabSetItems(self, selector, items);
    RBScheduleTabCleanup(self);
}

static void RBTabSetItemsAnimated(id self, SEL selector, NSArray *items, BOOL animated) {
    RBOriginalTabSetItemsAnimated(self, selector, items, animated);
    RBScheduleTabCleanup(self);
}

static void RBScheduleSubnavCleanup(id controller) {
    if (RBOriginalSubnavSetItems == NULL || RBSetSubnavIndexSilently == NULL) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        NSArray *currentItems = RBObjectValue(controller, "items");
        NSUInteger removed = 0;
        NSArray *filtered = RBFilteredItems(currentItems, NO, &removed);
        if (removed == 0) {
            return;
        }

        NSInteger oldIndex = 0;
        if (!RBGetInteger(controller, "selectedIndex", &oldIndex)) {
            return;
        }
        NSInteger newIndex = RBRemappedIndex(currentItems, filtered, oldIndex);
        if (newIndex != oldIndex) {
            RBSetSubnavIndexSilently(controller, 0, NO, NO);
        }
        RBOriginalSubnavSetItems(controller, sel_registerName("setItems:"), filtered);
        if (newIndex != 0) {
            RBSetSubnavIndexSilently(controller, newIndex, NO, NO);
        }
    });
}

static void RBSubnavSetItems(id self, SEL selector, NSArray *items) {
    RBOriginalSubnavSetItems(self, selector, items);
    RBScheduleSubnavCleanup(self);
}

static BOOL RBHookInstanceMethod(const char *className,
                                 const char *selectorName,
                                 const char *expectedTypes,
                                 IMP replacement,
                                 IMP *original) {
    Class cls = objc_getClass(className);
    SEL selector = sel_registerName(selectorName);
    Method method = cls == Nil ? NULL : class_getInstanceMethod(cls, selector);
    const char *types = method == NULL ? NULL : method_getTypeEncoding(method);
    if (types == NULL || strcmp(types, expectedTypes) != 0) {
        return NO;
    }

    IMP current = method_getImplementation(method);
    if (current == NULL || current == replacement) {
        return NO;
    }
    *original = current;
    method_setImplementation(method, replacement);
    return YES;
}

static void RBCleanExistingTabBars(void) {
    Class tabBarClass = objc_getClass("FBTabBar");
    if (tabBarClass == Nil) {
        return;
    }

    NSMutableArray<UIView *> *views = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class]) {
            [views addObjectsFromArray:((UIWindowScene *)scene).windows];
        }
    }
    for (NSUInteger index = 0; index < views.count && index < 4096; index++) {
        UIView *view = views[index];
        if ([view isKindOfClass:tabBarClass]) {
            RBScheduleTabCleanup(view);
        }
        [views addObjectsFromArray:view.subviews];
    }
}

static void RBSeedGlowPreferences(void) {
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.dvntm.glow"];
    for (NSString *key in @[@"noAds", @"noPYMK", @"noRecs", @"noReels", @"noStoryPYMK"]) {
        [defaults setBool:YES forKey:key];
    }
}

static BOOL RBIsSupportedFacebook(void) {
    NSDictionary<NSString *, id> *info = NSBundle.mainBundle.infoDictionary;
    return [NSBundle.mainBundle.bundleIdentifier isEqualToString:RBFacebookBundleID] &&
           [info[@"CFBundleShortVersionString"] isEqualToString:RBFacebookVersion] &&
           [info[@"CFBundleVersion"] isEqualToString:RBFacebookBuild];
}

static void RBInstall(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (!RBIsSupportedFacebook()) {
            return;
        }

        RBHookInstanceMethod("FBRootIntentHandler", "handleIntent:", "v24@0:8@16",
                             (IMP)RBRootHandleIntent, (IMP *)&RBOriginalRootHandleIntent);
        RBHookInstanceMethod("FBTabBar", "setItems:", "v24@0:8@16",
                             (IMP)RBTabSetItems, (IMP *)&RBOriginalTabSetItems);
        RBHookInstanceMethod("FBTabBar", "setItems:animated:", "v28@0:8@16B24",
                             (IMP)RBTabSetItemsAnimated, (IMP *)&RBOriginalTabSetItemsAnimated);
        RBSetSubnavIndexSilently = dlsym(
            RTLD_DEFAULT,
            "-<FBNavigationItemSubnavController setSelectedIndex:reportAnalytics:invokeAction:>"
        );
        if (RBSetSubnavIndexSilently != NULL) {
            RBHookInstanceMethod("FBNavigationItemSubnavController", "setItems:", "v24@0:8@16",
                                 (IMP)RBSubnavSetItems, (IMP *)&RBOriginalSubnavSetItems);
        }
        RBCleanExistingTabBars();
    });
}

__attribute__((constructor))
static void RBInitialize(void) {
    @autoreleasepool {
        // ponytail: Seed proven Glow keys only; keep every private Facebook mutation delayed.
        if (RBIsSupportedFacebook()) {
            RBSeedGlowPreferences();
        }
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        @autoreleasepool {
            RBInstall();
        }
    });
}

#endif
