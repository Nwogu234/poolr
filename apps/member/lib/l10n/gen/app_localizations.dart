import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Poolr'**
  String get appTitle;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @tabDeals.
  ///
  /// In en, this message translates to:
  /// **'Poolr Deals'**
  String get tabDeals;

  /// No description provided for @tabResources.
  ///
  /// In en, this message translates to:
  /// **'Resources'**
  String get tabResources;

  /// No description provided for @tabPools.
  ///
  /// In en, this message translates to:
  /// **'My Pools'**
  String get tabPools;

  /// No description provided for @inboxTooltip.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get inboxTooltip;

  /// No description provided for @accountTooltip.
  ///
  /// In en, this message translates to:
  /// **'Account and settings'**
  String get accountTooltip;

  /// No description provided for @welcomeOnYourOwn.
  ///
  /// In en, this message translates to:
  /// **'On your own'**
  String get welcomeOnYourOwn;

  /// No description provided for @welcomeInAPoolOf.
  ///
  /// In en, this message translates to:
  /// **'In a pool of {count}'**
  String welcomeInAPoolOf(int count);

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Buy business tools together. Pay less.'**
  String get welcomeTitle;

  /// No description provided for @welcomeSub.
  ///
  /// In en, this message translates to:
  /// **'Team up with other businesses for a better price from vendors Poolr checks and inspects.'**
  String get welcomeSub;

  /// No description provided for @welcomeStep1.
  ///
  /// In en, this message translates to:
  /// **'Join or start a pool for free'**
  String get welcomeStep1;

  /// No description provided for @welcomeStep2.
  ///
  /// In en, this message translates to:
  /// **'When {count} businesses join, it starts'**
  String welcomeStep2(int count);

  /// No description provided for @welcomeStep3.
  ///
  /// In en, this message translates to:
  /// **'More businesses, lower price for all'**
  String get welcomeStep3;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get getStarted;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get haveAccount;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String stepOf(int step, int total);

  /// No description provided for @createAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get createAccountTitle;

  /// No description provided for @createAccountSub.
  ///
  /// In en, this message translates to:
  /// **'Use your work email. You won\'t need a password.'**
  String get createAccountSub;

  /// No description provided for @continueWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get continueWithApple;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @workEmail.
  ///
  /// In en, this message translates to:
  /// **'Work email'**
  String get workEmail;

  /// No description provided for @emailMeACode.
  ///
  /// In en, this message translates to:
  /// **'Email me a code'**
  String get emailMeACode;

  /// No description provided for @agreePrefix.
  ///
  /// In en, this message translates to:
  /// **'By continuing you agree to Poolr\'s '**
  String get agreePrefix;

  /// No description provided for @agreeLink.
  ///
  /// In en, this message translates to:
  /// **'terms and privacy policy'**
  String get agreeLink;

  /// No description provided for @agreeSuffix.
  ///
  /// In en, this message translates to:
  /// **'.'**
  String get agreeSuffix;

  /// No description provided for @emailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter your work email'**
  String get emailInvalid;

  /// No description provided for @checkEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get checkEmailTitle;

  /// No description provided for @checkEmailSub1.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to '**
  String get checkEmailSub1;

  /// No description provided for @checkEmailSub2.
  ///
  /// In en, this message translates to:
  /// **'. It proves the email is yours.'**
  String get checkEmailSub2;

  /// No description provided for @codeFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeFieldLabel;

  /// No description provided for @didntGetIt.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t get it? '**
  String get didntGetIt;

  /// No description provided for @sendAgain.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get sendAgain;

  /// No description provided for @sendAgainIn.
  ///
  /// In en, this message translates to:
  /// **' in {time}'**
  String sendAgainIn(String time);

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @codeWrong.
  ///
  /// In en, this message translates to:
  /// **'That code didn\'t work. Check it, or send a new one.'**
  String get codeWrong;

  /// No description provided for @businessTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us your business'**
  String get businessTitle;

  /// No description provided for @businessSub.
  ///
  /// In en, this message translates to:
  /// **'Poolr is for businesses only. We check the company exists with Companies House, so everyone in a pool is a real business. We don\'t ask for your passport or ID.'**
  String get businessSub;

  /// No description provided for @businessField.
  ///
  /// In en, this message translates to:
  /// **'Business name or company number'**
  String get businessField;

  /// No description provided for @companyLine.
  ///
  /// In en, this message translates to:
  /// **'Company {number} · {status} · {place}'**
  String companyLine(String number, String status, String place);

  /// No description provided for @soleTraderOrCharity.
  ///
  /// In en, this message translates to:
  /// **'Sole trader or charity? '**
  String get soleTraderOrCharity;

  /// No description provided for @addAnotherWay.
  ///
  /// In en, this message translates to:
  /// **'Add your business another way'**
  String get addAnotherWay;

  /// No description provided for @notAvailableYet.
  ///
  /// In en, this message translates to:
  /// **'Not available yet'**
  String get notAvailableYet;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @howManyPeople.
  ///
  /// In en, this message translates to:
  /// **'How many people work there?'**
  String get howManyPeople;

  /// No description provided for @sizeJustMe.
  ///
  /// In en, this message translates to:
  /// **'Just me'**
  String get sizeJustMe;

  /// No description provided for @size2to9.
  ///
  /// In en, this message translates to:
  /// **'2 to 9'**
  String get size2to9;

  /// No description provided for @size10to49.
  ///
  /// In en, this message translates to:
  /// **'10 to 49'**
  String get size10to49;

  /// No description provided for @size50plus.
  ///
  /// In en, this message translates to:
  /// **'50+'**
  String get size50plus;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @pickYourCompany.
  ///
  /// In en, this message translates to:
  /// **'Pick your company from the list'**
  String get pickYourCompany;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get nameRequired;

  /// No description provided for @interestsTitle.
  ///
  /// In en, this message translates to:
  /// **'What does your business pay for?'**
  String get interestsTitle;

  /// No description provided for @interestsSub.
  ///
  /// In en, this message translates to:
  /// **'Pick any. We\'ll show deals for these first. You can change this any time.'**
  String get interestsSub;

  /// No description provided for @interestsNotListedPrefix.
  ///
  /// In en, this message translates to:
  /// **'Already pay for something not listed? You can '**
  String get interestsNotListedPrefix;

  /// No description provided for @interestsNotListedBold.
  ///
  /// In en, this message translates to:
  /// **'start a pool'**
  String get interestsNotListedBold;

  /// No description provided for @interestsNotListedSuffix.
  ///
  /// In en, this message translates to:
  /// **' for any tool once you\'re in.'**
  String get interestsNotListedSuffix;

  /// No description provided for @skipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get skipForNow;

  /// No description provided for @choicesTitle.
  ///
  /// In en, this message translates to:
  /// **'Two quick choices'**
  String get choicesTitle;

  /// No description provided for @choicesSub.
  ///
  /// In en, this message translates to:
  /// **'Both optional. Change them later in Account.'**
  String get choicesSub;

  /// No description provided for @choiceNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get choiceNotifications;

  /// No description provided for @choiceNotificationsSub.
  ///
  /// In en, this message translates to:
  /// **'Know when your pool starts, when you\'ll be charged and when someone replies. No marketing.'**
  String get choiceNotificationsSub;

  /// No description provided for @choiceFaceId.
  ///
  /// In en, this message translates to:
  /// **'Open Poolr with Face ID'**
  String get choiceFaceId;

  /// No description provided for @choiceFaceIdSub.
  ///
  /// In en, this message translates to:
  /// **'Unlock the app with your face or fingerprint instead of an email code. It stays on your phone. It\'s not an ID check.'**
  String get choiceFaceIdSub;

  /// No description provided for @doneTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re in, {name}'**
  String doneTitle(String name);

  /// No description provided for @doneSub.
  ///
  /// In en, this message translates to:
  /// **'Here are pools for what {business} pays for. Join one, or look around first.'**
  String doneSub(String business);

  /// No description provided for @moreToStart.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more to start} other{{count} more to start}}'**
  String moreToStart(int count);

  /// No description provided for @poolOpen.
  ///
  /// In en, this message translates to:
  /// **'pool open'**
  String get poolOpen;

  /// No description provided for @perMonthShort.
  ///
  /// In en, this message translates to:
  /// **'{price}/mo'**
  String perMonthShort(String price);

  /// No description provided for @alreadyPayTitle.
  ///
  /// In en, this message translates to:
  /// **'Already pay for a tool?'**
  String get alreadyPayTitle;

  /// No description provided for @alreadyPaySub.
  ///
  /// In en, this message translates to:
  /// **'Start a pool and invite businesses you know.'**
  String get alreadyPaySub;

  /// No description provided for @goToDeals.
  ///
  /// In en, this message translates to:
  /// **'Go to Poolr Deals'**
  String get goToDeals;

  /// No description provided for @welcomeBackTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBackTitle;

  /// No description provided for @welcomeBackSub.
  ///
  /// In en, this message translates to:
  /// **'Joined a pool on the web from an invite? Use the same email and your pools will be here.'**
  String get welcomeBackSub;

  /// No description provided for @newToPoolr.
  ///
  /// In en, this message translates to:
  /// **'New to Poolr? '**
  String get newToPoolr;

  /// No description provided for @createAnAccount.
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get createAnAccount;

  /// No description provided for @invitedYouTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} has invited you to pool on {vendor}'**
  String invitedYouTitle(String name, String vendor);

  /// No description provided for @invitedYouSub.
  ///
  /// In en, this message translates to:
  /// **'{name} found {vendor} and wants to share the cost with businesses they trust, so you all pay less than you would alone.'**
  String invitedYouSub(String name, String vendor);

  /// No description provided for @howAPoolWorks.
  ///
  /// In en, this message translates to:
  /// **'How a pool works'**
  String get howAPoolWorks;

  /// No description provided for @invStep1Bold.
  ///
  /// In en, this message translates to:
  /// **'Join for free.'**
  String get invStep1Bold;

  /// No description provided for @invStep1.
  ///
  /// In en, this message translates to:
  /// **' Your card is saved, not charged.'**
  String get invStep1;

  /// No description provided for @invStep2Bold.
  ///
  /// In en, this message translates to:
  /// **'When {count} businesses have joined,'**
  String invStep2Bold(int count);

  /// No description provided for @invStep2.
  ///
  /// In en, this message translates to:
  /// **' the pool starts and everyone pays the pool price.'**
  String get invStep2;

  /// No description provided for @invStep3Bold.
  ///
  /// In en, this message translates to:
  /// **'Every extra business lowers everyone\'s price,'**
  String get invStep3Bold;

  /// No description provided for @invStep3.
  ///
  /// In en, this message translates to:
  /// **' up to {max}.'**
  String invStep3(int max);

  /// No description provided for @tierBusinesses.
  ///
  /// In en, this message translates to:
  /// **'{count} businesses'**
  String tierBusinesses(int count);

  /// No description provided for @invitePriceNote.
  ///
  /// In en, this message translates to:
  /// **'Per business, per month, all in. Usually {usual}. {term} If someone leaves, your price is protected.'**
  String invitePriceNote(String usual, String term);

  /// No description provided for @termFixed.
  ///
  /// In en, this message translates to:
  /// **'{months}-month pool.'**
  String termFixed(int months);

  /// No description provided for @termRolling.
  ///
  /// In en, this message translates to:
  /// **'Rolling pool.'**
  String get termRolling;

  /// No description provided for @whosInSoFar.
  ///
  /// In en, this message translates to:
  /// **'Who\'s in so far'**
  String get whosInSoFar;

  /// No description provided for @justInviterSoFar.
  ///
  /// In en, this message translates to:
  /// **'Just {name} so far. '**
  String justInviterSoFar(String name);

  /// No description provided for @joinAndStarts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Join, and the pool starts.} =1{Join, and 1 more starts the pool.} other{Join, and {count} more start the pool.}}'**
  String joinAndStarts(int count);

  /// No description provided for @businessesInSoFar.
  ///
  /// In en, this message translates to:
  /// **'{count} businesses in so far. '**
  String businessesInSoFar(int count);

  /// No description provided for @joinThisPoolFree.
  ///
  /// In en, this message translates to:
  /// **'Join this pool for free'**
  String get joinThisPoolFree;

  /// No description provided for @noChargeUntil.
  ///
  /// In en, this message translates to:
  /// **'No charge until {count} businesses join. No app needed.'**
  String noChargeUntil(int count);

  /// No description provided for @linkNotFound.
  ///
  /// In en, this message translates to:
  /// **'This pool link doesn\'t work any more. Ask the person who sent it for a new one.'**
  String get linkNotFound;

  /// No description provided for @webStepLabel.
  ///
  /// In en, this message translates to:
  /// **'Step 1 of 2 · then your card'**
  String get webStepLabel;

  /// No description provided for @webBusinessSub.
  ///
  /// In en, this message translates to:
  /// **'Poolr is for businesses only. We check the company exists with Companies House, so everyone in a pool is real. No passport or ID needed.'**
  String get webBusinessSub;

  /// No description provided for @soleTrader.
  ///
  /// In en, this message translates to:
  /// **'Sole trader? '**
  String get soleTrader;

  /// No description provided for @webFootnote.
  ///
  /// In en, this message translates to:
  /// **'We\'ll email you a code to confirm. No password, no app needed.'**
  String get webFootnote;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get alreadyHaveAccount;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning, {name}'**
  String greetingMorning(String name);

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon, {name}'**
  String greetingAfternoon(String name);

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening, {name}'**
  String greetingEvening(String name);

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search tools, or say what you need'**
  String get searchHint;

  /// No description provided for @speakToSearch.
  ///
  /// In en, this message translates to:
  /// **'Speak to search'**
  String get speakToSearch;

  /// No description provided for @poolsFillingNow.
  ///
  /// In en, this message translates to:
  /// **'Pools filling now'**
  String get poolsFillingNow;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @perMonthAllIn.
  ///
  /// In en, this message translates to:
  /// **' /month, all in'**
  String get perMonthAllIn;

  /// No description provided for @onceLifetime.
  ///
  /// In en, this message translates to:
  /// **' once, lifetime'**
  String get onceLifetime;

  /// No description provided for @usuallySave.
  ///
  /// In en, this message translates to:
  /// **'Usually {usual} · '**
  String usuallySave(String usual);

  /// No description provided for @savePct.
  ///
  /// In en, this message translates to:
  /// **'save {pct}%'**
  String savePct(int pct);

  /// No description provided for @usuallyPerMonth.
  ///
  /// In en, this message translates to:
  /// **'Usually {usual}/month · '**
  String usuallyPerMonth(String usual);

  /// No description provided for @lifetimeDeal.
  ///
  /// In en, this message translates to:
  /// **'lifetime deal'**
  String get lifetimeDeal;

  /// No description provided for @moreToUnlockPct.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more to unlock {pct}% off} other{{count} more to unlock {pct}% off}}'**
  String moreToUnlockPct(int count, int pct);

  /// No description provided for @moreToUnlockLifetime.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more to unlock the lifetime price} other{{count} more to unlock the lifetime price}}'**
  String moreToUnlockLifetime(int count);

  /// No description provided for @poolForming.
  ///
  /// In en, this message translates to:
  /// **'Pool {number} forming'**
  String poolForming(int number);

  /// No description provided for @termsMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get termsMonthly;

  /// No description provided for @termsOneOff.
  ///
  /// In en, this message translates to:
  /// **'One-off'**
  String get termsOneOff;

  /// No description provided for @termsFixedPool.
  ///
  /// In en, this message translates to:
  /// **'{months}-month pool'**
  String termsFixedPool(int months);

  /// No description provided for @termsRolling.
  ///
  /// In en, this message translates to:
  /// **'rolling'**
  String get termsRolling;

  /// No description provided for @termsNotice.
  ///
  /// In en, this message translates to:
  /// **'{days} days\' notice to leave'**
  String termsNotice(int days);

  /// No description provided for @termsNoticeLastMonth.
  ///
  /// In en, this message translates to:
  /// **'{days} days\' notice, last month at {price}'**
  String termsNoticeLastMonth(int days, String price);

  /// No description provided for @termsClosesIn.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{closes in 1 day if not started} other{closes in {days} days if not started}}'**
  String termsClosesIn(int days);

  /// No description provided for @noDealsYet.
  ///
  /// In en, this message translates to:
  /// **'No pools here yet.'**
  String get noDealsYet;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Pull down to try again.'**
  String get somethingWentWrong;

  /// No description provided for @comingNext.
  ///
  /// In en, this message translates to:
  /// **'Coming in the next update'**
  String get comingNext;

  /// No description provided for @invitedYouFromTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} from {business} has invited you to pool on {vendor}'**
  String invitedYouFromTitle(String name, String business, String vendor);
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
