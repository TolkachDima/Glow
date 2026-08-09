#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Returns YES only for stable, non-localized identifiers used by Facebook for
/// Reels, suggested content, unconnected stories, and advertising.
FOUNDATION_EXPORT BOOL FBFOContainsBlockedMarker(NSString *value);

/// Examines a Facebook feed/tab model without reading visible post text.
FOUNDATION_EXPORT BOOL FBFOShouldRemoveObject(id _Nullable object);

/// Applies the feed classifier plus the exact Facebook Video Home/Reels bookmark ID.
FOUNDATION_EXPORT BOOL FBFOIsBlockedTabItem(id _Nullable object);

/// Preserves ordering and returns the original array when nothing was removed.
FOUNDATION_EXPORT NSArray *FBFOFilteredArray(NSArray *items);

/// Tab-specific equivalent of FBFOFilteredArray.
FOUNDATION_EXPORT NSArray *FBFOFilteredTabArray(NSArray *items);

NS_ASSUME_NONNULL_END
