#import "FollowingOnlyClassifier.h"

#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>

__attribute__((used, visibility("default")))
const char FBFOBuildTarget[] = "FollowingOnly 1.0.0; Facebook 536.0.0 (810658357); arm64";

extern void MSHookFunction(void *target, void *replacement, void **original);

static NSString *const FBFOTargetBundleIdentifier = @"com.facebook.Facebook";
static NSString *const FBFOTargetVersion = @"536.0.0";
static NSString *const FBFOTargetBuild = @"810658357";

static NSUInteger FBFOHookCount = 0;
static NSUInteger FBFOFilterLogCount = 0;

static void FBFOLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static void FBFOLog(NSString *format, ...) {
    va_list arguments;
    va_start(arguments, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:arguments];
    va_end(arguments);
    NSLog(@"[FollowingOnly] %@", message);
}

static BOOL FBFOConsumeFilterLogSlot(void) {
    @synchronized (NSProcessInfo.processInfo) {
        if (FBFOFilterLogCount >= 20) {
            return NO;
        }
        FBFOFilterLogCount += 1;
        return YES;
    }
}

static NSArray *FBFOFilterAndLog(NSArray *items, NSString *context) {
    if (![items isKindOfClass:NSArray.class]) {
        return items;
    }
    NSArray *filtered = FBFOFilteredArray(items);
    NSUInteger removed = items.count - filtered.count;
    if (removed > 0 && FBFOConsumeFilterLogSlot()) {
        FBFOLog(@"removed %lu item(s) from %@", (unsigned long)removed, context);
    }
    return filtered;
}

static id FBFOFilterTabCollectionAndLog(id items, NSString *context) {
    NSArray *source = nil;
    BOOL orderedSet = NO;
    if ([items isKindOfClass:NSArray.class]) {
        source = items;
    } else if ([items isKindOfClass:NSOrderedSet.class]) {
        source = [items array];
        orderedSet = YES;
    } else {
        return items;
    }

    NSArray *filtered = FBFOFilteredTabArray(source);
    NSUInteger removed = source.count - filtered.count;
    if (removed > 0 && FBFOConsumeFilterLogSlot()) {
        FBFOLog(@"removed %lu item(s) from %@", (unsigned long)removed, context);
    }
    if (removed == 0) {
        return items;
    }
    return orderedSet ? [NSOrderedSet orderedSetWithArray:filtered] : filtered;
}

static BOOL FBFOInstallInstanceHook(const char *className,
                                    const char *selectorName,
                                    IMP replacement,
                                    IMP *originalStorage) {
    if (originalStorage != NULL && *originalStorage != NULL) {
        return YES;
    }
    Class cls = objc_getClass(className);
    SEL selector = sel_registerName(selectorName);
    Method method = cls == Nil ? NULL : class_getInstanceMethod(cls, selector);
    if (method == NULL) {
        return NO;
    }
    IMP current = method_getImplementation(method);
    if (current == replacement) {
        return YES;
    }
    if (originalStorage != NULL) {
        *originalStorage = current;
    }
    method_setImplementation(method, replacement);
    FBFOHookCount += 1;
    return YES;
}

static BOOL FBFOInstallClassHook(const char *className,
                                 const char *selectorName,
                                 IMP replacement,
                                 IMP *originalStorage) {
    if (originalStorage != NULL && *originalStorage != NULL) {
        return YES;
    }
    Class cls = objc_getClass(className);
    Method method = cls == Nil ? NULL : class_getClassMethod(cls, sel_registerName(selectorName));
    if (method == NULL) {
        return NO;
    }
    IMP current = method_getImplementation(method);
    if (current == replacement) {
        return YES;
    }
    if (originalStorage != NULL) {
        *originalStorage = current;
    }
    method_setImplementation(method, replacement);
    FBFOHookCount += 1;
    return YES;
}

static BOOL FBFOReplaceVoidNoArgumentMethod(const char *className, const char *selectorName, IMP replacement) {
    Class cls = objc_getClass(className);
    Method method = cls == Nil ? NULL : class_getInstanceMethod(cls, sel_registerName(selectorName));
    if (method == NULL) {
        return NO;
    }
    if (method_getImplementation(method) != replacement) {
        method_setImplementation(method, replacement);
        FBFOHookCount += 1;
    }
    return YES;
}

static BOOL FBFOInstallLinkableHook(const char *symbolName,
                                    void *replacement,
                                    void **originalStorage) {
    if (*originalStorage != NULL) {
        return YES;
    }
    void *target = dlsym(RTLD_DEFAULT, symbolName);
    if (target == NULL) {
        return NO;
    }
    MSHookFunction(target, replacement, originalStorage);
    if (*originalStorage != NULL) {
        FBFOHookCount += 1;
        return YES;
    }
    return NO;
}

#pragma mark - Following feed

static NSString *FBFOMostRecentFeedStyle(void) {
    // Facebook 536's native Feeds surface uses this GraphQL enum value.
    return @"MOST_RECENT_FEED_DEFAULT";
}

static NSString *FBFOMostRecentFeedName(void) {
    return @"NewsFeedMostRecent";
}

static BOOL FBFOShouldRewriteFeedName(id feedName) {
    if (![feedName isKindOfClass:NSString.class]) {
        return NO;
    }
    static NSSet<NSString *> *homeFeedNames;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        homeFeedNames = [NSSet setWithArray:@[
            @"NewsFeed",
            @"NewsFeedTopStories",
            @"NewsFeedMostRecent",
            @"NewsFeedRecommendations",
        ]];
    });
    return [homeFeedNames containsObject:feedName];
}

static id FBFOQueryConfigurationFeedName(id queryConfiguration) {
    SEL selector = sel_registerName("feedName");
    if (![queryConfiguration respondsToSelector:selector]) {
        return nil;
    }
    @try {
        return ((id (*)(id, SEL))(void *)objc_msgSend)(queryConfiguration, selector);
    } @catch (__unused NSException *exception) {
        return nil;
    }
}

static BOOL FBFOShouldUseMostRecentFeed(id queryConfiguration) {
    id feedName = FBFOQueryConfigurationFeedName(queryConfiguration);
    return [feedName isEqual:FBFOMostRecentFeedName()];
}

typedef struct {
    BOOL field0;
    BOOL field1;
    BOOL field2;
    BOOL field3;
    __unsafe_unretained id object0;
    BOOL field4;
    __unsafe_unretained id object1;
} FBFOFriendlyFeedConfiguration;

typedef id (*FBFONewsFeedConfigurationInitIMP)(id, SEL, id, id, id, BOOL, id, NSInteger, BOOL, BOOL, NSInteger, FBFOFriendlyFeedConfiguration)
    __attribute__((ns_returns_retained));
static FBFONewsFeedConfigurationInitIMP FBFOOriginalNewsFeedConfigurationInit;
static id FBFOHookNewsFeedConfigurationInit(id self,
                                            SEL selector,
                                            id feedTitle,
                                            id feedStyle,
                                            id queryConfiguration,
                                            BOOL markStartupCompletedOnDisappear,
                                            id newsFeedViewStateAnnouncer,
                                            NSInteger composerPublishTargetType,
                                            BOOL shouldHideComposer,
                                            BOOL shouldHideCreationBarAndPublisherBar,
                                            NSInteger newsFeedNavigationStyle,
                                            FBFOFriendlyFeedConfiguration friendlyFeedConfiguration)
    __attribute__((ns_returns_retained)) {
    BOOL useMostRecentFeed = FBFOShouldUseMostRecentFeed(queryConfiguration);
    return FBFOOriginalNewsFeedConfigurationInit(
        self,
        selector,
        feedTitle,
        useMostRecentFeed ? FBFOMostRecentFeedStyle() : feedStyle,
        queryConfiguration,
        markStartupCompletedOnDisappear,
        newsFeedViewStateAnnouncer,
        composerPublishTargetType,
        shouldHideComposer,
        shouldHideCreationBarAndPublisherBar,
        newsFeedNavigationStyle,
        friendlyFeedConfiguration
    );
}

static id (*FBFOOriginalQueryConfiguration)(id, SEL, id, id);
static id FBFOHookQueryConfiguration(id self, SEL selector, id session, id feedName) {
    id effectiveFeedName = FBFOShouldRewriteFeedName(feedName) ? FBFOMostRecentFeedName() : feedName;
    return FBFOOriginalQueryConfiguration(self, selector, session, effectiveFeedName);
}

static id (*FBFOOriginalClassQueryConfiguration)(id, SEL, id, id);
static id FBFOHookClassQueryConfiguration(id self, SEL selector, id session, id feedName) {
    id effectiveFeedName = FBFOShouldRewriteFeedName(feedName) ? FBFOMostRecentFeedName() : feedName;
    return FBFOOriginalClassQueryConfiguration(self, selector, session, effectiveFeedName);
}

static id (*FBFOOriginalLinkableQueryConfiguration)(id, id, id);
static id FBFOHookLinkableQueryConfiguration(id self, id session, id feedName) {
    id effectiveFeedName = FBFOShouldRewriteFeedName(feedName) ? FBFOMostRecentFeedName() : feedName;
    return FBFOOriginalLinkableQueryConfiguration(self, session, effectiveFeedName);
}

#pragma mark - Feed filtering

static id (*FBFOOriginalLoadingState)(id, SEL, NSUInteger, id, id, id, NSUInteger, BOOL);
static id FBFOHookLoadingState(id self,
                               SEL selector,
                               NSUInteger loadEventType,
                               id loadID,
                               id edges,
                               id edgesToPreRender,
                               NSUInteger edgeUpdateEventType,
                               BOOL hasMoreContent) {
    id cleanEdges = [edges isKindOfClass:NSArray.class] ? FBFOFilterAndLog(edges, @"news feed edges") : edges;
    id cleanPreRender = [edgesToPreRender isKindOfClass:NSArray.class]
        ? FBFOFilterAndLog(edgesToPreRender, @"news feed pre-render")
        : edgesToPreRender;
    return FBFOOriginalLoadingState(
        self,
        selector,
        loadEventType,
        loadID,
        cleanEdges,
        cleanPreRender,
        edgeUpdateEventType,
        hasMoreContent
    );
}

static id (*FBFOOriginalNewsFeedRank)(id, SEL, id, id, id);
static id FBFOHookNewsFeedRank(id self, SEL selector, id models, id position, id productContext) {
    id ranked = FBFOOriginalNewsFeedRank(self, selector, models, position, productContext);
    return [ranked isKindOfClass:NSArray.class] ? FBFOFilterAndLog(ranked, @"news feed ranker") : ranked;
}

static id (*FBFOOriginalSponsoredRank)(id, SEL, id, id, id);
static id FBFOHookSponsoredRank(id self, SEL selector, id models, id position, id productContext) {
    id ranked = FBFOOriginalSponsoredRank(self, selector, models, position, productContext);
    return [ranked isKindOfClass:NSArray.class] ? FBFOFilterAndLog(ranked, @"sponsored ranker") : ranked;
}

typedef NSUInteger (*FBFOShortsValidatorIMP)(id, SEL, id, id);

static NSUInteger FBFOValidateShortsModel(id self,
                                          SEL selector,
                                          id model,
                                          id currentState,
                                          FBFOShortsValidatorIMP original) {
    // Facebook 536's validators use 0 for valid and 4 for invalid. They can be
    // called with ordinary feed models too, so preserve the original result
    // unless the model is positively classified as blocked content.
    if (FBFOShouldRemoveObject(model)) {
        return 4;
    }
    return original(self, selector, model, currentState);
}

static FBFOShortsValidatorIMP FBFOOriginalShowcaseValidator;
static NSUInteger FBFOHookShowcaseValidator(id self, SEL selector, id model, id currentState) {
    return FBFOValidateShortsModel(
        self, selector, model, currentState, FBFOOriginalShowcaseValidator
    );
}

static FBFOShortsValidatorIMP FBFOOriginalLimitValidator;
static NSUInteger FBFOHookLimitValidator(id self, SEL selector, id model, id currentState) {
    return FBFOValidateShortsModel(
        self, selector, model, currentState, FBFOOriginalLimitValidator
    );
}

static FBFOShortsValidatorIMP FBFOOriginalMultipleValidator;
static NSUInteger FBFOHookMultipleValidator(id self, SEL selector, id model, id currentState) {
    return FBFOValidateShortsModel(
        self, selector, model, currentState, FBFOOriginalMultipleValidator
    );
}

static FBFOShortsValidatorIMP FBFOOriginalHiddenValidator;
static NSUInteger FBFOHookHiddenValidator(id self, SEL selector, id model, id currentState) {
    return FBFOValidateShortsModel(
        self, selector, model, currentState, FBFOOriginalHiddenValidator
    );
}

#pragma mark - Reels navigation

static void (*FBFOOriginalSetTabItems)(id, SEL, id);
static void FBFOHookSetTabItems(id self, SEL selector, id items) {
    id cleanItems = FBFOFilterTabCollectionAndLog(items, @"main tab bar");
    FBFOOriginalSetTabItems(self, selector, cleanItems);
}

static void (*FBFOOriginalSetTabItemsAnimated)(id, SEL, id, BOOL);
static void FBFOHookSetTabItemsAnimated(id self, SEL selector, id items, BOOL animated) {
    id cleanItems = FBFOFilterTabCollectionAndLog(items, @"main tab bar");
    FBFOOriginalSetTabItemsAnimated(self, selector, cleanItems, animated);
}

static id (*FBFOOriginalTabItems)(id, SEL);
static id FBFOHookTabItems(id self, SEL selector) {
    id items = FBFOOriginalTabItems(self, selector);
    return FBFOFilterTabCollectionAndLog(items, @"main tab bar getter");
}

static void (*FBFOOriginalSetSubnavItems)(id, SEL, id);
static void FBFOHookSetSubnavItems(id self, SEL selector, id items) {
    id cleanItems = FBFOFilterTabCollectionAndLog(items, @"profile subnav");
    FBFOOriginalSetSubnavItems(self, selector, cleanItems);
}

static id (*FBFOOriginalSubnavItems)(id, SEL);
static id FBFOHookSubnavItems(id self, SEL selector) {
    id items = FBFOOriginalSubnavItems(self, selector);
    return FBFOFilterTabCollectionAndLog(items, @"profile subnav getter");
}

static NSInteger FBFOSafeFilteredIndex(NSArray *source,
                                       NSArray *filtered,
                                       NSInteger proposedIndex) {
    if (filtered.count == 0) {
        return 0;
    }
    if (proposedIndex < 0 || (NSUInteger)proposedIndex >= source.count) {
        return 0;
    }
    id proposedItem = source[(NSUInteger)proposedIndex];
    if (FBFOIsBlockedTabItem(proposedItem)) {
        return 0;
    }
    NSUInteger remappedIndex = [filtered indexOfObjectIdenticalTo:proposedItem];
    if (remappedIndex == NSNotFound) {
        remappedIndex = [filtered indexOfObject:proposedItem];
    }
    return remappedIndex == NSNotFound ? 0 : (NSInteger)remappedIndex;
}

static void (*FBFOOriginalLinkableSetSubnavItems)(id, id, NSInteger, BOOL);
static void FBFOHookLinkableSetSubnavItems(id self,
                                           id items,
                                           NSInteger proposedIndex,
                                           BOOL invokeAction) {
    if (![items isKindOfClass:NSArray.class]) {
        FBFOOriginalLinkableSetSubnavItems(self, items, proposedIndex, invokeAction);
        return;
    }
    NSArray *source = items;
    NSArray *filtered = FBFOFilteredTabArray(source);
    NSInteger selectedIndex = FBFOSafeFilteredIndex(source, filtered, proposedIndex);
    FBFOOriginalLinkableSetSubnavItems(self, filtered, selectedIndex, invokeAction);
}

static void (*FBFOOriginalSetSubnavSelectedIndex)(id, SEL, NSInteger);
static void FBFOHookSetSubnavSelectedIndex(id self, SEL selector, NSInteger proposedIndex) {
    id items = FBFOOriginalSubnavItems == NULL
        ? nil
        : FBFOOriginalSubnavItems(self, sel_registerName("items"));
    if (![items isKindOfClass:NSArray.class] || [items count] == 0) {
        FBFOOriginalSetSubnavSelectedIndex(self, selector, proposedIndex);
        return;
    }

    NSArray *source = items;
    NSArray *filtered = FBFOFilteredTabArray(source);
    if (filtered.count == 0) {
        FBFOOriginalSetSubnavSelectedIndex(self, selector, proposedIndex);
        return;
    }

    NSInteger selectedIndex = proposedIndex;
    if (filtered.count != source.count) {
        FBFOOriginalSetSubnavItems(self, sel_registerName("setItems:"), filtered);
        selectedIndex = FBFOSafeFilteredIndex(source, filtered, proposedIndex);
    } else if (proposedIndex < 0 || (NSUInteger)proposedIndex >= filtered.count) {
        selectedIndex = 0;
    }
    FBFOOriginalSetSubnavSelectedIndex(self, selector, selectedIndex);
}

static id FBFOAllowedTabSelection(id tabBar, id proposedItem) {
    if (!FBFOIsBlockedTabItem(proposedItem)) {
        return proposedItem;
    }
    id items = FBFOOriginalTabItems == NULL ? nil : FBFOOriginalTabItems(tabBar, sel_registerName("items"));
    NSArray *source = nil;
    if ([items isKindOfClass:NSArray.class]) {
        source = items;
    } else if ([items isKindOfClass:NSOrderedSet.class]) {
        source = [items array];
    }
    if (source != nil) {
        return FBFOFilteredTabArray(source).firstObject;
    }
    return nil;
}

static void (*FBFOOriginalSetSelectedTabItem)(id, SEL, id);
static void FBFOHookSetSelectedTabItem(id self, SEL selector, id item) {
    FBFOOriginalSetSelectedTabItem(self, selector, FBFOAllowedTabSelection(self, item));
}

static void (*FBFOOriginalSetSelectedTabItemInternal)(id, SEL, id, BOOL);
static void FBFOHookSetSelectedTabItemInternal(id self, SEL selector, id item, BOOL internalSource) {
    FBFOOriginalSetSelectedTabItemInternal(
        self, selector, FBFOAllowedTabSelection(self, item), internalSource
    );
}

static void (*FBFOOriginalSetSelectedTabItemInternalClear)(id, SEL, id, BOOL, BOOL);
static void FBFOHookSetSelectedTabItemInternalClear(id self,
                                                    SEL selector,
                                                    id item,
                                                    BOOL internalSource,
                                                    BOOL clearTabHighlight) {
    FBFOOriginalSetSelectedTabItemInternalClear(
        self,
        selector,
        FBFOAllowedTabSelection(self, item),
        internalSource,
        clearTabHighlight
    );
}

static id (*FBFOOriginalVideoHomeMenuItem)(id, SEL);
static id FBFOHideVideoHomeMenuItemIfNeeded(id self, id menuItem) {
    static __thread BOOL isHidingVideoHomeTab = NO;
    if (!FBFOIsBlockedTabItem(menuItem)) {
        return menuItem;
    }

    SEL hideSelector = sel_registerName("hideTab:");
    if (!isHidingVideoHomeTab) {
        isHidingVideoHomeTab = YES;
        void (*linkableHideTab)(id, id) =
            (void (*)(id, id))dlsym(RTLD_DEFAULT, "-<FBAppSectionManager hideTab:>");
        if (linkableHideTab != NULL) {
            linkableHideTab(self, menuItem);
        } else if ([self respondsToSelector:hideSelector]) {
            ((void (*)(id, SEL, id))(void *)objc_msgSend)(self, hideSelector, menuItem);
        }
        isHidingVideoHomeTab = NO;
    }
    return nil;
}

static id FBFOHookVideoHomeMenuItem(id self, SEL selector) {
    return FBFOHideVideoHomeMenuItemIfNeeded(self, FBFOOriginalVideoHomeMenuItem(self, selector));
}

static id (*FBFOOriginalLinkableVideoHomeMenuItem)(id);
static id FBFOHookLinkableVideoHomeMenuItem(id self) {
    id menuItem = FBFOOriginalLinkableVideoHomeMenuItem(self);
    return FBFOHideVideoHomeMenuItemIfNeeded(self, menuItem);
}

static id (*FBFOOriginalAppSectionTabs)(id, SEL);
static id FBFOHookAppSectionTabs(id self, SEL selector) {
    id tabs = FBFOOriginalAppSectionTabs(self, selector);
    return FBFOFilterTabCollectionAndLog(tabs, @"app section tabs");
}

static id (*FBFOOriginalAppSectionTabsAndSubnav)(id, SEL);
static id FBFOHookAppSectionTabsAndSubnav(id self, SEL selector) {
    id tabs = FBFOOriginalAppSectionTabsAndSubnav(self, selector);
    return FBFOFilterTabCollectionAndLog(tabs, @"app section tabs and subnav");
}

static id (*FBFOOriginalMenuItemForBookmarkID)(id, SEL, id);
static id FBFOHookMenuItemForBookmarkID(id self, SEL selector, id bookmarkID) {
    if (FBFOIsBlockedTabItem(bookmarkID)) {
        return nil;
    }
    id menuItem = FBFOOriginalMenuItemForBookmarkID(self, selector, bookmarkID);
    return FBFOIsBlockedTabItem(menuItem) ? nil : menuItem;
}

static void (*FBFOOriginalHandleIntent)(id, SEL, id);
static void FBFOHookHandleIntent(id self, SEL selector, id intent) {
    id target = nil;
    SEL targetSelector = sel_registerName("target");
    if ([intent respondsToSelector:targetSelector]) {
        @try {
            target = ((id (*)(id, SEL))(void *)objc_msgSend)(intent, targetSelector);
        } @catch (__unused NSException *exception) {
            target = nil;
        }
    }
    if (FBFOShouldRemoveObject(intent) || FBFOShouldRemoveObject(target)) {
        id blockedObject = target ?: intent;
        FBFOLog(@"blocked a Reels route (%@)", NSStringFromClass(object_getClass(blockedObject)));
        return;
    }
    FBFOOriginalHandleIntent(self, selector, intent);
}

static id (*FBFOOriginalVideoURL)(id, SEL, id, id, id);
static id FBFOHookVideoURL(id self, SEL selector, id baseURL, id loggingObject, id session) {
    if (FBFOShouldRemoveObject(baseURL)) {
        return nil;
    }
    id result = FBFOOriginalVideoURL(self, selector, baseURL, loggingObject, session);
    return FBFOShouldRemoveObject(result) ? nil : result;
}

static id (*FBFOOriginalOverrideVideoURL)(id, SEL, id, id, id, id);
static id FBFOHookOverrideVideoURL(id self,
                                   SEL selector,
                                   id URL,
                                   id session,
                                   id destination,
                                   id eligibility) {
    if (FBFOShouldRemoveObject(URL) || FBFOShouldRemoveObject(destination)) {
        return nil;
    }
    id result = FBFOOriginalOverrideVideoURL(self, selector, URL, session, destination, eligibility);
    return FBFOShouldRemoveObject(result) ? nil : result;
}

static BOOL (*FBFOOriginalEligiblePostURL)(id, SEL, id);
static BOOL FBFOHookEligiblePostURL(id self, SEL selector, id URL) {
    return !FBFOShouldRemoveObject(URL) && FBFOOriginalEligiblePostURL(self, selector, URL);
}

static void FBFONoop(__unused id self, __unused SEL selector) {
}

#pragma mark - Installation

static void FBFOInstallHooks(BOOL includeLinkableHooks) {
    @synchronized (NSProcessInfo.processInfo) {
        NSUInteger before = FBFOHookCount;

        FBFOInstallInstanceHook(
            "FBNewsFeedViewControllerConfiguration",
            "initWithFeedTitle:feedStyle:queryConfiguration:markStartupCompletedOnDisappear:newsFeedViewStateAnnouncer:composerPublishTargetType:shouldHideComposer:shouldHideCreationBarAndPublisherBar:newsFeedNavigationStyle:friendlyFeedConfiguration:",
            (IMP)FBFOHookNewsFeedConfigurationInit,
            (IMP *)&FBFOOriginalNewsFeedConfigurationInit
        );
        if (includeLinkableHooks) {
            BOOL installedLinkableQuery = FBFOInstallLinkableHook(
                "-<FBNewsFeedQueryCheckoutController queryConfigurationForSession:feedName:>",
                (void *)FBFOHookLinkableQueryConfiguration,
                (void **)&FBFOOriginalLinkableQueryConfiguration
            );
            if (!installedLinkableQuery) {
                FBFOInstallInstanceHook(
                    "FBNewsFeedQueryCheckoutController",
                    "queryConfigurationForSession:feedName:",
                    (IMP)FBFOHookQueryConfiguration,
                    (IMP *)&FBFOOriginalQueryConfiguration
                );
                FBFOInstallClassHook(
                    "FBNewsFeedQueryCheckoutController",
                    "queryConfigurationForSession:feedName:",
                    (IMP)FBFOHookClassQueryConfiguration,
                    (IMP *)&FBFOOriginalClassQueryConfiguration
                );
            }
        }

        FBFOInstallInstanceHook(
            "FBNewsFeedPaginableList",
            "_getLoadingStateFromLoadEventType:withLoadID:edges:edgesToPreRender:edgeUpdateEventType:hasMoreContent:",
            (IMP)FBFOHookLoadingState,
            (IMP *)&FBFOOriginalLoadingState
        );
        FBFOInstallInstanceHook(
            "FBNewsFeedRanker",
            "rankModels:forPosition:productContext:",
            (IMP)FBFOHookNewsFeedRank,
            (IMP *)&FBFOOriginalNewsFeedRank
        );
        FBFOInstallInstanceHook(
            "FBNewsFeedSponsoredRanker",
            "rankModels:forPosition:productContext:",
            (IMP)FBFOHookSponsoredRank,
            (IMP *)&FBFOOriginalSponsoredRank
        );

        FBFOInstallInstanceHook(
            "FBShortsShowcaseFeedUnitValidator",
            "validateModel:forCurrentState:",
            (IMP)FBFOHookShowcaseValidator,
            (IMP *)&FBFOOriginalShowcaseValidator
        );
        FBFOInstallInstanceHook(
            "FBShortsFeedUnitLimitValidator",
            "validateModel:forCurrentState:",
            (IMP)FBFOHookLimitValidator,
            (IMP *)&FBFOOriginalLimitValidator
        );
        FBFOInstallInstanceHook(
            "FBShortsMultipleFeedUnitValidator",
            "validateModel:forCurrentState:",
            (IMP)FBFOHookMultipleValidator,
            (IMP *)&FBFOOriginalMultipleValidator
        );
        FBFOInstallInstanceHook(
            "FBShortsIFUCSRHiddenValidator",
            "validateModel:forCurrentState:",
            (IMP)FBFOHookHiddenValidator,
            (IMP *)&FBFOOriginalHiddenValidator
        );

        FBFOInstallInstanceHook(
            "FBTabBar", "setItems:", (IMP)FBFOHookSetTabItems, (IMP *)&FBFOOriginalSetTabItems
        );
        FBFOInstallInstanceHook(
            "FBTabBar",
            "setItems:animated:",
            (IMP)FBFOHookSetTabItemsAnimated,
            (IMP *)&FBFOOriginalSetTabItemsAnimated
        );
        FBFOInstallInstanceHook(
            "FBTabBar", "items", (IMP)FBFOHookTabItems, (IMP *)&FBFOOriginalTabItems
        );
        FBFOInstallInstanceHook(
            "FBNavigationItemSubnavController",
            "setItems:",
            (IMP)FBFOHookSetSubnavItems,
            (IMP *)&FBFOOriginalSetSubnavItems
        );
        FBFOInstallInstanceHook(
            "FBNavigationItemSubnavController",
            "items",
            (IMP)FBFOHookSubnavItems,
            (IMP *)&FBFOOriginalSubnavItems
        );
        FBFOInstallInstanceHook(
            "FBNavigationItemSubnavController",
            "setSelectedIndex:",
            (IMP)FBFOHookSetSubnavSelectedIndex,
            (IMP *)&FBFOOriginalSetSubnavSelectedIndex
        );
        if (includeLinkableHooks) {
            FBFOInstallLinkableHook(
                "-<FBNavigationItemSubnavController setItems:newSelectedIndex:invokeAction:>",
                (void *)FBFOHookLinkableSetSubnavItems,
                (void **)&FBFOOriginalLinkableSetSubnavItems
            );
        }
        FBFOInstallInstanceHook(
            "FBTabBar",
            "setSelectedItem:",
            (IMP)FBFOHookSetSelectedTabItem,
            (IMP *)&FBFOOriginalSetSelectedTabItem
        );
        FBFOInstallInstanceHook(
            "FBTabBar",
            "setSelectedItem:fromInternalSource:",
            (IMP)FBFOHookSetSelectedTabItemInternal,
            (IMP *)&FBFOOriginalSetSelectedTabItemInternal
        );
        FBFOInstallInstanceHook(
            "FBTabBar",
            "setSelectedItem:fromInternalSource:clearTabHighlight:",
            (IMP)FBFOHookSetSelectedTabItemInternalClear,
            (IMP *)&FBFOOriginalSetSelectedTabItemInternalClear
        );

        if (includeLinkableHooks) {
            BOOL installedLinkableVideoHome = FBFOInstallLinkableHook(
                "-<FBAppSectionManager videoHomeMenuItem>",
                (void *)FBFOHookLinkableVideoHomeMenuItem,
                (void **)&FBFOOriginalLinkableVideoHomeMenuItem
            );
            if (!installedLinkableVideoHome) {
                FBFOInstallInstanceHook(
                    "FBAppSectionManager",
                    "videoHomeMenuItem",
                    (IMP)FBFOHookVideoHomeMenuItem,
                    (IMP *)&FBFOOriginalVideoHomeMenuItem
                );
            }
        }
        FBFOInstallInstanceHook(
            "FBAppSectionManager",
            "tabs",
            (IMP)FBFOHookAppSectionTabs,
            (IMP *)&FBFOOriginalAppSectionTabs
        );
        FBFOInstallInstanceHook(
            "FBAppSectionManager",
            "tabsAndSubnavItems",
            (IMP)FBFOHookAppSectionTabsAndSubnav,
            (IMP *)&FBFOOriginalAppSectionTabsAndSubnav
        );
        FBFOInstallInstanceHook(
            "FBAppSectionManager",
            "menuItemForAppSectionWithBookmarkID:",
            (IMP)FBFOHookMenuItemForBookmarkID,
            (IMP *)&FBFOOriginalMenuItemForBookmarkID
        );
        FBFOInstallInstanceHook(
            "FBRootIntentHandler",
            "handleIntent:",
            (IMP)FBFOHookHandleIntent,
            (IMP *)&FBFOOriginalHandleIntent
        );
        FBFOInstallClassHook(
            "FBVideoHomeURLHandler",
            "urlWithBaseUrl:loggingObject:session:",
            (IMP)FBFOHookVideoURL,
            (IMP *)&FBFOOriginalVideoURL
        );
        FBFOInstallClassHook(
            "FBVideoHomeURLHandler",
            "overrideURLIfNecessaryWithURL:session:destination:videoHomeDeeplinkEligibility:",
            (IMP)FBFOHookOverrideVideoURL,
            (IMP *)&FBFOOriginalOverrideVideoURL
        );
        FBFOInstallClassHook(
            "FBVideoHomeURLHandler",
            "isEligiblePostURL:",
            (IMP)FBFOHookEligiblePostURL,
            (IMP *)&FBFOOriginalEligiblePostURL
        );

        const char *refreshSelectors[] = {
            "_buildTabSwitchTrigger",
            "_buildBackgroundAppTrigger",
            "_buildTabExitTrigger",
            "_buildTabReselectTrigger",
            "_buildPrefetchRefreshTrigger",
            "_buildIFUSwipeToTabTrigger",
            "_buildNewsFeedPTRTrigger",
            "_buildVDDExitTrigger",
            "_buildForYouReselectTrigger",
        };
        for (NSUInteger index = 0; index < sizeof(refreshSelectors) / sizeof(refreshSelectors[0]); index++) {
            FBFOReplaceVoidNoArgumentMethod(
                "FBVideoHomeReelsTabAutoRefresher", refreshSelectors[index], (IMP)FBFONoop
            );
        }

        if (FBFOHookCount != before) {
            FBFOLog(@"installed %lu runtime hook(s)", (unsigned long)FBFOHookCount);
        }
    }
}

__attribute__((constructor))
static void FBFOInitialize(void) {
    @autoreleasepool {
        NSBundle *bundle = NSBundle.mainBundle;
        NSString *bundleIdentifier = bundle.bundleIdentifier;
        NSString *version = [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        NSString *build = [bundle objectForInfoDictionaryKey:@"CFBundleVersion"];

        if (![bundleIdentifier isEqualToString:FBFOTargetBundleIdentifier]) {
            return;
        }
        if (![version isEqualToString:FBFOTargetVersion] || ![build isEqualToString:FBFOTargetBuild]) {
            FBFOLog(@"disabled: unsupported Facebook %@ (%@); expected %@ (%@)",
                    version ?: @"?",
                    build ?: @"?",
                    FBFOTargetVersion,
                    FBFOTargetBuild);
            return;
        }

        static id bundleLoadObserver;
        bundleLoadObserver = [NSNotificationCenter.defaultCenter
            addObserverForName:NSBundleDidLoadNotification
                        object:nil
                         queue:nil
                    usingBlock:^(__unused NSNotification *notification) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            FBFOInstallHooks(YES);
                        });
                    }];
        (void)bundleLoadObserver;

        // CydiaSubstrate is a direct dylib dependency, so ElleKit is initialized before
        // this constructor and both Objective-C and FBLinkable hooks can be installed
        // before UIApplicationMain creates the first tab/feed model.
        FBFOInstallHooks(YES);
        dispatch_async(dispatch_get_main_queue(), ^{
            FBFOInstallHooks(YES);
        });
    }
}
