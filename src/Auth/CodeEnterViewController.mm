//
//  CodeEnterViewController.m
//  AniAnglia
//
//  Created by Toilettrauma on 13.11.2025.
//

#import <Foundation/Foundation.h>
#import "CodeEnterViewController.h"
#import "TextErrorField.h"
#import "AppColor.h"
#import "AniAuthForm.h"

@interface CodeEnterViewController () <UITextFieldDelegate>
@property(nonatomic, retain) TextErrorField* code_view;
@property(nonatomic, retain) UITextField* code_field;
@property(nonatomic, retain) UILabel* check_spam_label;
@property(nonatomic, retain) UIButton* resend_button;
@property(nonatomic, retain) UIButton* submit_button;
@property(nonatomic, retain) UIActivityIndicatorView* activity_indicator_view;
@property(nonatomic, retain) NSString* code_error_text;

@end

@implementation CodeEnterViewController

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setuo];
    [self setupLayout];
}

-(void)setuo {
    _code_view = [TextErrorField new];
    _code_field = _code_view.field;
    _code_field.keyboardType = UIKeyboardTypeDefault;
    _code_field.textContentType=UITextContentTypeOneTimeCode;
    _code_field.placeholder = NSLocalizedString(@"app.code_enter.code_enter", "");
    _code_field.autocorrectionType = UITextAutocorrectionTypeNo;
    _code_field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _code_field.returnKeyType = UIReturnKeyDone;
    _code_field.clearButtonMode = UITextFieldViewModeWhileEditing;
    _code_field.textAlignment = NSTextAlignmentCenter;
    _code_field.borderStyle = UITextBorderStyleNone;
    _code_field.layer.cornerRadius = 8.0;
    _code_field.layer.borderWidth = 0.8;
    _code_field.delegate = self;
    
    _check_spam_label = [UILabel new];
    _check_spam_label.text = NSLocalizedString(@"app.auth.check_spam", "");
    
    _resend_button = [UIButton new];
    _resend_button.layer.cornerRadius = 8.0;
    [_resend_button setTitle:NSLocalizedString(@"app.code_enter.resend", "") forState:UIControlStateNormal];
    [_resend_button addTarget:self action:@selector(onResendButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    
    _submit_button = [UIButton new];
    _submit_button.layer.cornerRadius = 8.0;
    [_submit_button setTitle:NSLocalizedString(@"app.code_enter.submit", "") forState:UIControlStateNormal];
    [_submit_button addTarget:self action:@selector(onSubmitButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    
    _activity_indicator_view = [UIActivityIndicatorView new];
    
    UIStackView* form=AniAuthForm(self,@"Подтверждение почты",@"Введите код из письма Anixart. Если письмо не пришло, проверьте папку «Спам».",@"envelope.badge.shield.half.filled");
    _code_field.placeholder=@"Код из письма";
    AniAuthField(form,_code_view,@"number");
    AniAuthButton(form,_submit_button,@"Подтвердить",@"checkmark.circle",YES);
    AniAuthButton(form,_resend_button,@"Отправить код повторно",@"arrow.clockwise",NO);
    _activity_indicator_view.color=UIColor.whiteColor;_activity_indicator_view.hidesWhenStopped=YES;[form addArrangedSubview:_activity_indicator_view];
    if(_code_error_text)[_code_view showError:_code_error_text];
}
-(void)setupLayout {}

-(void)showCodeError:(NSString*)error_message {
    if (!_code_view) {
        _code_error_text = error_message;
        return;
    }
    if (error_message) {
        [_code_view showError:error_message];
    } else {
        [_code_view clearError];
    }
}

-(BOOL)textFieldShouldReturn:(UITextField*)text_field {
    [text_field resignFirstResponder];
    return NO;
}

-(IBAction)onResendButtonPressed:(UIButton*)sender {
    if(_activity_indicator_view.isAnimating||!_delegate)return;
    _submit_button.enabled=NO;_resend_button.enabled=NO;
    [_activity_indicator_view startAnimating];
    [_delegate didResendForCodeEnterViewController:self completionHandler:^(BOOL errored) {
        [self->_activity_indicator_view stopAnimating];self->_submit_button.enabled=YES;self->_resend_button.enabled=YES;
    }];
}

-(IBAction)onSubmitButtonPressed:(UIButton*)sender {
    if(_activity_indicator_view.isAnimating||!_delegate)return;
    NSString* code=[_code_field.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!code.length){[self showCodeError:@"Введите код из письма"];return;}
    [self.view endEditing:YES];[self showCodeError:nil];
    _submit_button.enabled=NO;_resend_button.enabled=NO;
    [_activity_indicator_view startAnimating];
    [_delegate codeEnterViewController:self didSubmitedCode:code completionHandler:^(BOOL errored) {
        [self->_activity_indicator_view stopAnimating];self->_submit_button.enabled=YES;self->_resend_button.enabled=YES;
    }];
}

@end
