#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <dispatch/dispatch.h>

// alpha.2: observation only. No automatic confirmation, no changed zoom,
// no invocation of private Photos methods, no capture of action callbacks.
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
        if (SVPhotoPrefix(name) && SVRelevant(name)) [names addObject:name];
    }
    free(classes);
    [names sortUsingSelector:@selector(compare:)];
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
        options:0 error:nil];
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

static void SVObserveModal(UIViewController *presenter, UIViewController *modal) {
    if (!SVEnabled || ![NSThread isMainThread] || !modal) return;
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
                if ([fm createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil]) {
                    NSString *path = [folder stringByAppendingPathComponent:@"SnapVela-diagnostics.log"];
                    // One bounded session file; a new Photos process resets it.
                    if ([fm createFileAtPath:path contents:[NSData data] attributes:nil]) SVLogPath = path;
                }
            }
        } @catch (NSException *exception) {}
        %init;
        SVLog(@"startup", [NSString stringWithFormat:@"SnapVela alpha.2 observation-only iOS=%@",
                           UIDevice.currentDevice.systemVersion]);
        NSLog(@"[SnapVela] diagnostics file: %@", SVLogPath ?: @"unavailable (console only)");
        dispatch_async(dispatch_get_main_queue(), ^{ SVSurvey(@"startup"); });
    }
}
