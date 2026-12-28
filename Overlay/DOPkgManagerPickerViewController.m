#import "DOPkgManagerPickerViewController.h"
#import "DOEnvironmentManager.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <libjailbreak/util.h>

static NSString *const TrollminusAppRoot = @"/var/jb/Applications";

@interface DOPkgManagerPickerViewController () <UIDocumentPickerDelegate>
@end

@implementation DOPkgManagerPickerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Trollminus Apps";
    self.view.backgroundColor = UIColor.systemBackgroundColor;

    UIButton *install = [UIButton buttonWithType:UIButtonTypeSystem];
    [install setTitle:@"Install IPA to /var/jb/Applications" forState:UIControlStateNormal];
    install.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    [install addTarget:self action:@selector(selectIPA) forControlEvents:UIControlEventTouchUpInside];
    install.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *remove = [UIButton buttonWithType:UIButtonTypeSystem];
    [remove setTitle:@"Uninstall rootless app" forState:UIControlStateNormal];
    [remove addTarget:self action:@selector(requestUninstall) forControlEvents:UIControlEventTouchUpInside];
    remove.translatesAutoresizingMaskIntoConstraints = NO;

    [self.view addSubview:install];
    [self.view addSubview:remove];
    [NSLayoutConstraint activateConstraints:@[
        [install.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [install.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-24],
        [remove.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [remove.topAnchor constraintEqualToAnchor:install.bottomAnchor constant:20]
    ]];
}

- (BOOL)runRootShell:(NSString *)command error:(NSError **)error {
    __block int status = -1;
    [[DOEnvironmentManager sharedManager] runAsRoot:^{
        [[DOEnvironmentManager sharedManager] runUnsandboxed:^{
            status = exec_cmd_root("/var/jb/bin/sh", "-c", command.UTF8String, NULL);
        }];
    }];
    if (status != 0 && error) {
        *error = [NSError errorWithDomain:@"Trollminus" code:status
                                  userInfo:@{NSLocalizedDescriptionKey:
                                      [NSString stringWithFormat:@"Command failed (%d)", status]}];
    }
    return status == 0;
}

- (void)selectIPA {
    UIDocumentPickerViewController *picker =
        [[UIDocumentPickerViewController alloc]
            initForOpeningContentTypes:@[[UTType typeWithFilenameExtension:@"ipa"]]];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller
 didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;

    NSString *staging = [NSString stringWithFormat:@"/var/tmp/trollminus-%u", arc4random()];
    NSString *quotedIPA = [url.path stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"];
    NSString *quotedStaging = [staging stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"];
    NSString *command = [NSString stringWithFormat:
        @"mkdir -p '%@' '%@' && unzip -q '%@' -d '%@' && "
         "app=$(find '%@/Payload' -maxdepth 1 -name '*.app' -print -quit) && "
         "test -n \"$app\" && mkdir -p '%@' && "
         "rm -rf '%@/$(basename \"$app\")' && "
         "cp -R \"$app\" '%@/' && uicache -a && rm -rf '%@'",
         quotedStaging, TrollminusAppRoot, quotedIPA, quotedStaging,
         quotedStaging, TrollminusAppRoot, TrollminusAppRoot,
         TrollminusAppRoot, quotedStaging];

    NSError *error = nil;
    BOOL success = [self runRootShell:command error:&error];
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:success ? @"Installed" : @"Install failed"
                                            message:success ?
        @"The app is registered under /var/jb/Applications." :
        (error.localizedDescription ?: @"Installation failed.")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK"
                                               style:UIAlertActionStyleDefault
                                             handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)requestUninstall {
    UIAlertController *input =
        [UIAlertController alertControllerWithTitle:@"Uninstall rootless app"
                                            message:@"Enter the app bundle identifier."
                                     preferredStyle:UIAlertControllerStyleAlert];
    [input addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"com.example.app";
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    __weak typeof(self) weakSelf = self;
    [input addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                               style:UIAlertActionStyleCancel
                                             handler:nil]];
    [input addAction:[UIAlertAction actionWithTitle:@"Uninstall"
                                               style:UIAlertActionStyleDestructive
                                             handler:^(UIAlertAction *action) {
        NSString *bundleID = input.textFields.firstObject.text ?: @"";
        NSString *quotedID = [bundleID stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"];
        NSString *command = [NSString stringWithFormat:
            @"app=$(find '%@' -maxdepth 2 -name Info.plist -exec sh -c "
             "'/usr/libexec/PlistBuddy -c \"Print :CFBundleIdentifier\" \"$1\" 2>/dev/null | "
             "grep -qxF \"%sandbox\" && dirname \"$1\"' sh {} \\; -print -quit); "
             "test -n \"$app\" && uicache -u \"$app\" && rm -rf \"$app\"",
             TrollminusAppRoot, quotedID];
        NSError *error = nil;
        BOOL success = [weakSelf runRootShell:command error:&error];
        UIAlertController *result =
            [UIAlertController alertControllerWithTitle:success ? @"Uninstalled" : @"Uninstall failed"
                                                message:success ?
            @"The app was removed from /var/jb/Applications." :
            (error.localizedDescription ?: @"App not found.")
                                         preferredStyle:UIAlertControllerStyleAlert];
        [result addAction:[UIAlertAction actionWithTitle:@"OK"
                                                   style:UIAlertActionStyleDefault
                                                 handler:nil]];
        [weakSelf presentViewController:result animated:YES completion:nil];
    }]];
    [self presentViewController:input animated:YES completion:nil];
}

@end
