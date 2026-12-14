#import <AppKit/AppKit.h>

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
            NSWorkspace *workspace = NSWorkspace.sharedWorkspace;
            for (NSScreen *screen in NSScreen.screens) {
                NSSize size = screen.frame.size;
                BOOL portrait = size.height > size.width;
                NSURL *image = (portrait ? vertical : horizontal)[names[index]];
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
