#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <string.h>

// Exact value of FBProfileTabItemTypeEnumReels in Facebook 536.
static NSString *const CleanFeedProfileReelsItemID = @"REELS";

@protocol CleanFeedProfileSubnavItem <NSObject>
- (NSString *)itemId;
@end

typedef id (*CleanFeedSubnavReadyIMP)(id, SEL, NSArray *, NSInteger);

static CleanFeedSubnavReadyIMP CleanFeedOriginalSubnavReady;
static Class CleanFeedSubnavItemClass;

static id CleanFeedSubnavReady(id self,
                               SEL selector,
                               NSArray *items,
                               NSInteger selectedIndex) {
    if (![items isKindOfClass:NSArray.class] || items.count < 2
        || selectedIndex < 0 || (NSUInteger)selectedIndex >= items.count) {
        return CleanFeedOriginalSubnavReady(self, selector, items, selectedIndex);
    }

    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:items.count - 1];
    NSUInteger blockedIndex = NSNotFound;

    for (NSUInteger index = 0; index < items.count; index++) {
        id item = items[index];
        BOOL isBlockedItem = NO;

        // Subclasses or proxy objects are an unexpected runtime shape: leave them untouched.
        if (object_getClass(item) == CleanFeedSubnavItemClass) {
            NSString *itemID = [(id<CleanFeedProfileSubnavItem>)item itemId];
            isBlockedItem = [itemID isKindOfClass:NSString.class]
                && [itemID isEqualToString:CleanFeedProfileReelsItemID];
        }

        if (isBlockedItem) {
            // Multiple exact Reels items are an unexpected model; fail open.
            if (blockedIndex != NSNotFound) {
                return CleanFeedOriginalSubnavReady(self, selector, items, selectedIndex);
            }
            blockedIndex = index;
        } else {
            [filtered addObject:item];
        }
    }

    if (blockedIndex == NSNotFound || filtered.count != items.count - 1 || filtered.count == 0) {
        return CleanFeedOriginalSubnavReady(self, selector, items, selectedIndex);
    }

    NSInteger remappedIndex = selectedIndex;
    if ((NSUInteger)selectedIndex == blockedIndex) {
        remappedIndex = 0;
    } else if (blockedIndex < (NSUInteger)selectedIndex) {
        remappedIndex = selectedIndex - 1;
    }

    if (remappedIndex < 0 || (NSUInteger)remappedIndex >= filtered.count) {
        return CleanFeedOriginalSubnavReady(self, selector, items, selectedIndex);
    }

    return CleanFeedOriginalSubnavReady(self, selector, [filtered copy], remappedIndex);
}

__attribute__((constructor, used))
static void CleanFeedProfileTabInitialize(void) {
    @autoreleasepool {
        Class renderModelClass = objc_lookUpClass("FBNavigationItemSubnavRenderModel");
        Class itemClass = objc_lookUpClass("FBNavigationItemSubnavItem");
        if (renderModelClass == Nil || itemClass == Nil) {
            return;
        }

        SEL factorySelector = sel_registerName("readyWithItems:selectedIndex:");
        SEL itemIDSelector = sel_registerName("itemId");
        Method factoryMethod = class_getClassMethod(renderModelClass, factorySelector);
        Method itemIDMethod = class_getInstanceMethod(itemClass, itemIDSelector);
        if (factoryMethod == NULL || itemIDMethod == NULL) {
            return;
        }

        const char *factoryEncoding = method_getTypeEncoding(factoryMethod);
        const char *itemIDEncoding = method_getTypeEncoding(itemIDMethod);
        if (factoryEncoding == NULL || strcmp(factoryEncoding, "@32@0:8@16q24") != 0
            || itemIDEncoding == NULL || strcmp(itemIDEncoding, "@16@0:8") != 0) {
            return;
        }

        IMP currentImplementation = method_getImplementation(factoryMethod);
        if (currentImplementation == NULL || currentImplementation == (IMP)CleanFeedSubnavReady) {
            return;
        }

        CleanFeedSubnavItemClass = itemClass;
        CleanFeedOriginalSubnavReady = (CleanFeedSubnavReadyIMP)currentImplementation;
        method_setImplementation(factoryMethod, (IMP)CleanFeedSubnavReady);
    }
}
