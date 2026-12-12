#import <Foundation/Foundation.h>

FOUNDATION_EXPORT CGFloat VariablurDisplayCornerRadius(NSObject * _Nonnull screen);
FOUNDATION_EXPORT NSObject * _Nullable VariablurMakeFilter(Class _Nullable filterClass,
                                                          NSString * _Nonnull radiusKey,
                                                          NSString * _Nonnull maskKey);
FOUNDATION_EXPORT BOOL VariablurSetInput(NSObject * _Nonnull object, NSString * _Nonnull key, id _Nullable value);
