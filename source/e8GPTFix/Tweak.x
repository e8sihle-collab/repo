#import <UIKit/UIKit.h>
#import <SafariServices/SafariServices.h>
#import <WebKit/WebKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach/mach.h>
#import <mach/vm_map.h>
#import <libkern/OSCacheControl.h>
#import <dlfcn.h>
#import <string.h>
#import <stdint.h>

static NSString *const EHWebTools = @"EHGPTFix.WebTools";
static NSString *const EHEnabled = @"EHGPTFix.Enabled";
static NSString *const EHExperimental = @"EHGPTFix.Experimental.v5";
static NSString *const EHHideUpdate = @"EHGPTFix.HideUpdate.v5";
static NSString *const EHStatusLog = @"EHGPTFix.StatusLog";
static NSString *EHState = @"Not checked";
static char EHSeen, EHGesture;
static BOOL EHSessionEnabled, EHRecoveryActive;
static dispatch_queue_t EHQueue;
static NSUserDefaults *EHPrefs(void) { return NSUserDefaults.standardUserDefaults; }
static NSString *EHLogPath(void) {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [docs stringByAppendingPathComponent:@"EHGPTFix.log"];
}
static void EHLog(NSString *s) {
    NSLog(@"[EHGPTFix] %@", s);
    if (!EHQueue) return;
    dispatch_async(EHQueue, ^{
        NSString *p = EHLogPath(); if (!p) return;
        NSData *line = [[NSString stringWithFormat:@"%@ %@\n", NSDate.date, s] dataUsingEncoding:NSUTF8StringEncoding];
        NSFileManager *fm = NSFileManager.defaultManager;
        unsigned long long size = [fm attributesOfItemAtPath:p error:NULL].fileSize;
        if (size > 131072) [fm removeItemAtPath:p error:nil];
        if (![fm fileExistsAtPath:p]) { [line writeToFile:p atomically:YES]; return; }
        NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:p];
        @try { [h seekToEndOfFile]; [h writeData:line]; } @catch (__unused NSException *e) {} @finally { [h closeFile]; }
    });
}
static void EHSetState(NSString *s) { EHState = [s copy]; EHLog(s); }

// Exact framework UUID from ChatGPT 1.2024.348, build 12643679358.
static const uint8_t EHUUID[16] = {0x6c,0x4e,0x0d,0x57,0xe8,0xa1,0x33,0x5f,0x89,0x1e,0xd9,0x89,0xd8,0xac,0x3f,0xa2};
static const uint32_t EHOffset = 0x10514f4;
static const uint32_t EHOriginal = 0xd4200020;
// B to existing next-iteration block 0x10513b8; not a NOP or global trap hook.
static const uint32_t EHReplacement = 0x17ffffb1;
static BOOL EHMatch(const struct mach_header_64 *h, intptr_t slide, uintptr_t *address) {
    if (!h || h->magic != MH_MAGIC_64 || h->cputype != CPU_TYPE_ARM64) return NO;
    const uint8_t *p = (const uint8_t *)(h + 1), *end = p + h->sizeofcmds;
    BOOL uuid = NO, text = NO; uintptr_t target = (uintptr_t)h + EHOffset;
    for (uint32_t i=0; i<h->ncmds; i++) {
        if ((size_t)(end-p) < sizeof(struct load_command)) return NO;
        const struct load_command *lc = (const void *)p;
        if (lc->cmdsize < sizeof(*lc) || lc->cmdsize > (size_t)(end-p)) return NO;
        if (lc->cmd == LC_UUID && lc->cmdsize >= sizeof(struct uuid_command))
            uuid = memcmp(((const struct uuid_command *)p)->uuid, EHUUID, 16) == 0;
        if (lc->cmd == LC_SEGMENT_64 && lc->cmdsize >= sizeof(struct segment_command_64)) {
            const struct segment_command_64 *s = (const void *)p;
            uintptr_t start = (uintptr_t)(s->vmaddr + slide);
            if (!strncmp(s->segname,"__TEXT",16) && (s->initprot & VM_PROT_EXECUTE) && target >= start+8 && target+4 <= start+s->vmsize) text = YES;
        }
        p += lc->cmdsize;
    }
    if (uuid && text) *address = target;
    return uuid && text;
}
// Prepare a private executable page, then atomically replace the original mapping.
// No permanent file edits, no signal handlers, no writable-executable page requested.
static BOOL EHPatch(uintptr_t address) {
    uint32_t *word = (uint32_t *)address;
    if (word[-2] != 0x942e7472 || word[-1] != 0x3707f653 || *word != EHOriginal) {
        EHSetState(@"Skipped: instruction fingerprint mismatch"); return NO;
    }
    typedef void (*HookMemory)(void *, const void *, size_t);
    HookMemory hook = (HookMemory)dlsym(RTLD_DEFAULT, "MSHookMemory");
    if (hook) {
        hook(word, &EHReplacement, sizeof(EHReplacement));
        sys_icache_invalidate(word, sizeof(EHReplacement));
    } else {
        mach_port_t task = mach_task_self();
        vm_size_t pageSize = vm_page_size;
        vm_address_t page = (vm_address_t)address & ~(pageSize-1), copy = 0;
        kern_return_t kr = vm_allocate(task, &copy, pageSize, VM_FLAGS_ANYWHERE);
        if (kr != KERN_SUCCESS) { EHSetState(@"Skipped: temporary page allocation failed"); return NO; }
        memcpy((void *)(uintptr_t)copy, (const void *)(uintptr_t)page, (size_t)pageSize);
        memcpy((void *)(uintptr_t)(copy + address-page), &EHReplacement, sizeof(EHReplacement));
        sys_icache_invalidate((void *)(uintptr_t)copy, (size_t)pageSize);
        kr = vm_protect(task, copy, pageSize, FALSE, VM_PROT_READ|VM_PROT_EXECUTE);
        if (kr == KERN_SUCCESS) {
            vm_address_t dest = page;
            vm_prot_t cur = 0, max = 0;
            kr = vm_remap(task, &dest, pageSize, 0, VM_FLAGS_FIXED|VM_FLAGS_OVERWRITE, task, copy, TRUE, &cur, &max, VM_INHERIT_COPY);
        }
        vm_deallocate(task, copy, pageSize);
        if (kr != KERN_SUCCESS) { EHSetState([NSString stringWithFormat:@"Skipped: patch backend denied (%d)", kr]); return NO; }
        sys_icache_invalidate(word, sizeof(EHReplacement));
    }
    if (*word != EHReplacement) { EHSetState(@"Skipped: patch readback failed"); return NO; }
    EHRecoveryActive = YES; EHSetState(@"Experimental recovery active (exact UUID and instruction match)"); return YES;
}
static void EHCheckPatch(void) {
    if (![EHPrefs() boolForKey:EHExperimental]) { EHSetState(@"Diagnostics only; experimental recovery disabled"); return; }
    NSDictionary *info = NSBundle.mainBundle.infoDictionary;
    if (![info[@"CFBundleShortVersionString"] isEqual:@"1.2024.348"] || ![info[@"CFBundleVersion"] isEqual:@"12643679358"]) { EHSetState(@"Skipped: unsupported app version/build"); return; }
    for (uint32_t i=0; i<_dyld_image_count(); i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name || !strstr(name,"/ChatGPT.framework/ChatGPT")) continue;
        uintptr_t address = 0;
        if (!EHMatch((const struct mach_header_64 *)_dyld_get_image_header(i), _dyld_get_image_vmaddr_slide(i), &address)) { EHSetState(@"Skipped: unsupported framework UUID/layout"); return; }
        EHPatch(address); return;
    }
    EHSetState(@"Skipped: framework not loaded at initialization");
}

static BOOL EHOfficialHost(NSString *host) {
    host = host.lowercaseString;
    return [host isEqualToString:@"chatgpt.com"] || [host hasSuffix:@".chatgpt.com"] || [host isEqualToString:@"openai.com"] || [host hasSuffix:@".openai.com"];
}
static void EHObserveResponse(NSHTTPURLResponse *r, NSInteger code) {
    if (!EHSessionEnabled || ![EHPrefs() boolForKey:EHStatusLog] || code < 400 || !EHOfficialHost(r.URL.host)) return;
    @synchronized (r) {
        if (objc_getAssociatedObject(r, &EHSeen)) return;
        objc_setAssociatedObject(r, &EHSeen, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    EHLog([NSString stringWithFormat:@"HTTP %ld (OpenAI host; no request data recorded)", (long)code]);
}
static UIViewController *EHTop(UIWindow *w) {
    UIViewController *v = w.rootViewController;
    while (v.presentedViewController && !v.presentedViewController.isBeingDismissed) v = v.presentedViewController;
    return v;
}
static UIImage *EHIcon(void) {
    NSString *p = @"/var/jb/Library/Application Support/EHGPTFix/icon.png";
    UIImage *icon = [UIImage imageWithContentsOfFile:p];
    return icon ?: [UIImage systemImageNamed:@"wrench.and.screwdriver.fill"];
}
// Official web pages only; no native session tokens are copied into WebKit.
@interface EHWebController : UIViewController <WKNavigationDelegate, WKUIDelegate>
@property(nonatomic,strong) WKWebView *web;
@property(nonatomic,strong) NSURL *startURL;
@property(nonatomic,strong) UIProgressView *progress;
@property(nonatomic,strong) UILabel *notice;
@property(nonatomic,strong) UIBarButtonItem *backItem;
@property(nonatomic,strong) UIBarButtonItem *forwardItem;
@end
@implementation EHWebController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.title = @"ChatGPT Web";
    WKWebViewConfiguration *config = [WKWebViewConfiguration new];
    config.websiteDataStore = WKWebsiteDataStore.defaultDataStore;
    config.allowsInlineMediaPlayback = YES;
    self.web = [[WKWebView alloc] initWithFrame:CGRectZero configuration:config];
    self.web.navigationDelegate = self;
    self.web.UIDelegate = self;
    self.web.allowsBackForwardNavigationGestures = YES;
    self.web.translatesAutoresizingMaskIntoConstraints = NO;
    self.progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleBar];
    self.progress.translatesAutoresizingMaskIntoConstraints = NO;
    self.notice = [UILabel new];
    self.notice.translatesAutoresizingMaskIntoConstraints = NO;
    self.notice.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.notice.textColor = UIColor.secondaryLabelColor;
    self.notice.numberOfLines = 0;
    self.notice.textAlignment = NSTextAlignmentCenter;
    self.notice.text = @"Official website · separate web session";
    [self.view addSubview:self.web]; [self.view addSubview:self.progress]; [self.view addSubview:self.notice];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.notice.topAnchor constraintEqualToAnchor:safe.topAnchor constant:6],
        [self.notice.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [self.notice.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [self.progress.topAnchor constraintEqualToAnchor:self.notice.bottomAnchor constant:6],
        [self.progress.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.progress.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.web.topAnchor constraintEqualToAnchor:self.progress.bottomAnchor],
        [self.web.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.web.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.web.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]
    ]];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closeWeb)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadWeb)];
    self.backItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"chevron.left"] style:UIBarButtonItemStylePlain target:self action:@selector(backWeb)];
    self.forwardItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"] style:UIBarButtonItemStylePlain target:self action:@selector(forwardWeb)];
    UIBarButtonItem *home = [[UIBarButtonItem alloc] initWithTitle:@"Home" style:UIBarButtonItemStylePlain target:self action:@selector(homeWeb)];
    UIBarButtonItem *space = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    self.toolbarItems = @[self.backItem,self.forwardItem,space,home];
    [self.navigationController setToolbarHidden:NO animated:NO];
    self.backItem.enabled = NO; self.forwardItem.enabled = NO;
    [self.web loadRequest:[NSURLRequest requestWithURL:self.startURL ?: [NSURL URLWithString:@"https://chatgpt.com/"]]];
}
- (void)closeWeb { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)reloadWeb { if (self.web.URL) [self.web reload]; else [self homeWeb]; }
- (void)backWeb { if (self.web.canGoBack) [self.web goBack]; }
- (void)forwardWeb { if (self.web.canGoForward) [self.web goForward]; }
- (void)homeWeb { [self.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"https://chatgpt.com/"]]]; }
- (void)refreshControls { self.backItem.enabled=self.web.canGoBack; self.forwardItem.enabled=self.web.canGoForward; }
- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    self.progress.hidden=NO; [self.progress setProgress:0.2 animated:NO];
    self.notice.text=@"Loading official website…";
}
- (void)webView:(WKWebView *)webView didCommitNavigation:(WKNavigation *)navigation { [self.progress setProgress:0.6 animated:YES]; }
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    self.progress.hidden=YES; [self refreshControls];
    self.notice.text=[NSString stringWithFormat:@"%@ · separate web session",webView.URL.host ?: @"Website"];
}
- (void)showFailure:(NSError *)error {
    if (error.code==NSURLErrorCancelled) return;
    self.progress.hidden=YES; [self refreshControls];
    self.notice.text=@"Page unavailable. Try refresh or Home. iOS 16 web support may be limited.";
    EHLog([NSString stringWithFormat:@"Web navigation failed (%ld)",(long)error.code]);
}
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error { [self showFailure:error]; }
- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error { [self showFailure:error]; }
- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action decisionHandler:(void (^)(WKNavigationActionPolicy))handler {
    NSString *scheme=action.request.URL.scheme.lowercaseString;
    // Do not launch external apps or custom URL schemes automatically.
    if ([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"about"] || [scheme isEqualToString:@"blob"]) { handler(WKNavigationActionPolicyAllow); return; }
    handler(WKNavigationActionPolicyCancel);
}
- (void)webView:(WKWebView *)webView decidePolicyForNavigationResponse:(WKNavigationResponse *)response decisionHandler:(void (^)(WKNavigationResponsePolicy))handler {
    if (response.isForMainFrame && [response.response isKindOfClass:NSHTTPURLResponse.class]) {
        NSInteger code=((NSHTTPURLResponse *)response.response).statusCode;
        if (code>=400) {
            EHLog([NSString stringWithFormat:@"Web main page HTTP %ld",(long)code]);
            self.progress.hidden=YES;
            self.notice.text=[NSString stringWithFormat:@"HTTP %ld · use Home or refresh",(long)code];
            handler(WKNavigationResponsePolicyCancel); return;
        }
    }
    handler(WKNavigationResponsePolicyAllow);
}
- (WKWebView *)webView:(WKWebView *)webView createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration forNavigationAction:(WKNavigationAction *)action windowFeatures:(WKWindowFeatures *)features {
    if (!action.targetFrame && [action.request.URL.scheme.lowercaseString isEqualToString:@"https"]) [webView loadRequest:action.request];
    return nil;
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    self.progress.hidden=YES; self.notice.text=@"Web content stopped. Tap refresh to retry."; EHLog(@"Web content process terminated");
}
@end
static void EHOpenWeb(UIWindow *w, NSURL *url) {
    UIViewController *top=EHTop(w);
    if (!top || [top isKindOfClass:UIAlertController.class] || ([top isKindOfClass:UINavigationController.class] && [((UINavigationController *)top).topViewController isKindOfClass:EHWebController.class])) return;
    EHWebController *web=[EHWebController new]; web.startURL=url;
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:web];
    nav.modalPresentationStyle=UIModalPresentationFullScreen;
    [top presentViewController:nav animated:YES completion:nil];
}

@interface EHPanel : NSObject
+ (instancetype)shared;
- (void)open:(UILongPressGestureRecognizer *)g;
- (void)tap:(UIButton *)sender;
- (void)showInWindow:(UIWindow *)w;
- (void)showWebTools:(UIWindow *)w;
@end
@implementation EHPanel
+ (instancetype)shared { static EHPanel *v; static dispatch_once_t once; dispatch_once(&once, ^{v=[EHPanel new];}); return v; }
- (void)open:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    [self showInWindow:(UIWindow *)g.view];
}
- (void)tap:(UIButton *)sender { [self showInWindow:sender.window]; }
- (void)showWebTools:(UIWindow *)w {
    if (!EHSessionEnabled || ![EHPrefs() boolForKey:EHWebTools]) return;
    UIViewController *v=EHTop(w);
    if (!v || [v isKindOfClass:UIAlertController.class]) return;
    UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"Hybrid Mode" message:@"Open official web features inside ChatGPT. Sign in separately if requested. Voice depends on web availability and microphone permission." preferredStyle:UIAlertControllerStyleAlert];
    NSArray *items=@[@[@"ChatGPT / Web search",@"https://chatgpt.com/"], @[@"Explore GPTs",@"https://chatgpt.com/gpts"], @[@"Apps & plugins (web)",@"https://chatgpt.com/"], @[@"Voice / Live (web)",@"https://chatgpt.com/"]];
    for (NSArray *item in items) {
        [menu addAction:[UIAlertAction actionWithTitle:item[0] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ EHOpenWeb(w,[NSURL URLWithString:item[1]]); });
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
    [v presentViewController:menu animated:YES completion:nil];
}
- (void)showInWindow:(UIWindow *)w {
    UIViewController *v = EHTop(w); if (!v || [v isKindOfClass:UIAlertController.class]) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"e8GPT Fix · Settings" message:[NSString stringWithFormat:@"%@\n\nExperimental recovery can skip a failed collection entry. Changes take effect after relaunch.", EHState] preferredStyle:UIAlertControllerStyleAlert];
    BOOL web = [EHPrefs() boolForKey:EHWebTools];
    if (EHSessionEnabled && web) {
        [a addAction:[UIAlertAction actionWithTitle:@"Hybrid Mode · Web tools" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self showWebTools:w]; });
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:web?@"Turn web tools OFF":@"Turn web tools ON" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        [EHPrefs() setBool:!web forKey:EHWebTools];
    }]];
    BOOL master = [EHPrefs() boolForKey:EHEnabled];
    [a addAction:[UIAlertAction actionWithTitle:master?@"Turn tweak OFF (relaunch)":@"Turn tweak ON (relaunch)" style:master?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){ [EHPrefs() setBool:!master forKey:EHEnabled]; EHLog(@"Master preference changed; relaunch required"); }]];
    BOOL enabled = [EHPrefs() boolForKey:EHExperimental];
    [a addAction:[UIAlertAction actionWithTitle:enabled?@"Disable recovery (relaunch)":@"Enable experimental recovery" style:enabled?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){ [EHPrefs() setBool:!enabled forKey:EHExperimental]; }]];
    BOOL hide = [EHPrefs() boolForKey:EHHideUpdate];
    [a addAction:[UIAlertAction actionWithTitle:hide?@"Show update reminders":@"Hide optional update reminders" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){[EHPrefs() setBool:!hide forKey:EHHideUpdate];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Export diagnostic log" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        dispatch_async(EHQueue, ^{ NSData *data = [NSData dataWithContentsOfFile:EHLogPath()]; dispatch_async(dispatch_get_main_queue(), ^{
            NSString *export = [NSTemporaryDirectory() stringByAppendingPathComponent:@"EHGPTFix-export.txt"];
            if (![(data ?: [@"No diagnostics yet." dataUsingEncoding:NSUTF8StringEncoding]) writeToFile:export atomically:YES]) return;
            UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[[NSURL fileURLWithPath:export]] applicationActivities:nil];
            UIViewController *top = EHTop(w); share.popoverPresentationController.sourceView = top.view; share.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(top.view.bounds), CGRectGetMidY(top.view.bounds),1,1); [top presentViewController:share animated:YES completion:nil];
        }); });
    }]];
    BOOL log = [EHPrefs() boolForKey:EHStatusLog];
    [a addAction:[UIAlertAction actionWithTitle:log?@"Disable HTTP diagnostics":@"Enable HTTP diagnostics" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){[EHPrefs() setBool:!log forKey:EHStatusLog];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
    // Package artwork is also included for Sileo.
    (void)EHIcon();
    [v presentViewController:a animated:YES completion:nil];
}
@end
static void EHAttach(UIWindow *w) {
    if (!w || w.windowLevel != UIWindowLevelNormal || !w.rootViewController || objc_getAssociatedObject(w,&EHGesture)) return;
    UILongPressGestureRecognizer *g = [[UILongPressGestureRecognizer alloc] initWithTarget:EHPanel.shared action:@selector(open:)];
    g.numberOfTouchesRequired = 3; g.minimumPressDuration = 0.8; g.cancelsTouchesInView = NO;
    [w addGestureRecognizer:g]; objc_setAssociatedObject(w,&EHGesture,g,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.accessibilityLabel = @"e8GPT Fix settings";
    button.accessibilityValue = EHSessionEnabled ? (EHRecoveryActive ? @"Recovery active" : @"Diagnostics active") : @"Off";
    button.accessibilityHint = @"Tap to open tweak preferences";
    UIView *dot = [[UIView alloc] initWithFrame:CGRectZero];
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    dot.userInteractionEnabled = NO;
    dot.backgroundColor = !EHSessionEnabled ? UIColor.systemGrayColor : (EHRecoveryActive ? UIColor.systemGreenColor : UIColor.systemOrangeColor);
    dot.layer.cornerRadius = 3.5;
    [button addSubview:dot];
    [button addTarget:EHPanel.shared action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
    [w addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.trailingAnchor constraintEqualToAnchor:w.safeAreaLayoutGuide.trailingAnchor constant:-2],
        [button.topAnchor constraintEqualToAnchor:w.safeAreaLayoutGuide.topAnchor constant:1],
        [button.widthAnchor constraintEqualToConstant:24], [button.heightAnchor constraintEqualToConstant:24],
        [dot.centerXAnchor constraintEqualToAnchor:button.centerXAnchor], [dot.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        [dot.widthAnchor constraintEqualToConstant:7], [dot.heightAnchor constraintEqualToConstant:7]
    ]];
}
static BOOL EHOptionalUpdate(UIAlertController *a) {
    if (!EHSessionEnabled || ![EHPrefs() boolForKey:EHHideUpdate] || a.preferredStyle != UIAlertControllerStyleAlert) return NO;
    NSString *t = [NSString stringWithFormat:@"%@ %@", a.title ?: @"", a.message ?: @""].lowercaseString;
    if ([t containsString:@"required"] || [t containsString:@"must update"] || [t containsString:@"need to update"] || [t containsString:@"no longer supported"]) return NO;
    BOOL update = [t containsString:@"update available"] || [t containsString:@"new version"] || [t containsString:@"update chatgpt"];
    if (!update) return NO;
    BOOL later = NO, upgrade = NO;
    for (UIAlertAction *action in a.actions) {
        NSString *s = action.title.lowercaseString;
        if (action.style == UIAlertActionStyleCancel && ([s isEqualToString:@"not now"] || [s isEqualToString:@"later"])) later = YES;
        if ([s isEqualToString:@"update"] || [s isEqualToString:@"update now"]) upgrade = YES;
    }
    return later && upgrade;
}
%hook NSHTTPURLResponse
- (NSInteger)statusCode { NSInteger code = %orig; EHObserveResponse(self,code); return code; }
%end
%hook UIWindow
- (void)makeKeyAndVisible { %orig; EHAttach(self); }
%end
%hook UIViewController
- (void)presentViewController:(UIViewController *)vc animated:(BOOL)animated completion:(void (^)(void))completion {
    if ([vc isKindOfClass:UIAlertController.class] && EHOptionalUpdate((UIAlertController *)vc)) {
        // Do not suppress or intercept the original app callback. Present the prompt normally
        // if it has any private behavior; users can select Later themselves.
        EHLog(@"Optional update alert detected");
        // UIKit has no public API to invoke the original cancel action. Suppressing presentation
        // could strand the app, so only suppress clearly optional presentation after user opt-in.
        if (completion) { %orig; return; }
        EHLog(@"Optional update alert hidden (no presentation completion)");
        return;
    }
    %orig;
}
%end
%ctor {
    @autoreleasepool {
        if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.openai.chat"]) return;
        EHQueue = dispatch_queue_create("com.ehgpt.fix.log", DISPATCH_QUEUE_SERIAL);
        [EHPrefs() registerDefaults:@{EHEnabled:@YES, EHWebTools:@YES, EHExperimental:@NO, EHHideUpdate:@NO, EHStatusLog:@YES}];
        EHLog(@"e8GPT Fix 0.4.0 beta 2 loaded");
        EHSessionEnabled = [EHPrefs() boolForKey:EHEnabled];
        if (EHSessionEnabled) EHCheckPatch(); else EHSetState(@"Tweak disabled; settings available");
        %init;
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n){
            for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) if ([scene isKindOfClass:UIWindowScene.class]) for (UIWindow *w in ((UIWindowScene *)scene).windows) if (w.isKeyWindow) EHAttach(w);
        }];
    }
}
