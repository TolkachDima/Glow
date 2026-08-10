#import <Foundation/Foundation.h>
#import <objc/runtime.h>

#include <string.h>

static BOOL CleanFeedSingleVideoIsChainingDisabled(id self, SEL selector) {
    (void)self;
    (void)selector;
    return YES;
}

static BOOL CleanFeedSingleVideoClassIsFBShared(Class targetClass) {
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

__attribute__((constructor, used))
static void CleanFeedSingleVideoInitialize(void) {
    @autoreleasepool {
        Class configurationClass =
            objc_lookUpClass("FBVideoHomeShortsVDDExperimentConfiguration");
        if (configurationClass == Nil
            || !CleanFeedSingleVideoClassIsFBShared(configurationClass)) {
            return;
        }

        SEL selector = sel_registerName("isChainingDisabled");
        Method method = class_getInstanceMethod(configurationClass, selector);
        if (method == NULL) {
            return;
        }

        const char *encoding = method_getTypeEncoding(method);
        IMP currentImplementation = method_getImplementation(method);
        if (encoding == NULL
            || strcmp(encoding, "B16@0:8") != 0
            || currentImplementation == NULL
            || currentImplementation == (IMP)CleanFeedSingleVideoIsChainingDisabled) {
            return;
        }

        // This is Facebook's final vertical-viewer chaining decision. Returning
        // YES keeps the selected/root video but prevents building a next-video chain.
        method_setImplementation(method,
                                 (IMP)CleanFeedSingleVideoIsChainingDisabled);
    }
}
