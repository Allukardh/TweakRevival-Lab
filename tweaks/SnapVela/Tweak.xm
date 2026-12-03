#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <string.h>
#import <math.h>
#import <stdlib.h>
#import <dispatch/dispatch.h>

// alpha.3: observation only. No automatic confirmation, no changed zoom,
// no invocation of destructive methods, no capture of action callbacks.
static BOOL SVEnabled = YES;
static NSString *SVLogPath;
static NSMutableSet<NSString *> *SVSeen;
static NSObject *SVLock;
static const NSUInteger SVLogLimit = 128 * 1024;
static const NSUInteger SVEventLimit = 256;

static NSString *SVClass(id obj) {
    return obj ? NSStringFromClass([obj class]) : @"none";
}

static void SVLog(NSString *key, NSString *line) {
    if (!SVEnabled || !SVLock) return;
    @synchronized (SVLock) {
        if (SVSeen.count >= SVEventLimit || [SVSeen containsObject:key]) return;
        [SVSeen addObject:key];
        NSLog(@"[SnapVela] %@", line);
        if (!SVLogPath) return;
        @try {
            NSData *data = [[line stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
            NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:SVLogPath];
            if (!handle) return;
            @try {
                unsigned long long end = [handle seekToEndOfFile];
                if (end + data.length <= SVLogLimit) [handle writeData:data];
            } @finally {
                [handle closeFile];
            }
        } @catch (NSException *exception) {
            // Diagnostics must never interfere with the Photos action.
        }
    }
}

static BOOL SVPhotoPrefix(NSString *name) {
    return [name hasPrefix:@"PU"] || [name hasPrefix:@"PX"] ||
           [name hasPrefix:@"PH"] || [name hasPrefix:@"PL"];
}

static BOOL SVKnownTarget(NSString *name) {
    return [name isEqualToString:@"PXPhotoKitDeletePhotosActionController"] ||
           [name isEqualToString:@"PUUserTransformView"];
}

static BOOL SVRelevant(NSString *name) {
    NSString *s = name.lowercaseString;
    return [s containsString:@"delet"] || [s containsString:@"trash"] ||
           [s containsString:@"confirm"] || [s containsString:@"remov"] ||
           [s containsString:@"zoom"] || [s containsString:@"recover"];
}

// Only class/selector names from loaded Objective-C metadata. No method
// invocation, no ivars or object descriptions, no image data or user strings.
static void SVSurvey(NSString *phase) {
    unsigned int count = 0;
    Class *classes = objc_copyClassList(&count);
    if (!classes) return;
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (unsigned int i = 0; i < count; i++) {
        NSString *name = NSStringFromClass(classes[i]);
        if (SVPhotoPrefix(name) && (SVKnownTarget(name) || SVRelevant(name))) [names addObject:name];
    }
    free(classes);
    [names sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        if (SVKnownTarget(a) != SVKnownTarget(b))
            return SVKnownTarget(a) ? NSOrderedAscending : NSOrderedDescending;
        return [a compare:b];
    }];
    NSUInteger written = 0;
    for (NSString *name in names) {
        if (written >= 64) break;
        Class cls = NSClassFromString(name);
        if (!cls) continue;
        NSMutableArray<NSString *> *selectors = [NSMutableArray array];
        for (int isMeta = 0; isMeta < 2; isMeta++) {
            Class target = isMeta ? object_getClass(cls) : cls;
            unsigned int n = 0;
            Method *methods = class_copyMethodList(target, &n);
            for (unsigned int i = 0; i < n; i++) {
                NSString *sel = NSStringFromSelector(method_getName(methods[i]));
                if (SVRelevant(sel))
                    [selectors addObject:[NSString stringWithFormat:@"%@%@", isMeta ? @"+" : @"-", sel]];
            }
            free(methods);
        }
        [selectors sortUsingSelector:@selector(compare:)];
        if (!selectors.count) continue;
        NSUInteger limit = MIN(selectors.count, 24);
        NSString *line = [NSString stringWithFormat:@"runtime %@ methods=%@", name,
            [[selectors subarrayWithRange:NSMakeRange(0, limit)] componentsJoinedByString:@","]];
        SVLog([@"runtime " stringByAppendingString:name], line);
        written++;
    }
    SVLog([@"survey " stringByAppendingString:phase],
          [NSString stringWithFormat:@"survey phase=%@ matchingClasses=%lu listed=%lu",
              phase, (unsigned long)names.count, (unsigned long)written]);
}

static NSString *SVPhotoStack(void) {
    // Extract Objective-C method names only, dropping raw addresses,
    // file paths, object descriptions, and unrecognized stack symbols.
    NSRegularExpression *re = [NSRegularExpression
        regularExpressionWithPattern:@"[+-]\\[([A-Za-z0-9_.$]+) ([A-Za-z0-9_:]+)\\]"
        options:0 error:NULL];
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (NSString *frame in [NSThread callStackSymbols]) {
        NSTextCheckingResult *m = [re firstMatchInString:frame options:0 range:NSMakeRange(0, frame.length)];
        if (!m || m.numberOfRanges < 3) continue;
        NSString *cls = [frame substringWithRange:[m rangeAtIndex:1]];
        if (!SVPhotoPrefix(cls)) continue;
        [out addObject:[frame substringWithRange:m.range]];
        if (out.count >= 12) break;
    }
    return out.count ? [out componentsJoinedByString:@" | "] : @"unavailable";
}

static NSString *SVActionShape(UIAlertController *alert) {
    NSMutableArray *out = [NSMutableArray array];
    for (UIAlertAction *a in alert.actions) {
        // Intentionally omit titles and messages: they can include user data.
        [out addObject:[NSString stringWithFormat:@"%ld:%d", (long)a.style, a.enabled]];
        if (out.count >= 12) break;
    }
    return [out componentsJoinedByString:@","];
}

// Validate ABI before installing a private probe. No fallback to a
// guessed signature. Class discovery is repeated when Photos loads lazily.
static BOOL SVMethodMatches(Class cls, SEL selector, const char *ret,
                            unsigned int nargs, const char *arg2) {
    if (!cls) return NO;
    Method method = class_getInstanceMethod(cls, selector);
    if (!method || method_getNumberOfArguments(method) != nargs) return NO;
    char *type = method_copyReturnType(method);
    BOOL ok = type && strcmp(type, ret) == 0;
    free(type);
    if (ok && arg2) {
        char *arg = method_copyArgumentType(method, 2);
        ok = arg && strcmp(arg, arg2) == 0;
        free(arg);
    }
    return ok;
}
static void SVTryPrivateProbes(void);

static NSString *SVDeleteContext(id obj) {
    Class cls = object_getClass(obj);
    SEL action = sel_registerName("action");
    SEL delegate = sel_registerName("delegate");
    NSString *actionString = @"unknown";
    NSString *delegateString = @"unknown";
    // These two known scalar/object getters are read-only. Check their ABI
    // each time; never access assets, invoke callbacks or alter the action.
    if (SVMethodMatches(cls, action, "q", 2, NULL)) {
        long long value = ((long long (*)(id, SEL))objc_msgSend)(obj, action);
        actionString = [NSString stringWithFormat:@"%lld", value];
    }
    if (SVMethodMatches(cls, delegate, "@", 2, NULL)) {
        id value = ((id (*)(id, SEL))objc_msgSend)(obj, delegate);
        delegateString = SVClass(value);
    }
    return [NSString stringWithFormat:@"action=%@ delegate=%@", actionString, delegateString];
}

%group SVDeleteProbe
%hook PXPhotoKitDeletePhotosActionController
- (bool)shouldSkipDeleteConfirmation {
    bool original = %orig;
    if (SVEnabled && [NSThread isMainThread]) {
        NSString *line = [NSString stringWithFormat:@"target delete getter original=%d %@ stack=%@",
                          original, SVDeleteContext(self), SVPhotoStack()];
        SVLog(line, line);
    }
    return original;
}
%end
%end

%group SVZoomProbe
%hook PUUserTransformView
- (double)_preferredMaximumZoomScale {
    double original = %orig;
    if (SVEnabled && [NSThread isMainThread] && isfinite(original)) {
        NSString *line = [NSString stringWithFormat:@"target zoom getter class=%@ nativeMax=%.3f stack=%@",
                          SVClass(self), original, SVPhotoStack()];
        SVLog(line, line);
    }
    return original;
}
%end
%end

static void SVTryPrivateProbes(void) {
    if (!SVEnabled || ![NSThread isMainThread]) return;
    static BOOL deleteInstalled, zoomInstalled;
    if (!deleteInstalled) {
        Class cls = NSClassFromString(@"PXPhotoKitDeletePhotosActionController");
        if (cls) {
            if (SVMethodMatches(cls, sel_registerName("shouldSkipDeleteConfirmation"), "B", 2, NULL)) {
                deleteInstalled = YES;
                %init(SVDeleteProbe, PXPhotoKitDeletePhotosActionController=cls);
                SVLog(@"delete probe installed", @"target delete probe installed (original return preserved)");
            } else {
                SVLog(@"delete probe ABI mismatch", @"target delete probe not installed: ABI mismatch");
            }
        }
    }
    if (!zoomInstalled) {
        Class cls = NSClassFromString(@"PUUserTransformView");
        if (cls) {
            if (SVMethodMatches(cls, sel_registerName("_preferredMaximumZoomScale"), "d", 2, NULL)) {
                zoomInstalled = YES;
                %init(SVZoomProbe, PUUserTransformView=cls);
                SVLog(@"zoom probe installed", @"target zoom probe installed (original return preserved)");
            } else {
                SVLog(@"zoom probe ABI mismatch", @"target zoom probe not installed: ABI mismatch");
            }
        }
    }
}

static void SVObserveModal(UIViewController *presenter, UIViewController *modal) {
    if (!SVEnabled || ![NSThread isMainThread] || !modal) return;
    SVTryPrivateProbes();
    NSString *p = SVClass(presenter), *m = SVClass(modal);
    NSString *shape = @"not-UIAlertController";
    if ([modal isKindOfClass:UIAlertController.class]) {
        UIAlertController *a = (UIAlertController *)modal;
        shape = [NSString stringWithFormat:@"style=%ld count=%lu actions=%@",
                 (long)a.preferredStyle, (unsigned long)a.actions.count, SVActionShape(a)];
    }
    NSString *stack = SVPhotoStack();
    NSString *line = [NSString stringWithFormat:@"modal presenter=%@ controller=%@ %@ stack=%@", p, m, shape, stack];
    SVLog(line, line);
    if ([modal isKindOfClass:UIAlertController.class]) {
        static dispatch_once_t once;
        dispatch_once(&once, ^{ SVSurvey(@"first-alert"); });
    }
}

static void SVObserveZoom(UIScrollView *scroll, CGFloat scale, NSString *source) {
    if (!SVEnabled || ![NSThread isMainThread] || !(scale > 1.1)) return;
    SVTryPrivateProbes();
    NSString *cls = SVClass(scroll), *delegate = SVClass(scroll.delegate);
    NSMutableArray<NSString *> *parents = [NSMutableArray array];
    UIView *view = scroll.superview;
    for (NSUInteger i = 0; view && i < 5; i++, view = view.superview)
        [parents addObject:SVClass(view)];
    NSString *hierarchy = [parents componentsJoinedByString:@">"];
    NSString *key = [NSString stringWithFormat:@"zoom %@ %@ %@ %@", source, cls, delegate, hierarchy];
    NSString *line = [NSString stringWithFormat:@"%@ scale=%.3f min=%.3f max=%.3f",
                      key, (double)scale, (double)scroll.minimumZoomScale,
                      (double)scroll.maximumZoomScale];
    SVLog(key, line);
}

%hook UIViewController
- (void)presentViewController:(UIViewController *)controller
                    animated:(BOOL)animated
                  completion:(void (^)(void))completion {
    SVObserveModal(self, controller);
    %orig(controller, animated, completion);
}
%end

%hook UIAlertController
- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    if (!SVEnabled) return;
    NSString *line = [NSString stringWithFormat:@"alert appeared class=%@ presenter=%@ style=%ld count=%lu actions=%@",
        SVClass(self), SVClass(self.presentingViewController), (long)self.preferredStyle,
        (unsigned long)self.actions.count, SVActionShape(self)];
    SVLog(line, line);
}
%end

%hook UIScrollView
- (void)setMaximumZoomScale:(CGFloat)scale {
    %orig(scale);
    SVObserveZoom(self, scale, @"maximum");
}
- (void)setZoomScale:(CGFloat)scale animated:(BOOL)animated {
    %orig(scale, animated);
    SVObserveZoom(self, scale, @"requested");
}
%end

%ctor {
    @autoreleasepool {
        if (![[NSBundle.mainBundle bundleIdentifier] isEqualToString:@"com.apple.mobileslideshow"]) return;
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:
            @"/var/mobile/Library/Preferences/com.allukardh.snapvela.plist"];
        id enabled = prefs[@"DiagnosticsEnabled"];
        if ([enabled isKindOfClass:NSNumber.class]) SVEnabled = [enabled boolValue];
        if (!SVEnabled) return;

        SVLock = [NSObject new];
        SVSeen = [NSMutableSet new];
        @try {
            NSString *cache = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
            if (cache.length) {
                NSFileManager *fm = [NSFileManager defaultManager];
                NSString *folder = [cache stringByAppendingPathComponent:@"SnapVela"];
                if ([fm createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:NULL]) {
                    NSString *path = [folder stringByAppendingPathComponent:@"SnapVela-diagnostics.log"];
                    // One bounded session file; a new Photos process resets it.
                    if ([fm createFileAtPath:path contents:[NSData data] attributes:nil]) SVLogPath = path;
                }
            }
        } @catch (NSException *exception) {}
        %init;
        SVTryPrivateProbes();
        SVLog(@"startup", [NSString stringWithFormat:@"SnapVela alpha.3 observation-only iOS=%@",
                           UIDevice.currentDevice.systemVersion]);
        NSLog(@"[SnapVela] diagnostics file: %@", SVLogPath ?: @"unavailable (console only)");
        dispatch_async(dispatch_get_main_queue(), ^{ SVTryPrivateProbes(); SVSurvey(@"startup"); });
    }
}
