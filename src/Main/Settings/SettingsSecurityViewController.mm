//
//  SettingsAppearanceViewController.m
//  AniAnglia
//
//  Created by Toilettrauma on 10.04.2025.
//

#import <Foundation/Foundation.h>
#import "SettingsSecurityViewController.h"
#import "CustomTableViewCells.h"
#import "AppColor.h"
#import "AppDataController.h"
#import "AniSocialLists.h"
#import "TimeCvt.h"
#import "StringCvt.h"

@interface SettingsSecurityViewController () <UITableViewDataSource, UITableViewDelegate> {
    anixart::ProfilePreferenceStatus::Ptr _profile_preferences;
}
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, strong) AppSettingsDataController* settings_data_controller;
@property(nonatomic, retain) UITableView* content_table_view;
@end

@implementation SettingsSecurityViewController

-(void)viewDidLoad {
    [super viewDidLoad];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _settings_data_controller = [[AppDataController sharedInstance] getSettingsController];
    
    self.title=@"Приватность и аккаунт";
    [self preSetupLayout];
    [self loadProfilePreferences];
}
-(void)setup {
    _content_table_view = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    [_content_table_view registerClass:TransitionTableViewCell.class forCellReuseIdentifier:[TransitionTableViewCell getIdentifier]];
    [_content_table_view registerClass:PlainTableViewCell.class forCellReuseIdentifier:[PlainTableViewCell getIdentifier]];
    [_content_table_view registerClass:MenuTableViewCell.class forCellReuseIdentifier:[MenuTableViewCell getIdentifier]];
    _content_table_view.dataSource = self;
    _content_table_view.delegate = self;
    
    [self.view addSubview:_content_table_view];
    
    _content_table_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_content_table_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_content_table_view.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [_content_table_view.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [_content_table_view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
}
-(void)preSetupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
}
-(void)setupLayout {
    _content_table_view.backgroundColor = [AppColorProvider backgroundColor];
}
-(void)loadProfilePreferences {
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        self->_profile_preferences = api->profiles().my_preferences();
        return !self->_profile_preferences;
    } completion:^(BOOL failed){
        if(!failed && self->_profile_preferences){[self setup];[self setupLayout];}
        else {UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Не удалось загрузить настройки" message:nil preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Повторить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self loadProfilePreferences];}]];[a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction* x){[self.navigationController popViewControllerAnimated:YES];}]];[self presentViewController:a animated:YES completion:nil];}
    }];
}

-(NSInteger)numberOfSectionsInTableView:(UITableView *)table_view {
    return 2;
}
-(NSInteger)tableView:(UITableView *)table_view numberOfRowsInSection:(NSInteger)section {
    switch(section) {
        case 0:
            return 3;
        case 1:
            return 5;
    }
    return 0;
}

-(CGFloat)tableView:(UITableView *)table_view heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 50;
}
-(NSString *)tableView:(UITableView *)table_view titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 1:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.header", "");
    }
    return nil;
}
-(NSString *)tableView:(UITableView *)table_view titleForFooterInSection:(NSInteger)section {
    switch (section) {
        case 1:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.footer", "");
    }
    return nil;
}
-(UITableViewCell *)tableView:(UITableView *)table_view cellForRowAtIndexPath:(NSIndexPath *)index_path {
    NSInteger section = index_path.section;
    NSInteger row = index_path.row;
    if(section==0&&row==2){
        TransitionTableViewCell* cell=[table_view dequeueReusableCellWithIdentifier:[TransitionTableViewCell getIdentifier] forIndexPath:index_path];
        [cell setName:@"Здоровье аккаунта"];[cell setContent:nil];[cell setImage:[UIImage systemImageNamed:@"shield"] tintColor:[AppColorProvider primaryColor] color:nil];return cell;
    }
    if(section==1&&row==4){
        TransitionTableViewCell* cell=[table_view dequeueReusableCellWithIdentifier:[TransitionTableViewCell getIdentifier] forIndexPath:index_path];
        [cell setName:@"Блок-лист"];[cell setContent:nil];[cell setImage:[UIImage systemImageNamed:@"person.crop.circle.badge.xmark"] tintColor:[AppColorProvider primaryColor] color:nil];return cell;
    }
    if (section == 0) {
        if (row == 0) {
            TransitionTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[TransitionTableViewCell getIdentifier] forIndexPath:index_path];
            
            [cell setName:NSLocalizedString(@"app.settings.privacy_and_security.change_email.name", "")];
            [cell setContent:nil];
            [cell setImage:nil tintColor:nil color:nil];
            return cell;
        }
        if (row == 1) {
            TransitionTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[TransitionTableViewCell getIdentifier] forIndexPath:index_path];
            
            [cell setName:NSLocalizedString(@"app.settings.privacy_and_security.change_password.name", "")];
            [cell setContent:nil];
            [cell setImage:nil tintColor:nil color:nil];
            return cell;
        }
    }
    if (section == 1) {
        if (row == 0) {
            MenuTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[MenuTableViewCell getIdentifier]];
            
            [cell setTitle:NSLocalizedString(@"app.settings.privacy_and_security.stats.name", "")];
            [cell setContent:[self getStatsPrivacyName:_profile_preferences->privacy_stats]];
            [cell setMenuActions:@[
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onStatsPrivacyMenuItemSelected:anixart::Profile::StatsPermission::AllUsers];
                }],
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_friends", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onStatsPrivacyMenuItemSelected:anixart::Profile::StatsPermission::OnlyFriends];
                }],
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_me", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onStatsPrivacyMenuItemSelected:anixart::Profile::StatsPermission::OnlyMe];
                }],
            ]];
            return cell;
        }
        if (row == 1) {
            MenuTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[MenuTableViewCell getIdentifier]];
            
            [cell setTitle:NSLocalizedString(@"app.settings.privacy_and_security.social.name", "")];
            [cell setContent:[self getSocialPrivacyName:_profile_preferences->privacy_social]];
            [cell setMenuActions:@[
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onSocialPrivacyMenuItemSelected:anixart::Profile::SocialPermission::AllUsers];
                }],
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_friends", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onSocialPrivacyMenuItemSelected:anixart::Profile::SocialPermission::OnlyFriends];
                }],
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_me", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onSocialPrivacyMenuItemSelected:anixart::Profile::SocialPermission::OnlyMe];
                }],
            ]];
            return cell;
        }
        if (row == 2) {
            MenuTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[MenuTableViewCell getIdentifier]];
            
            [cell setTitle:NSLocalizedString(@"app.settings.privacy_and_security.activity.name", "")];
            [cell setContent:[self getActivityPrivacyName:_profile_preferences->privacy_activity]];
            [cell setMenuActions:@[
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onActivityPrivacyMenuItemSelected:anixart::Profile::ActivityPermission::AllUsers];
                }],
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_friends", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onActivityPrivacyMenuItemSelected:anixart::Profile::ActivityPermission::OnlyFriends];
                }],
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_me", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onActivityPrivacyMenuItemSelected:anixart::Profile::ActivityPermission::OnlyMe];
                }],
            ]];
            return cell;
        }
        if (row == 3) {
            MenuTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[MenuTableViewCell getIdentifier]];
            
            [cell setTitle:NSLocalizedString(@"app.settings.privacy_and_security.friend_requests.name", "")];
            [cell setContent:[self getFriendRequestsPrivacyName:_profile_preferences->privacy_friend_requests]];
            [cell setMenuActions:@[
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onFriendRequestsPrivacyMenuItemSelected:anixart::Profile::FriendRequestPermission::AllUsers];
                }],
                [UIAction actionWithTitle:NSLocalizedString(@"app.settings.privacy_and_security.privacy.nobody", "") image:nil identifier:nil handler:^(UIAction* action) {
                    [self onFriendRequestsPrivacyMenuItemSelected:anixart::Profile::FriendRequestPermission::Nobody];
                }],
            ]];
            return cell;
        }
    }
    
    return nil;
}

-(void)tableView:(UITableView *)table_view didSelectRowAtIndexPath:(NSIndexPath *)index_path {
    NSInteger section = index_path.section;
    NSInteger row = index_path.row;
    [table_view deselectRowAtIndexPath:index_path animated:YES];
    
    if(section==1&&row==4){[self.navigationController pushViewController:[[AniSocialLists alloc] initWithProfileID:[[AppDataController sharedInstance] getMyProfileID] kind:AniSocialListBlocked] animated:YES];return;}
    if(section==0&&row==2){
        __block anixart::Profile::Ptr profile;
        [_api_proxy asyncCall:^BOOL(anixart::Api* api){profile=api->profiles().get_profile([[AppDataController sharedInstance] getMyProfileID]).first;return !profile;} completion:^(BOOL failed){
            NSString* msg=@"Не удалось получить состояние аккаунта.";
            if(!failed&&profile){
                if(profile->is_perm_banned)msg=@"Аккаунт заблокирован бессрочно";
                else if(profile->is_banned)msg=[NSString stringWithFormat:@"Аккаунт заблокирован до %@",[NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(profile->ban_expires) dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle]];
                else msg=@"Нет действующей блокировки.";
                if(profile->is_banned&&!profile->ban_reason.empty())msg=[msg stringByAppendingFormat:@"\nПричина: %@",TO_NSSTRING(profile->ban_reason)];
                msg=[msg stringByAppendingString:@"\n\nИстория модерации и число прошлых нарушений недоступны."];
            }
            UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Здоровье аккаунта" message:msg preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
        }];return;
    }
    if(section==0){
        UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Управление аккаунтом" message:@"Смена почты и пароля требует поддерживаемой процедуры подтверждения. Пока выполняйте её в официальном клиенте." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
    }
}

-(NSString*)getStatsPrivacyName:(anixart::Profile::StatsPermission)permission {
    switch (permission) {
        case anixart::Profile::StatsPermission::AllUsers:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "");
        case anixart::Profile::StatsPermission::OnlyFriends:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_friends", "");
        case anixart::Profile::StatsPermission::OnlyMe:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_me", "");
    }
}
-(NSString*)getSocialPrivacyName:(anixart::Profile::SocialPermission)permission {
    switch (permission) {
        case anixart::Profile::SocialPermission::AllUsers:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "");
        case anixart::Profile::SocialPermission::OnlyFriends:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_friends", "");
        case anixart::Profile::SocialPermission::OnlyMe:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_me", "");
    }
}
-(NSString*)getActivityPrivacyName:(anixart::Profile::ActivityPermission)permission {
    switch (permission) {
        case anixart::Profile::ActivityPermission::AllUsers:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "");
        case anixart::Profile::ActivityPermission::OnlyFriends:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_friends", "");
        case anixart::Profile::ActivityPermission::OnlyMe:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.only_me", "");
    }
}
-(NSString*)getFriendRequestsPrivacyName:(anixart::Profile::FriendRequestPermission)permission {
    switch (permission) {
        case anixart::Profile::FriendRequestPermission::AllUsers:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.all", "");
        case anixart::Profile::FriendRequestPermission::Nobody:
            return NSLocalizedString(@"app.settings.privacy_and_security.privacy.nobody", "");
    }
}


-(void)onStatsPrivacyMenuItemSelected:(anixart::Profile::StatsPermission)permission {
    _content_table_view.userInteractionEnabled=NO;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        api->profiles().edit_privacy_stats(permission);
        self->_profile_preferences=api->profiles().my_preferences();
        return !self->_profile_preferences;
    } completion:^(BOOL failed){
        self->_content_table_view.userInteractionEnabled=YES;
        if(!failed){[self->_content_table_view reloadData];return;}
        UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Не удалось проверить сохранение" message:@"Откройте настройки снова, чтобы получить состояние с сервера." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction* x){[self.navigationController popViewControllerAnimated:YES];}]];[self presentViewController:a animated:YES completion:nil];
    }];
}
-(void)onSocialPrivacyMenuItemSelected:(anixart::Profile::SocialPermission)permission {
    _content_table_view.userInteractionEnabled=NO;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        api->profiles().edit_privacy_social(permission);
        self->_profile_preferences=api->profiles().my_preferences();
        return !self->_profile_preferences;
    } completion:^(BOOL failed){
        self->_content_table_view.userInteractionEnabled=YES;
        if(!failed){[self->_content_table_view reloadData];return;}
        UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Не удалось проверить сохранение" message:@"Откройте настройки снова, чтобы получить состояние с сервера." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction* x){[self.navigationController popViewControllerAnimated:YES];}]];[self presentViewController:a animated:YES completion:nil];
    }];
}
-(void)onActivityPrivacyMenuItemSelected:(anixart::Profile::ActivityPermission)permission {
    _content_table_view.userInteractionEnabled=NO;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        api->profiles().edit_privacy_activity(permission);
        self->_profile_preferences=api->profiles().my_preferences();
        return !self->_profile_preferences;
    } completion:^(BOOL failed){
        self->_content_table_view.userInteractionEnabled=YES;
        if(!failed){[self->_content_table_view reloadData];return;}
        UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Не удалось проверить сохранение" message:@"Откройте настройки снова, чтобы получить состояние с сервера." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction* x){[self.navigationController popViewControllerAnimated:YES];}]];[self presentViewController:a animated:YES completion:nil];
    }];
}
-(void)onFriendRequestsPrivacyMenuItemSelected:(anixart::Profile::FriendRequestPermission)permission {
    _content_table_view.userInteractionEnabled=NO;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        api->profiles().edit_privacy_friend_requests(permission);
        self->_profile_preferences=api->profiles().my_preferences();
        return !self->_profile_preferences;
    } completion:^(BOOL failed){
        self->_content_table_view.userInteractionEnabled=YES;
        if(!failed){[self->_content_table_view reloadData];return;}
        UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Не удалось проверить сохранение" message:@"Откройте настройки снова, чтобы получить состояние с сервера." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction* x){[self.navigationController popViewControllerAnimated:YES];}]];[self presentViewController:a animated:YES completion:nil];
    }];
}

@end
