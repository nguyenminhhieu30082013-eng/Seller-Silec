#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>

static NSString * const kSilecWorkerURL = @"https://seller-silec.hk5ypn8wvy-437.workers.dev/";
static NSString * const kSilecDefaultsKey = @"silec.key.verified";
static BOOL gSilecPromptVisible = NO;
static UIWindow *gSilecAuthWindow = nil;
static __weak UIWindow *gSilecPreviousKeyWindow = nil;

@interface SilecAuthController : UIViewController <WKNavigationDelegate, WKScriptMessageHandler>
@property(nonatomic,strong) WKWebView *webView;
@end

@implementation SilecAuthController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:9.0/255.0 green:4.0/255.0 blue:20.0/255.0 alpha:1.0];

    WKWebViewConfiguration *configuration = [WKWebViewConfiguration new];
    WKUserContentController *content = [WKUserContentController new];
    [content addScriptMessageHandler:self name:@"silecAuth"];
    configuration.userContentController = content;

    self.webView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
    self.webView.translatesAutoresizingMaskIntoConstraints = NO;
    self.webView.navigationDelegate = self;
    self.webView.opaque = NO;
    self.webView.backgroundColor = self.view.backgroundColor;
    self.webView.scrollView.backgroundColor = self.view.backgroundColor;
    self.webView.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:self.webView];

    [NSLayoutConstraint activateConstraints:@[
        [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.webView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.webView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    NSURL *url = [NSURL URLWithString:kSilecWorkerURL];
    if (url) [self.webView loadRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30]];
}
- (void)userContentController:(WKUserContentController *)userContentController didReceiveScriptMessage:(WKScriptMessage *)message {
    if (![message.name isEqualToString:@"silecAuth"]) return;
    if (![message.body isKindOfClass:NSDictionary.class] || ![message.body[@"ok"] boolValue]) return;
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:kSilecDefaultsKey];
    [NSUserDefaults.standardUserDefaults synchronize];
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.webView.configuration.userContentController removeScriptMessageHandlerForName:@"silecAuth"];
        gSilecAuthWindow.hidden = YES;
        gSilecAuthWindow.rootViewController = nil;
        gSilecAuthWindow = nil;
        [gSilecPreviousKeyWindow makeKeyAndVisible];
        gSilecPreviousKeyWindow = nil;
        gSilecPromptVisible = NO;
    });
}
- (void)dealloc {
    [_webView.configuration.userContentController removeScriptMessageHandlerForName:@"silecAuth"];
}
@end

static UIViewController *SilecTopController(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive || ![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow || !window.rootViewController) continue;
            UIViewController *top = window.rootViewController;
            while (top.presentedViewController) top = top.presentedViewController;
            return top;
        }
    }
    return nil;
}

static void SilecShowPrompt(void);
static void SilecSchedulePrompt(NSUInteger attempt) {
    if (attempt > 120 || gSilecPromptVisible ||
        [NSUserDefaults.standardUserDefaults boolForKey:kSilecDefaultsKey]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) {
            SilecSchedulePrompt(attempt + 1);
            return;
        }
        BOOL hasActiveScene = NO;
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if ([scene isKindOfClass:UIWindowScene.class] && scene.activationState == UISceneActivationStateForegroundActive) {
                hasActiveScene = YES;
                break;
            }
        }
        if (!hasActiveScene) {
            SilecSchedulePrompt(attempt + 1);
            return;
        }
        SilecShowPrompt();
    });
}

static void SilecShowPrompt(void) {
    if (gSilecPromptVisible || [NSUserDefaults.standardUserDefaults boolForKey:kSilecDefaultsKey]) return;
    UIWindowScene *activeScene = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class] && scene.activationState == UISceneActivationStateForegroundActive) {
            activeScene = (UIWindowScene *)scene;
            break;
        }
    }
    if (!activeScene) { SilecSchedulePrompt(1); return; }

    gSilecPreviousKeyWindow = nil;
    for (UIWindow *window in activeScene.windows) {
        if (window.isKeyWindow) { gSilecPreviousKeyWindow = window; break; }
    }

    gSilecPromptVisible = YES;
    SilecAuthController *auth = [SilecAuthController new];
    gSilecAuthWindow = [[UIWindow alloc] initWithWindowScene:activeScene];
    gSilecAuthWindow.frame = activeScene.coordinateSpace.bounds;
    gSilecAuthWindow.windowLevel = UIWindowLevelAlert + 1;
    gSilecAuthWindow.rootViewController = auth;
    [gSilecAuthWindow makeKeyAndVisible];
}

%ctor {
    @autoreleasepool {
        if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.mobile.silecbanfile"]) return;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            SilecSchedulePrompt(0);
        }];
        dispatch_async(dispatch_get_main_queue(), ^{ SilecSchedulePrompt(0); });
    }
}
