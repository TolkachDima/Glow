#import <Foundation/Foundation.h>
#import <objc/runtime.h>

#include <string.h>

typedef id (*CleanFeedMobileConfigGetterIMP)(id, SEL, id);

static NSString *const CleanFeedMarketplaceAdsGateKey =
    @"mp_home_data_fetch_2025:should_gate_out_ad_queries_until_user_scroll";
static NSString *const CleanFeedMarketplaceAdsScrollDistanceKey =
    @"mp_home_data_fetch_2025:get_scroll_distance_for_ads_query";

static CleanFeedMobileConfigGetterIMP CleanFeedOriginalMobileConfigGetBool;
static CleanFeedMobileConfigGetterIMP CleanFeedOriginalMobileConfigGetIntSafe;
static NSNumber *CleanFeedMarketplaceAdsGateValue;
static NSDictionary<NSString *, NSNumber *> *CleanFeedMarketplaceAdsScrollDistanceValue;

static BOOL CleanFeedIsFBSharedClass(Class targetClass) {
    const char *imageName = class_getImageName(targetClass);
    static const char imageSuffix[] =
        "/FBSharedFramework.framework/FBSharedFramework";
    if (imageName == NULL) {
        return NO;
    }

    size_t imageLength = strlen(imageName);
    size_t suffixLength = sizeof(imageSuffix) - 1;
    return imageLength >= suffixLength
        && strcmp(imageName + imageLength - suffixLength, imageSuffix) == 0;
}

static id CleanFeedMobileConfigGetBool(id self, SEL selector, id key) {
    id originalValue = CleanFeedOriginalMobileConfigGetBool(self, selector, key);
    if ([key isKindOfClass:NSString.class]
        && [(NSString *)key isEqualToString:CleanFeedMarketplaceAdsGateKey]
        && [originalValue isKindOfClass:NSNumber.class]) {
        return CleanFeedMarketplaceAdsGateValue;
    }
    return originalValue;
}

static id CleanFeedMobileConfigGetIntSafe(id self, SEL selector, id key) {
    id originalValue = CleanFeedOriginalMobileConfigGetIntSafe(self, selector, key);
    if ([key isKindOfClass:NSString.class]
        && [(NSString *)key isEqualToString:CleanFeedMarketplaceAdsScrollDistanceKey]) {
        if ([originalValue isKindOfClass:NSDictionary.class]) {
            NSDictionary *originalDictionary = (NSDictionary *)originalValue;
            id isSafe = originalDictionary[@"isSafe"];
            id value = originalDictionary[@"value"];
            if ([isSafe isKindOfClass:NSNumber.class]
                && [value isKindOfClass:NSNumber.class]) {
                return CleanFeedMarketplaceAdsScrollDistanceValue;
            }
        }
    }
    return originalValue;
}

__attribute__((constructor, used))
static void CleanFeedMarketplaceAdsInitialize(void) {
    @autoreleasepool {
        Class mobileConfigClass = objc_lookUpClass("RCTMobileConfigNative");
        if (mobileConfigClass == Nil
            || !CleanFeedIsFBSharedClass(mobileConfigClass)) {
            return;
        }

        SEL getBoolSelector = sel_registerName("getBool:");
        SEL getIntSafeSelector = sel_registerName("getIntSafe:");
        Method getBoolMethod = class_getInstanceMethod(mobileConfigClass,
                                                        getBoolSelector);
        Method getIntSafeMethod = class_getInstanceMethod(mobileConfigClass,
                                                           getIntSafeSelector);
        if (getBoolMethod == NULL || getIntSafeMethod == NULL) {
            return;
        }

        const char *getBoolEncoding = method_getTypeEncoding(getBoolMethod);
        const char *getIntSafeEncoding = method_getTypeEncoding(getIntSafeMethod);
        if (getBoolEncoding == NULL
            || strcmp(getBoolEncoding, "@24@0:8@16") != 0
            || getIntSafeEncoding == NULL
            || strcmp(getIntSafeEncoding, "@24@0:8@16") != 0) {
            return;
        }

        IMP getBoolImplementation = method_getImplementation(getBoolMethod);
        IMP getIntSafeImplementation = method_getImplementation(getIntSafeMethod);
        if (getBoolImplementation == NULL
            || getIntSafeImplementation == NULL
            || getBoolImplementation == (IMP)CleanFeedMobileConfigGetBool
            || getIntSafeImplementation == (IMP)CleanFeedMobileConfigGetIntSafe
            || CleanFeedOriginalMobileConfigGetBool != NULL
            || CleanFeedOriginalMobileConfigGetIntSafe != NULL) {
            return;
        }

        NSNumber *gateValue = @YES;
        NSDictionary<NSString *, NSNumber *> *distanceValue = @{
            @"isSafe": @YES,
            @"value": @2147483647,
        };
        if (gateValue == nil || distanceValue == nil) {
            return;
        }

        // Publish every dependency before replacing either implementation.
        CleanFeedMarketplaceAdsGateValue = gateValue;
        CleanFeedMarketplaceAdsScrollDistanceValue = distanceValue;
        CleanFeedOriginalMobileConfigGetBool =
            (CleanFeedMobileConfigGetterIMP)getBoolImplementation;
        CleanFeedOriginalMobileConfigGetIntSafe =
            (CleanFeedMobileConfigGetterIMP)getIntSafeImplementation;

        // Install the inert distance half first. If anything unexpectedly calls
        // between these swaps, the original false gate still prevents use of it.
        method_setImplementation(getIntSafeMethod,
                                 (IMP)CleanFeedMobileConfigGetIntSafe);
        method_setImplementation(getBoolMethod,
                                 (IMP)CleanFeedMobileConfigGetBool);
    }
}
