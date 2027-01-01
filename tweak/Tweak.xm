#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>

static NSString * const kSilecWorkerURL = @"https://seller-silec.hk5ypn8wvy-437.workers.dev/";
static NSString * const kSilecDefaultsKey = @"silec.key.verified";
static BOOL gSilecPromptVisible = NO;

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
    [content addScriptMessageHandler:self name:@"silecEnter"];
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
    if ([message.name isEqualToString:@"silecEnter"]) {
        if ([NSUserDefaults.standardUserDefaults boolForKey:kSilecDefaultsKey]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self dismissViewControllerAnimated:YES completion:^{ gSilecPromptVisible = NO; }];
            });
        }
        return;
    }
    if (![message.name isEqualToString:@"silecAuth"]) return;
    if (![message.body isKindOfClass:NSDictionary.class] || ![message.body[@"ok"] boolValue]) return;
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:kSilecDefaultsKey];
    [NSUserDefaults.standardUserDefaults synchronize];
}

- (void)showEnterAppButton {
    // Keep the verified screen visible until the user explicitly enters the app.
    [self.webView removeFromSuperview];
    self.webView = nil;

    self.view.backgroundColor = [UIColor colorWithRed:9.0/255.0 green:4.0/255.0 blue:20.0/255.0 alpha:1.0];

    UILabel *title = [UILabel new];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"KEY XÁC THỰC THÀNH CÔNG";
    title.textColor = [UIColor colorWithRed:0.35 green:1.0 blue:0.62 alpha:1.0];
    title.font = [UIFont boldSystemFontOfSize:20.0];
    title.textAlignment = NSTextAlignmentCenter;
    title.numberOfLines = 0;
    [self.view addSubview:title];

    UIButton *enterButton = [UIButton buttonWithType:UIButtonTypeSystem];
    enterButton.translatesAutoresizingMaskIntoConstraints = NO;
    enterButton.backgroundColor = [UIColor colorWithRed:0.43 green:0.20 blue:0.92 alpha:1.0];
    enterButton.layer.cornerRadius = 14.0;
    enterButton.clipsToBounds = YES;
    [enterButton setTitle:@"VÀO APP" forState:UIControlStateNormal];
    [enterButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    enterButton.titleLabel.font = [UIFont boldSystemFontOfSize:18.0];
    [enterButton addTarget:self action:@selector(enterAppTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:enterButton];

    [NSLayoutConstraint activateConstraints:@[
        [title.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [title.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-42.0],
        [title.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [title.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-24.0],
        [enterButton.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:28.0],
        [enterButton.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [enterButton.widthAnchor constraintEqualToConstant:220.0],
        [enterButton.heightAnchor constraintEqualToConstant:54.0]
    ]];
}

- (void)enterAppTapped {
    [self dismissViewControllerAnimated:YES completion:^{
        gSilecPromptVisible = NO;
    }];
}

- (void)dealloc {
    [_webView.configuration.userContentController removeScriptMessageHandlerForName:@"silecAuth"];
    [_webView.configuration.userContentController removeScriptMessageHandlerForName:@"silecEnter"];
}
@end

static UIViewController *SilecTopController(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ((scene.activationState != UISceneActivationStateForegroundActive && scene.activationState != UISceneActivationStateForegroundInactive) || ![scene isKindOfClass:UIWindowScene.class]) continue;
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
        UIViewController *top = SilecTopController();
        if (!top || top.isBeingPresented || top.isBeingDismissed || top.presentedViewController) {
            SilecSchedulePrompt(attempt + 1);
            return;
        }
        SilecShowPrompt();
    });
}

static void SilecShowPrompt(void) {
    if (gSilecPromptVisible || [NSUserDefaults.standardUserDefaults boolForKey:kSilecDefaultsKey]) return;
    UIViewController *top = SilecTopController();
    if (!top || top.presentedViewController) { SilecSchedulePrompt(1); return; }
    gSilecPromptVisible = YES;
    SilecAuthController *auth = [SilecAuthController new];
    auth.modalPresentationStyle = UIModalPresentationFullScreen;
    [top presentViewController:auth animated:NO completion:nil];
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
