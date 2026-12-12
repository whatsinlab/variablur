#import "VariablurRuntime.h"

@interface NSObject (VariablurFilter)
+ (NSObject *)filterWithType:(NSString *)type;
- (NSString *)CAMLTypeForKey:(NSString *)key;
@end

CGFloat VariablurDisplayCornerRadius(NSObject *screen) {
    NSString *key = @"_displayCornerRadius";
    if (![screen respondsToSelector:NSSelectorFromString(key)]) return 0;
    @try {
        id radius = [screen valueForKey:key];
        return [radius isKindOfClass:NSNumber.class] ? [radius doubleValue] : 0;
    } @catch (NSException *exception) {
        return 0;
    }
}

NSObject *VariablurMakeFilter(Class filterClass, NSString *radiusKey, NSString *maskKey) {
    if (![filterClass respondsToSelector:@selector(filterWithType:)]) return nil;
    @try {
        NSObject *filter = [filterClass filterWithType:@"variableBlur"];
        // CAFilter stores and returns even unknown KVC keys. Check what the
        // filter actually declares before attaching a potentially unmasked blur.
        NSString *normalizeEdgesKey = @"inputNormalizeEdges";
        if (![filter respondsToSelector:@selector(CAMLTypeForKey:)] ||
            ![@"real" isEqual:[filter CAMLTypeForKey:radiusKey]] ||
            ![@"CGImage" isEqual:[filter CAMLTypeForKey:maskKey]] ||
            ![@"bool" isEqual:[filter CAMLTypeForKey:normalizeEdgesKey]]) {
            return nil;
        }
        [filter setValue:@YES forKey:normalizeEdgesKey];
        return filter;
    } @catch (NSException *exception) {
        return nil;
    }
}

// Swift cannot catch the Objective-C exception that KVC raises for a rejected input.
BOOL VariablurSetInput(NSObject *object, NSString *key, id value) {
    @try {
        [object setValue:value forKey:key];
        return YES;
    } @catch (NSException *exception) {
        return NO;
    }
}
