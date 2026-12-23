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
 [super viewDidLoad];[NSUserDefaults.standardUserDefaults registerDefaults:@{@"ani.bookmarks.default":@2}];self.title=@"Внешний вид";self.view.backgroundColor=[AppColorProvider backgroundColor];_settings=[[AppDataController sharedInstance] getSettingsController];
 _table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];_table.translatesAutoresizingMaskIntoConstraints=NO;_table.dataSource=self;_table.delegate=self;_table.backgroundColor=[AppColorProvider backgroundColor];_table.separatorColor=[[AppColorProvider textShyColor] colorWithAlphaComponent:.15];_table.rowHeight=UITableViewAutomaticDimension;_table.estimatedRowHeight=56;[self.view addSubview:_table];
 [NSLayoutConstraint activateConstraints:@[[_table.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_table.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[_table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 3;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return s==0?2:(s==1?4:3);}
-(NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)s{return @[@"Тема",@"Интерфейс",@"Особые эффекты"][s];}
-(NSString*)tableView:(UITableView*)t titleForFooterInSection:(NSInteger)s{if(s==2)return @"Фирменное фиолетовое Liquid Glass. Зимнее оформление включается автоматически в праздничный период. Снижение прозрачности в приложении или iOS делает стекло непрозрачным.";return nil;}
-(NSInteger)themeIndex{
 if([NSUserDefaults.standardUserDefaults boolForKey:@"ani.theme.deep"])return 3;
 if([NSUserDefaults.standardUserDefaults boolForKey:@"ani.theme.power"])return 4;
 switch([_settings getTheme]){case app_settings::Appearance::Theme::Light:return 1;case app_settings::Appearance::Theme::Dark:return 2;default:return 0;}
}
-(NSArray*)themes{return @[@"Как в системе",@"Светлая",@"Тёмная",@"Глубокий чёрный",@"Энергосбережение"];}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)i{
 UITableViewCell* c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];c.textLabel.textColor=[AppColorProvider textColor];c.detailTextLabel.textColor=[AppColorProvider textSecondaryColor];c.backgroundColor=[AppColorProvider foregroundColor1];c.textLabel.numberOfLines=0;
 NSArray* labels=i.section==0?@[@"Тема оформления",@"Вид релизов"]:i.section==1?@[@"Компактное меню",@"Вкладка на главной",@"Вкладка в закладках",@"Плавные анимации"]:@[@"Зимнее оформление и снег",@"Режим экономии ресурсов",@"Сниженная прозрачность"];
 c.textLabel.text=labels[i.row];
 if(i.section==0&&i.row==0){c.detailTextLabel.text=[self themes][[self themeIndex]];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}
 else if(i.section==0){c.detailTextLabel.text=[_settings getMainDisplayStyle]==app_settings::Appearance::DisplayStyle::Cards?@"Карточки":@"Список";c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}
 else if(i.section==1&&(i.row==1||i.row==2)){NSArray* tabs=[self tabsForRow:i.row];NSString* key=i.row==1?AniHomeSelectionKey():@"ani.bookmarks.default";NSInteger n=[NSUserDefaults.standardUserDefaults integerForKey:key];c.detailTextLabel.text=tabs[MAX(0,MIN(n,(NSInteger)tabs.count-1))];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}
 else {
    NSString* key=i.section==1?(i.row==0?@"ani.design.compact.v2":@"ani.design.reduce"):(i.row==0?@"ani.design.winter":(i.row==1?@"ani.design.reduce":@"ani.design.opaque"));
    UISwitch* sw=[UISwitch new];sw.accessibilityIdentifier=key;sw.onTintColor=[AppColorProvider primaryColor];sw.on=[key isEqualToString:@"ani.design.winter"]?AniWinterEnabled():[NSUserDefaults.standardUserDefaults boolForKey:key];if(i.section==1&&i.row==3){sw.on=!sw.on;sw.tag=1;}[sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;
 }
 return c;
}
-(NSArray*)tabsForRow:(NSInteger)row{return row==1?@[@"Рекомендации",@"Все",@"Онгоинги",@"Анонсы",@"Завершённые",@"Фильмы",@"OVA"]:@[@"Коллекции",@"История",@"Избранное",@"Смотрю",@"В планах",@"Просмотрено",@"Отложено",@"Брошено"];}
-(void)toggle:(UISwitch*)s{[NSUserDefaults.standardUserDefaults setBool:s.tag==1?!s.on:s.on forKey:s.accessibilityIdentifier];AniDesignChanged();[_table reloadData];}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)i{
 [t deselectRowAtIndexPath:i animated:YES];NSArray* opts=nil;
 if(i.section==0)opts=i.row==0?[self themes]:@[@"Список",@"Карточки"];
 else if(i.section==1&&(i.row==1||i.row==2))opts=[self tabsForRow:i.row];
 if(!opts)return;
 UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Выбери вариант" message:nil preferredStyle:UIAlertControllerStyleAlert];
 for(NSUInteger n=0;n<opts.count;n++){[a addAction:[UIAlertAction actionWithTitle:opts[n] style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){
     if(i.section==0&&i.row==0){NSUserDefaults* d=NSUserDefaults.standardUserDefaults;[d setBool:n==3 forKey:@"ani.theme.deep"];[d setBool:n==4 forKey:@"ani.theme.power"];[self.settings setTheme:n==1?app_settings::Appearance::Theme::Light:(n==2||n==3?app_settings::Appearance::Theme::Dark:app_settings::Appearance::Theme::System)];}
     else if(i.section==0)[self.settings setMainDisplayStyle:n==0?app_settings::Appearance::DisplayStyle::Table:app_settings::Appearance::DisplayStyle::Cards];
     else [NSUserDefaults.standardUserDefaults setInteger:n forKey:i.row==1?AniHomeSelectionKey():@"ani.bookmarks.default"];
     AniDesignChanged();[self.table reloadData];
 }]];}
 [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
@end
