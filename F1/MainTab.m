#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <string.h>

// Facebook 536 exposes one combined Video Home/Watch root, not a Reels-only bookmark.
static NSString *const CleanFeedBlockedBookmarkID = @"2392950137";

@protocol CleanFeedBookmarkMenuItem <NSObject>
- (NSString *)bookmarkID;
@end

typedef void (*CleanFeedSetMenuItemsIMP)(id, SEL, NSArray *);

static CleanFeedSetMenuItemsIMP CleanFeedOriginalSetMenuItems;
static Class CleanFeedBookmarkMenuItemClass;

static NSArray *CleanFeedFilteredMenuItems(NSArray *menuItems) {
    if (![menuItems isKindOfClass:NSArray.class] || menuItems.count < 2) {
        return menuItems;
    }

    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:menuItems.count];
    BOOL removedItem = NO;

    for (id item in menuItems) {
        BOOL shouldRemove = NO;

        if ([item isKindOfClass:CleanFeedBookmarkMenuItemClass]) {
            NSString *bookmarkID = [(id<CleanFeedBookmarkMenuItem>)item bookmarkID];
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
        Class tabControllerClass = objc_lookUpClass("FBTabBarViewController");
        Class bookmarkItemClass = objc_lookUpClass("FBBookmarkMenuItem");
        if (tabControllerClass == Nil || bookmarkItemClass == Nil) {
            return;
        }

        SEL setterSelector = sel_registerName("setMenuItems:");
        SEL bookmarkSelector = sel_registerName("bookmarkID");
        Method setterMethod = class_getInstanceMethod(tabControllerClass, setterSelector);
        Method bookmarkMethod = class_getInstanceMethod(bookmarkItemClass, bookmarkSelector);
        if (setterMethod == NULL || bookmarkMethod == NULL) {
            return;
        }

        const char *setterEncoding = method_getTypeEncoding(setterMethod);
        const char *bookmarkEncoding = method_getTypeEncoding(bookmarkMethod);
        if (setterEncoding == NULL || strcmp(setterEncoding, "v24@0:8@16") != 0
            || bookmarkEncoding == NULL || strcmp(bookmarkEncoding, "@16@0:8") != 0) {
            return;
        }

        IMP currentImplementation = method_getImplementation(setterMethod);
        if (currentImplementation == NULL || currentImplementation == (IMP)CleanFeedSetMenuItems) {
            return;
        }

        // Publish all state before replacing the implementation.
        CleanFeedBookmarkMenuItemClass = bookmarkItemClass;
        CleanFeedOriginalSetMenuItems = (CleanFeedSetMenuItemsIMP)currentImplementation;
        method_setImplementation(setterMethod, (IMP)CleanFeedSetMenuItems);
    }
}
