#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <Security/Security.h>

#ifndef SILEC_WORKER_URL
#define SILEC_WORKER_URL @"https://seller-silec.hk5ypn8wvy-437.workers.dev"
#endif

static NSString * const kSilecWorkerURL = SILEC_WORKER_URL;
static NSString * const kSilecDefaultsKey = @"silec.key.verified";
static NSString * const kSilecDeviceKey = @"silec.device.id";
static BOOL gSilecPromptVisible = NO;

static NSString *SilecDeviceID(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *value = [defaults stringForKey:kSilecDeviceKey];
    if (value.length) return value;
    value = NSUUID.UUID.UUIDString;
    [defaults setObject:value forKey:kSilecDeviceKey];
    [defaults synchronize];
    return value;
}

static UIViewController *SilecTopController(void) {
    UIWindow *window = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive) continue;
        if ([scene isKindOfClass:UIWindowScene.class]) {
            for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
                if (candidate.isKeyWindow) { window = candidate; break; }
            }
        }
        if (window) break;
    }
    UIViewController *vc = window.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

static void SilecShowPrompt(void);
static void SilecSchedulePrompt(NSUInteger attempt);

static void SilecVerify(NSString *key, void (^completion)(BOOL, NSString *)) {
    if (kSilecWorkerURL.length == 0) {
        completion(NO, @"Chưa cấu hình Worker URL trong bản build GitHub Actions.");
        return;
    }
    NSURL *url = [NSURL URLWithString:[kSilecWorkerURL stringByAppendingString:@"/api/verify"]];
    if (!url) { completion(NO, @"Worker URL không hợp lệ."); return; }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = @"POST";
    request.timeoutInterval = 20;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    NSDictionary *body = @{@"key": key, @"deviceId": SilecDeviceID()};
    request.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    [[[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error || !data) { completion(NO, error.localizedDescription ?: @"Không kết nối được máy chủ."); return; }
            NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            BOOL ok = [json[@"ok"] respondsToSelector:@selector(boolValue)] && [json[@"ok"] boolValue] && http.statusCode >= 200 && http.statusCode < 300;
            NSString *message = [json[@"message"] isKindOfClass:NSString.class] ? json[@"message"] : (ok ? @"Xác thực thành công." : @"KEY không hợp lệ hoặc đã hết hạn.");
            if (ok) {
                [NSUserDefaults.standardUserDefaults setBool:YES forKey:kSilecDefaultsKey];
                [NSUserDefaults.standardUserDefaults synchronize];
            }
            completion(ok, message);
        });
    }] resume];
}

static void SilecSchedulePrompt(NSUInteger attempt) {
    if (attempt > 60 || gSilecPromptVisible ||
        [NSUserDefaults.standardUserDefaults boolForKey:kSilecDefaultsKey]) return;

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) {
            SilecSchedulePrompt(attempt + 1);
            return;
        }
        UIViewController *top = SilecTopController();
        if (!top || top.isBeingPresented || top.presentedViewController) {
            SilecSchedulePrompt(attempt + 1);
            return;
        }
        SilecShowPrompt();
    });
}

static void SilecShowPrompt(void) {
    if (gSilecPromptVisible || [NSUserDefaults.standardUserDefaults boolForKey:kSilecDefaultsKey]) return;
    UIViewController *top = SilecTopController();
    if (!top || top.isBeingPresented || top.presentedViewController) {
        SilecSchedulePrompt(0);
        return;
    }
    gSilecPromptVisible = YES;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Si Lếc · Xác thực KEY" message:@"Nhập KEY để tiếp tục sử dụng ứng dụng." preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"Nhập KEY";
        field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    UIAlertAction *verify = [UIAlertAction actionWithTitle:@"Xác thực" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *key = alert.textFields.firstObject.text ?: @"";
        if (key.length == 0) { gSilecPromptVisible = NO; SilecShowPrompt(); return; }
        UIAlertController *loading = [UIAlertController alertControllerWithTitle:@"Si Lếc" message:@"Đang xác thực KEY..." preferredStyle:UIAlertControllerStyleAlert];
        [top presentViewController:loading animated:YES completion:nil];
        SilecVerify(key, ^(BOOL ok, NSString *message) {
            [loading dismissViewControllerAnimated:YES completion:^{
                gSilecPromptVisible = NO;
                if (ok) {
                    UIAlertController *done = [UIAlertController alertControllerWithTitle:@"✓ KEY hợp lệ" message:message preferredStyle:UIAlertControllerStyleAlert];
                    [done addAction:[UIAlertAction actionWithTitle:@"Tiếp tục" style:UIAlertActionStyleDefault handler:nil]];
                    [top presentViewController:done animated:YES completion:nil];
                } else {
                    UIAlertController *failed = [UIAlertController alertControllerWithTitle:@"Không thể xác thực" message:message preferredStyle:UIAlertControllerStyleAlert];
                    [failed addAction:[UIAlertAction actionWithTitle:@"Thử lại" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { SilecShowPrompt(); }]];
                    [top presentViewController:failed animated:YES completion:nil];
                }
            }];
        });
    }];
    [alert addAction:verify];
    [top presentViewController:alert animated:YES completion:nil];
}

%ctor {
    @autoreleasepool {
        if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.mobile.silecbanfile"]) return;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            SilecSchedulePrompt(0);
        }];
        dispatch_async(dispatch_get_main_queue(), ^{
            SilecSchedulePrompt(0);
        });
    }
}
