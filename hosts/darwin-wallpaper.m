#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>

extern int32_t _CGSDefaultConnection(void) __attribute__((weak_import));
extern CFArrayRef CGSCopyManagedDisplaySpaces(int32_t) __attribute__((weak_import));
extern CFDictionaryRef DesktopPictureCopyDisplayForSpace(CGDirectDisplayID, int, CFStringRef) __attribute__((weak_import));
extern void DesktopPictureSetDisplayForSpace(CGDirectDisplayID, CFDictionaryRef, int, int, CFStringRef) __attribute__((weak_import));

static NSArray *managedDisplays(void) {
    if (!_CGSDefaultConnection || !CGSCopyManagedDisplaySpaces ||
        !DesktopPictureCopyDisplayForSpace || !DesktopPictureSetDisplayForSpace) return nil;
    return CFBridgingRelease(CGSCopyManagedDisplaySpaces(_CGSDefaultConnection()));
}

static NSArray *spacesForDisplay(NSArray *groups, CGDirectDisplayID display) {
    if (!NSScreen.screensHaveSeparateSpaces && groups.count == 1) return groups[0][@"Spaces"];
    CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(display);
    if (!uuid) return nil;
    NSString *identifier = CFBridgingRelease(CFUUIDCreateString(NULL, uuid));
    CFRelease(uuid);
    for (NSDictionary *group in groups) {
        NSString *key = group[@"Display Identifier"];
        if ([identifier isEqualToString:key] || (display == CGMainDisplayID() && [key isEqualToString:@"Main"])) {
            return group[@"Spaces"];
        }
    }
    return nil;
}

static BOOL spaceHasImage(CGDirectDisplayID display, NSString *uuid, NSString *path) {
    NSDictionary *picture = CFBridgingRelease(DesktopPictureCopyDisplayForSpace(display, 0, (__bridge CFStringRef)uuid));
    return [path isEqualToString:picture[@"ImageFilePath"]];
}

static BOOL applyToSpaces(CGDirectDisplayID display, NSArray *spaces, NSURL *image) {
    NSMutableArray<NSString *> *written = [NSMutableArray array];
    BOOL found = NO;
    for (NSDictionary *space in spaces) {
        NSString *uuid = space[@"uuid"];
        // Full-screen app Spaces (4) also expose their wallpaper during a swipe.
        if (![uuid isKindOfClass:NSString.class] ||
            !([space[@"type"] isEqual:@0] || [space[@"type"] isEqual:@4])) continue;
        found = YES;
        if (spaceHasImage(display, uuid, image.path)) continue;
        NSDictionary *picture = @{@"ImageFilePath": image.path, @"Placement": @"Crop"};
        DesktopPictureSetDisplayForSpace(display, (__bridge CFDictionaryRef)picture, 0, 0, (__bridge CFStringRef)uuid);
        [written addObject:uuid];
    }
    if (!written.count) return found;

    // WallpaperAgent acknowledges per-Space writes asynchronously.
    for (int attempt = 0; attempt < 10; attempt++) {
        [NSThread sleepForTimeInterval:0.1];
        for (NSString *uuid in written.copy) {
            if (spaceHasImage(display, uuid, image.path)) [written removeObject:uuid];
        }
        if (!written.count) return YES;
    }
    NSLog(@"Wallpaper %@ not confirmed on display %u for Spaces %@", image.lastPathComponent, display, written);
    return NO;
}

static NSDictionary<NSString *, NSURL *> *imagesByStem(NSURL *directory) {
    NSMutableDictionary *images = [NSMutableDictionary dictionary];
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtURL:directory includingPropertiesForKeys:nil
                                                                    options:NSDirectoryEnumerationSkipsHiddenFiles error:NULL];
    for (NSURL *file in files) {
        if (!file.hasDirectoryPath && [@[@"jpg", @"jpeg", @"png"] containsObject:file.pathExtension.lowercaseString]) {
            images[file.URLByDeletingPathExtension.lastPathComponent] = file;
        }
    }
    return images;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 2) return 1;
        NSURL *root = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
        NSDictionary *horizontal = imagesByStem([root URLByAppendingPathComponent:@"horizontal"]);
        NSDictionary *vertical = imagesByStem([root URLByAppendingPathComponent:@"vertical"]);
        NSMutableArray<NSString *> *names = [NSMutableArray array];
        for (NSString *name in horizontal) {
            if (vertical[name]) [names addObject:name];
        }
        uint32_t count = (uint32_t)names.count;
        if (count == 0) {
            NSLog(@"No matching wallpapers in %@", root.path);
            return 1;
        }
        __block uint32_t index = arc4random_uniform(count);

        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyProhibited];
        void (^apply)(void) = ^{
            NSArray *groups = managedDisplays();
            NSWorkspace *workspace = NSWorkspace.sharedWorkspace;
            for (NSScreen *screen in NSScreen.screens) {
                NSSize size = screen.frame.size;
                BOOL portrait = size.height > size.width;
                NSURL *image = (portrait ? vertical : horizontal)[names[index]];
                CGDirectDisplayID display = [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
                if (applyToSpaces(display, spacesForDisplay(groups, display), image)) continue;
                if ([image isEqual:[workspace desktopImageURLForScreen:screen]]) continue;
                NSError *error = nil;
                if (![workspace setDesktopImageURL:image forScreen:screen options:@{} error:&error]) {
                    NSLog(@"Wallpaper %@ on %@: %@", image.lastPathComponent, screen.localizedName, error);
                }
            }
        };

        [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidChangeScreenParametersNotification
                                                        object:nil queue:nil usingBlock:^(NSNotification *note) { apply(); }];
        [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceActiveSpaceDidChangeNotification
                                                                     object:nil queue:nil usingBlock:^(NSNotification *note) { apply(); }];
        [NSTimer scheduledTimerWithTimeInterval:1800 repeats:YES block:^(NSTimer *timer) {
            index = (index + 1 + arc4random_uniform(count - 1)) % count;
            apply();
        }];
        apply();
        [app run];
    }
    return 0;
}
