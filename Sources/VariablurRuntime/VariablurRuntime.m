#import "VariablurRuntime.h"

@interface NSObject (VariablurFilterFactory)
+ (NSObject *)filterWithType:(NSString *)type;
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

NSObject *VariablurMakeFilter(Class filterClass) {
    if (![filterClass respondsToSelector:@selector(filterWithType:)]) return nil;
    @try {
        return [filterClass filterWithType:@"variableBlur"];
    } @catch (NSException *exception) {
        return nil;
    }
}

// CAFilter accepts dynamic keys without advertising setters. Swift cannot
// catch the Objective-C exception that KVC raises for a rejected input.
BOOL VariablurSetInput(NSObject *object, NSString *key, id value) {
    @try {
        [object setValue:value forKey:key];
        return YES;
    } @catch (NSException *exception) {
        return NO;
    }
}
