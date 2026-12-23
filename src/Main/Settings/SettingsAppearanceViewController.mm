#import "SettingsAppearanceViewController.h"
#import "AppColor.h"
#import "AppDataController.h"
#import "AniDesign.h"
#import "AniHomeCategories.h"

@interface SettingsAppearanceViewController () <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,strong) AppSettingsDataController* settings;
@property(nonatomic,strong) UITableView* table;
@end

@implementation SettingsAppearanceViewController
-(void)viewDidLoad{
    [super viewDidLoad];
    [NSUserDefaults.standardUserDefaults registerDefaults:@{@"ani.bookmarks.default":@2}];
    self.title=@"Внешний вид";
    _settings=[[AppDataController sharedInstance] getSettingsController];
    _table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    _table.translatesAutoresizingMaskIntoConstraints=NO;_table.dataSource=self;_table.delegate=self;
    _table.rowHeight=UITableViewAutomaticDimension;_table.estimatedRowHeight=56;
    [self.view addSubview:_table];
    [NSLayoutConstraint activateConstraints:@[
        [_table.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_table.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    [self refreshAppearance:nil];
    for(NSNotificationName name in @[@"AnideluxDesignChanged",UIAccessibilityReduceMotionStatusDidChangeNotification,
       UIAccessibilityReduceTransparencyStatusDidChangeNotification,NSProcessInfoPowerStateDidChangeNotification]){
       [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshAppearance:) name:name object:nil];
    }
}
-(void)refreshAppearance:(NSNotification*)n{
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self refreshAppearance:n];});return;}
    self.view.backgroundColor=[AppColorProvider backgroundColor];
    self.table.backgroundColor=[AppColorProvider backgroundColor];
    self.table.separatorColor=[[AppColorProvider textShyColor] colorWithAlphaComponent:.15];
    [self.table reloadData];
}
-(void)traitCollectionDidChange:(UITraitCollection*)previous{
    [super traitCollectionDidChange:previous];
    if(self.isViewLoaded&&[self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous]){
        [self refreshAppearance:nil];
    }
}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 3;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return s==0?3:(s==1?4:3);}
-(NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)s{
    return @[@"Цвет и оформление",@"Интерфейс",@"Движение и эффекты"][s];
}
-(NSString*)tableView:(UITableView*)t titleForFooterInSection:(NSInteger)s{
    if(s==0)return @"Каждая палитра подходит и для светлой, и для тёмной темы.";
    if(s!=2)return nil;
    if(UIAccessibilityIsReduceMotionEnabled())return @"В iOS включено снижение движения. Анимации и частицы отключены независимо от выбора здесь.";
    if(AniReduceTransparency())return @"Прозрачность снижена: материалы непрозрачны, декоративные частицы скрыты.";
    return @"Частицы появляются на обложках, не закрывают кнопки и приостанавливаются в режиме энергосбережения.";
}
-(NSInteger)themeIndex{
    NSUserDefaults* d=NSUserDefaults.standardUserDefaults;
    if([d boolForKey:@"ani.theme.deep"])return 3;
    if([d boolForKey:@"ani.theme.power"])return 4;
    switch([_settings getTheme]){
        case app_settings::Appearance::Theme::Light:return 1;
        case app_settings::Appearance::Theme::Dark:return 2;
        default:return 0;
    }
}
-(NSArray<NSString*>*)modes{return @[@"Как в системе",@"Светлый",@"Тёмный",@"Глубокий чёрный",@"Энергосбережение"];}
-(NSArray<NSString*>*)effectNames{return @[@"По умолчанию для палитры",@"Выключены",@"Тихие звёзды",@"Падающий снег",@"По сезону"];}
-(NSArray<NSString*>*)motionNames{return @[@"Плавные",@"Короткие",@"Выключены"];}
-(NSArray<NSString*>*)tabsForRow:(NSInteger)row{
    return row==1?@[@"Рекомендации",@"Все",@"Онгоинги",@"Анонсы",@"Завершённые",@"Фильмы",@"OVA"]:
        @[@"Коллекции",@"История",@"Избранное",@"Смотрю",@"В планах",@"Просмотрено",@"Отложено",@"Брошено"];
}
-(UITableViewCell*)paletteCell{
    UITableViewCell* cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.backgroundColor=[AppColorProvider foregroundColor1];cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    cell.accessibilityLabel=@"Цветовая палитра";cell.accessibilityValue=AniColorPaletteName(AniCurrentColorPalette());
    UILabel* heading=[UILabel new];heading.text=@"Цветовая палитра";heading.textColor=[AppColorProvider textColor];
    heading.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];heading.adjustsFontForContentSizeCategory=YES;heading.numberOfLines=0;
    UILabel* name=[UILabel new];name.numberOfLines=0;name.text=cell.accessibilityValue;
    name.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];name.adjustsFontForContentSizeCategory=YES;
    name.textColor=[AppColorProvider textSecondaryColor];
    UIStackView* palette=[UIStackView new];palette.axis=UILayoutConstraintAxisHorizontal;
    palette.spacing=5;palette.distribution=UIStackViewDistributionFillEqually;
    for(UIColor* color in AniColorPalettePreview(AniCurrentColorPalette(),self.traitCollection.userInterfaceStyle)){
        UIView* swatch=[UIView new];swatch.backgroundColor=color;swatch.layer.cornerRadius=9;
        swatch.layer.cornerCurve=kCACornerCurveContinuous;swatch.layer.borderWidth=1.0/UIScreen.mainScreen.scale;
        swatch.layer.borderColor=[[[AppColorProvider textShyColor] resolvedColorWithTraitCollection:self.traitCollection] colorWithAlphaComponent:.26].CGColor;
        [palette addArrangedSubview:swatch];
    }
    UIStackView* stack=[[UIStackView alloc] initWithArrangedSubviews:@[heading,name,palette]];
    stack.axis=UILayoutConstraintAxisVertical;stack.spacing=6;stack.translatesAutoresizingMaskIntoConstraints=NO;
    stack.accessibilityElementsHidden=YES;
    [cell.contentView addSubview:stack];UILayoutGuide* guide=cell.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor],[stack.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:guide.topAnchor constant:4],[stack.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor constant:-4],
        [palette.heightAnchor constraintEqualToConstant:30]
    ]];
    return cell;
}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)i{
    if(i.section==0&&i.row==0)return [self paletteCell];
    UITableViewCell* c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    c.textLabel.textColor=[AppColorProvider textColor];c.detailTextLabel.textColor=[AppColorProvider textSecondaryColor];
    c.backgroundColor=[AppColorProvider foregroundColor1];
    c.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    c.detailTextLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    c.textLabel.adjustsFontForContentSizeCategory=c.detailTextLabel.adjustsFontForContentSizeCategory=YES;
    c.textLabel.numberOfLines=c.detailTextLabel.numberOfLines=0;
    NSArray* labels=i.section==0?@[@"Цветовая палитра",@"Светлый или тёмный режим",@"Вид релизов"]:
        i.section==1?@[@"Компактное меню",@"Вкладка на главной",@"Вкладка в закладках",@"Сниженная прозрачность"]:
        @[@"Эффект на обложках",@"Переходы",@"Предпросмотр"];
    c.textLabel.text=labels[i.row];
    c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    if(i.section==0){
        c.detailTextLabel.text=i.row==1?[self modes][[self themeIndex]]:
            ([_settings getMainDisplayStyle]==app_settings::Appearance::DisplayStyle::Cards?@"Карточки":@"Список");
    } else if(i.section==1&&(i.row==1||i.row==2)){
        NSArray* tabs=[self tabsForRow:i.row];
        NSString* key=i.row==1?AniHomeSelectionKey():@"ani.bookmarks.default";
        NSInteger n=[NSUserDefaults.standardUserDefaults integerForKey:key];
        c.detailTextLabel.text=tabs[MAX(0,MIN(n,(NSInteger)tabs.count-1))];
    } else if(i.section==1) {
        NSString* key=i.row==0?@"ani.design.compact.v2":@"ani.design.opaque";
        UISwitch* sw=[UISwitch new];sw.accessibilityIdentifier=key;sw.accessibilityLabel=c.textLabel.text;
        sw.onTintColor=[AppColorProvider primaryColor];sw.on=[NSUserDefaults.standardUserDefaults boolForKey:key];
        [sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        c.accessoryType=UITableViewCellAccessoryNone;c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;
    } else {
        c.detailTextLabel.text=i.row==0?[self effectNames][AniCurrentAmbientEffect()]:
            i.row==1?[self motionNames][AniCurrentMotionStyle()]:@"Палитра, материал и частицы";
    }
    return c;
}
-(void)toggle:(UISwitch*)s{
    [NSUserDefaults.standardUserDefaults setBool:s.on forKey:s.accessibilityIdentifier];
    AniDesignChanged();
}
-(void)showPreview{
    UIViewController* preview=[UIViewController new];
    preview.title=@"Предпросмотр";preview.view.backgroundColor=[AppColorProvider backgroundColor];
    UIView* backdrop=[UIView new];backdrop.translatesAutoresizingMaskIntoConstraints=NO;
    backdrop.backgroundColor=[AppColorProvider foregroundColor2];backdrop.layer.cornerRadius=27;
    backdrop.layer.cornerCurve=kCACornerCurveContinuous;backdrop.clipsToBounds=YES;[preview.view addSubview:backdrop];
    AniSnowView* ambient=[[AniSnowView alloc] initWithFrame:CGRectZero];
    ambient.translatesAutoresizingMaskIntoConstraints=NO;[backdrop addSubview:ambient];
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:NO];glass.translatesAutoresizingMaskIntoConstraints=NO;
    glass.layer.cornerRadius=21;[backdrop addSubview:glass];
    UILabel* text=[UILabel new];text.translatesAutoresizingMaskIntoConstraints=NO;text.numberOfLines=0;
    text.textAlignment=NSTextAlignmentCenter;text.font=[UIFont preferredFontForTextStyle:UIFontTextStyleTitle2];
    text.adjustsFontForContentSizeCategory=YES;text.textColor=[AppColorProvider textColor];
    text.text=AniColorPaletteName(AniCurrentColorPalette());[glass.contentView addSubview:text];
    UILayoutGuide* safe=preview.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [backdrop.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],[backdrop.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],
        [backdrop.topAnchor constraintEqualToAnchor:safe.topAnchor constant:24],[backdrop.heightAnchor constraintEqualToConstant:300],
        [ambient.leadingAnchor constraintEqualToAnchor:backdrop.leadingAnchor],[ambient.trailingAnchor constraintEqualToAnchor:backdrop.trailingAnchor],
        [ambient.topAnchor constraintEqualToAnchor:backdrop.topAnchor],[ambient.bottomAnchor constraintEqualToAnchor:backdrop.bottomAnchor],
        [glass.leadingAnchor constraintEqualToAnchor:backdrop.leadingAnchor constant:16],[glass.trailingAnchor constraintEqualToAnchor:backdrop.trailingAnchor constant:-16],
        [glass.centerYAnchor constraintEqualToAnchor:backdrop.centerYAnchor],
        [text.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor constant:12],[text.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-12],
        [text.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:18],[text.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor constant:-18]
    ]];
    NSTimeInterval duration=AniMotionDuration(.32);
    if(duration>0){backdrop.alpha=0;backdrop.transform=CGAffineTransformMakeTranslation(0,7);}
    [self.navigationController pushViewController:preview animated:duration>0];
    if(duration>0){
        [UIView animateWithDuration:duration delay:.06 options:UIViewAnimationOptionCurveEaseOut|UIViewAnimationOptionBeginFromCurrentState animations:^{
            backdrop.alpha=1;backdrop.transform=CGAffineTransformIdentity;
        } completion:nil];
    }
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)i{
    [t deselectRowAtIndexPath:i animated:AniAnimationsEnabled()];
    if(i.section==2&&i.row==2){[self showPreview];return;}
    NSArray<NSString*>* opts=nil;
    NSString* title=nil;NSString* hint=nil;NSInteger active=-1;
    if(i.section==0&&i.row==0){
        NSMutableArray* names=[NSMutableArray new];
        for(NSInteger n=0;n<AniColorPaletteCount;n++)[names addObject:AniColorPaletteName((AniColorPalette)n)];
        opts=names;title=@"Цветовая палитра";active=AniCurrentColorPalette();
    } else if(i.section==0&&i.row==1){
        opts=[self modes];title=@"Режим оформления";active=[self themeIndex];
        hint=@"Энергосбережение включает чёрный фон, когда включён соответствующий режим iOS.";
    } else if(i.section==0){
        opts=@[@"Список",@"Карточки"];title=@"Вид релизов";active=[_settings getMainDisplayStyle]==app_settings::Appearance::DisplayStyle::Cards?1:0;
    } else if(i.section==1&&(i.row==1||i.row==2)){
        opts=[self tabsForRow:i.row];title=@"Вкладка при открытии";
        active=[NSUserDefaults.standardUserDefaults integerForKey:i.row==1?AniHomeSelectionKey():@"ani.bookmarks.default"];
    } else if(i.section==2&&i.row==0){
        opts=[self effectNames];title=@"Эффект на обложках";active=AniCurrentAmbientEffect();
        hint=@"У каждой палитры свой эффект. «По сезону» показывает снег с 15 декабря по 10 января.";
    } else if(i.section==2&&i.row==1){
        opts=[self motionNames];title=@"Переходы";active=AniCurrentMotionStyle();
        hint=@"Короткие переходы быстрее плавных. Системное снижение движения всегда важнее.";
    }
    if(!opts)return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:title message:hint preferredStyle:UIAlertControllerStyleAlert];
    for(NSInteger n=0;n<(NSInteger)opts.count;n++){
        NSString* label=n==active?[NSString stringWithFormat:@"✓ %@",opts[n]]:opts[n];
        [a addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){
            if(i.section==0&&i.row==0){AniSetColorPalette((AniColorPalette)n);return;}
            if(i.section==2){if(i.row==0)AniSetAmbientEffect((AniAmbientEffect)n);else AniSetMotionStyle((AniMotionStyle)n);return;}
            if(i.section==0&&i.row==1){
                NSUserDefaults* d=NSUserDefaults.standardUserDefaults;[d setBool:n==3 forKey:@"ani.theme.deep"];[d setBool:n==4 forKey:@"ani.theme.power"];
                [self.settings setTheme:n==1?app_settings::Appearance::Theme::Light:(n==2||n==3?app_settings::Appearance::Theme::Dark:app_settings::Appearance::Theme::System)];
            } else if(i.section==0){
                [self.settings setMainDisplayStyle:n==0?app_settings::Appearance::DisplayStyle::Table:app_settings::Appearance::DisplayStyle::Cards];
            } else {
                [NSUserDefaults.standardUserDefaults setInteger:n forKey:i.row==1?AniHomeSelectionKey():@"ani.bookmarks.default"];
            }
            AniDesignChanged();
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:AniAnimationsEnabled() completion:nil];
}
@end
