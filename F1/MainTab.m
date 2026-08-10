#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <string.h>

// Facebook 536 exposes one combined Video Home/Watch root, not a Reels-only bookmark.
static NSString *const CleanFeedBlockedBookmarkID = @"2392950137";

@protocol CleanFeedMenuItem <NSObject>
- (NSString *)bookmarkID;
@end

typedef void (*CleanFeedSetMenuItemsIMP)(id, SEL, NSArray *);

static CleanFeedSetMenuItemsIMP CleanFeedOriginalSetMenuItems;
static Class CleanFeedBookmarkMenuItemClass;
static Class CleanFeedNativeMenuItemClass;

static void CleanFeedEnableGlowFilters(void) {
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.dvntm.glow"];

    // Glow already owns these model filters. Persistently enable them instead of
    // duplicating its private FBMemModelObject hook in this carrier.
    for (NSString *key in @[@"noAds", @"noRecs", @"noReels", @"noPYMK", @"noStoryPYMK"]) {
        [defaults setBool:YES forKey:key];
    }
}

static NSArray *CleanFeedFilteredMenuItems(NSArray *menuItems) {
    if (![menuItems isKindOfClass:NSArray.class] || menuItems.count < 2) {
        return menuItems;
    }

    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:menuItems.count];
    BOOL removedItem = NO;

    for (id item in menuItems) {
        BOOL shouldRemove = NO;

        Class itemClass = object_getClass(item);
        if (itemClass == CleanFeedBookmarkMenuItemClass
            || itemClass == CleanFeedNativeMenuItemClass) {
            NSString *bookmarkID = [(id<CleanFeedMenuItem>)item bookmarkID];
            shouldRemove = [bookmarkID isKindOfClass:NSString.class]
                && [bookmarkID isEqualToString:CleanFeedBlockedBookmarkID];
        }

        if (shouldRemove) {
            removedItem = YES;
        } else {
            [filtered addObject:item];
        }
    }

    // Never replace Facebook's complete model with an empty array.
    if (!removedItem || filtered.count == 0) {
        return menuItems;
    }

    return [filtered copy];
}

static void CleanFeedSetMenuItems(id self, SEL selector, NSArray *menuItems) {
    CleanFeedOriginalSetMenuItems(self, selector, CleanFeedFilteredMenuItems(menuItems));
}

__attribute__((constructor, used))
static void CleanFeedInitialize(void) {
    @autoreleasepool {
        CleanFeedEnableGlowFilters();

        Class tabControllerClass = objc_lookUpClass("FBTabBarViewController");
        Class bookmarkItemClass = objc_lookUpClass("FBBookmarkMenuItem");
        Class nativeItemClass = objc_lookUpClass("FBNativeMenuItem");
        if (tabControllerClass == Nil || bookmarkItemClass == Nil || nativeItemClass == Nil) {
            return;
        }

        SEL setterSelector = sel_registerName("setMenuItems:");
        SEL bookmarkSelector = sel_registerName("bookmarkID");
        Method setterMethod = class_getInstanceMethod(tabControllerClass, setterSelector);
        Method bookmarkMethod = class_getInstanceMethod(bookmarkItemClass, bookmarkSelector);
        Method nativeBookmarkMethod = class_getInstanceMethod(nativeItemClass, bookmarkSelector);
        if (setterMethod == NULL || bookmarkMethod == NULL || nativeBookmarkMethod == NULL) {
            return;
        }

        const char *setterEncoding = method_getTypeEncoding(setterMethod);
        const char *bookmarkEncoding = method_getTypeEncoding(bookmarkMethod);
        const char *nativeBookmarkEncoding = method_getTypeEncoding(nativeBookmarkMethod);
        if (setterEncoding == NULL || strcmp(setterEncoding, "v24@0:8@16") != 0
            || bookmarkEncoding == NULL || strcmp(bookmarkEncoding, "@16@0:8") != 0
            || nativeBookmarkEncoding == NULL
            || strcmp(nativeBookmarkEncoding, "@16@0:8") != 0) {
            return;
        }

        IMP currentImplementation = method_getImplementation(setterMethod);
        if (currentImplementation == NULL || currentImplementation == (IMP)CleanFeedSetMenuItems) {
            return;
        }

        // Publish all state before replacing the implementation.
        CleanFeedBookmarkMenuItemClass = bookmarkItemClass;
        CleanFeedNativeMenuItemClass = nativeItemClass;
        CleanFeedOriginalSetMenuItems = (CleanFeedSetMenuItemsIMP)currentImplementation;
        method_setImplementation(setterMethod, (IMP)CleanFeedSetMenuItems);
    }
}
