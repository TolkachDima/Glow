#import <Foundation/Foundation.h>
#import <dlfcn.h>

static NSString *const FBFOFacebookVersion = @"536.0.0";
static NSString *const FBFOFacebookBuild = @"810658357";
static NSString *const FBFOMostRecentFeed = @"NewsFeedMostRecent";

static BOOL FBFOIsSupportedBuild(NSString *version, NSString *build) {
    return [version isEqualToString:FBFOFacebookVersion] &&
           [build isEqualToString:FBFOFacebookBuild];
}

static NSDictionary<NSString *, NSNumber *> *FBFOGlowPreferences(void) {
    return @{
        @"noAds": @YES,
        @"noPYMK": @YES,
        @"noRecs": @YES,
        @"noReels": @YES,
        @"noStoryPYMK": @YES,
    };
}

static NSString *FBFOReplacementMainFeedName(void) {
    return FBFOMostRecentFeed;
}

#if defined(FBFO_TEST)

int main(void) {
    @autoreleasepool {
        NSCAssert(FBFOIsSupportedBuild(@"536.0.0", @"810658357"), @"target build must load");
        NSCAssert(!FBFOIsSupportedBuild(@"536.0.1", @"810658357"), @"other versions must fail closed");
        NSCAssert(!FBFOIsSupportedBuild(@"536.0.0", @"0"), @"other builds must fail closed");
        NSCAssert([FBFOReplacementMainFeedName() isEqualToString:@"NewsFeedMostRecent"], @"wrong feed");

        NSDictionary<NSString *, NSNumber *> *preferences = FBFOGlowPreferences();
        NSCAssert(preferences.count == 5, @"unexpected Glow defaults");
        for (NSNumber *enabled in preferences.allValues) {
            NSCAssert(enabled.boolValue, @"every removal preference must be enabled");
        }
    }
    return 0;
}

#else

extern void MSHookFunction(void *symbol, void *replacement, void **original);

static void FBFOSeedGlowPreferences(void) {
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.dvntm.glow"];
    [FBFOGlowPreferences() enumerateKeysAndObjectsUsingBlock:^(NSString *key, NSNumber *enabled, BOOL *stop) {
        (void)stop;
        [defaults setBool:enabled.boolValue forKey:key];
    }];
    [defaults synchronize];
}

__attribute__((constructor))
static void FBFOInitialize(void) {
    @autoreleasepool {
        NSDictionary<NSString *, id> *info = NSBundle.mainBundle.infoDictionary;
        if (!FBFOIsSupportedBuild(info[@"CFBundleShortVersionString"], info[@"CFBundleVersion"])) {
            return;
        }

        FBFOSeedGlowPreferences();

        void *target = dlsym(RTLD_DEFAULT, "FBNewsFeedMainFeedName");
        if (target != NULL) {
            MSHookFunction(target, (void *)&FBFOReplacementMainFeedName, NULL);
        }
    }
}

#endif
