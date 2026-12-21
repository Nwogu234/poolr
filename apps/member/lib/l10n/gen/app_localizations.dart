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

  /// No description provided for @welcomeSlide2Sub.
  ///
  /// In en, this message translates to:
  /// **'Your pool starts when {count} businesses are in. Nobody is charged before then.'**
  String welcomeSlide2Sub(int count);

  /// No description provided for @welcomeSlide3Sub.
  ///
  /// In en, this message translates to:
  /// **'When more businesses join, everyone\'s price drops from the next bill.'**
  String get welcomeSlide3Sub;

  /// No description provided for @welcomeFreeChip.
  ///
  /// In en, this message translates to:
  /// **'Free to join'**
  String get welcomeFreeChip;

  /// No description provided for @welcomeStartsChip.
  ///
  /// In en, this message translates to:
  /// **'{count} joined. It starts!'**
  String welcomeStartsChip(int count);

  /// No description provided for @welcomeNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get welcomeNext;

  /// No description provided for @welcomeSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get welcomeSkip;

  /// No description provided for @welcomeSlideOf.
  ///
  /// In en, this message translates to:
  /// **'Slide {page} of {total}'**
  String welcomeSlideOf(int page, int total);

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

  /// No description provided for @shareTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareTooltip;

  /// No description provided for @inviteBusinessTooltip.
  ///
  /// In en, this message translates to:
  /// **'Invite a business'**
  String get inviteBusinessTooltip;

  /// No description provided for @perMonthAllInLong.
  ///
  /// In en, this message translates to:
  /// **'per month, all in'**
  String get perMonthAllInLong;

  /// No description provided for @saveAYear.
  ///
  /// In en, this message translates to:
  /// **'save {amount} a year'**
  String saveAYear(String amount);

  /// No description provided for @joinedToUnlock.
  ///
  /// In en, this message translates to:
  /// **'{joined} joined · {more} more to unlock {price}'**
  String joinedToUnlock(int joined, int more, String price);

  /// No description provided for @joinedStarted.
  ///
  /// In en, this message translates to:
  /// **'{joined} joined · pool started'**
  String joinedStarted(int joined);

  /// No description provided for @maxSeats.
  ///
  /// In en, this message translates to:
  /// **'{max} max'**
  String maxSeats(int max);

  /// No description provided for @tierIn.
  ///
  /// In en, this message translates to:
  /// **'{n} in'**
  String tierIn(int n);

  /// No description provided for @dealFreeToJoin.
  ///
  /// In en, this message translates to:
  /// **'Free to join. Nobody is charged until {n} businesses are in. When more join, everyone\'s price drops from the next bill.'**
  String dealFreeToJoin(int n);

  /// No description provided for @termsUpFront.
  ///
  /// In en, this message translates to:
  /// **'The terms, up front'**
  String get termsUpFront;

  /// No description provided for @termBilling.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get termBilling;

  /// No description provided for @billingMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly, from the day the pool starts'**
  String get billingMonthly;

  /// No description provided for @termLength.
  ///
  /// In en, this message translates to:
  /// **'Pool length'**
  String get termLength;

  /// No description provided for @lengthFixed.
  ///
  /// In en, this message translates to:
  /// **'{months} months, then {price} or a new pool'**
  String lengthFixed(int months, String price);

  /// No description provided for @lengthRolling.
  ///
  /// In en, this message translates to:
  /// **'Rolling, no end date'**
  String get lengthRolling;

  /// No description provided for @termLeaving.
  ///
  /// In en, this message translates to:
  /// **'Leaving'**
  String get termLeaving;

  /// No description provided for @leavingFixed.
  ///
  /// In en, this message translates to:
  /// **'In for {months} months, unless someone takes your seat. Free to leave if Poolr upholds a problem with the vendor.'**
  String leavingFixed(int months);

  /// No description provided for @leavingRolling.
  ///
  /// In en, this message translates to:
  /// **'{days} days\' notice. Free to leave if someone takes your seat, or if Poolr upholds a problem with the vendor.'**
  String leavingRolling(int days);

  /// No description provided for @termIfLeaves.
  ///
  /// In en, this message translates to:
  /// **'If someone leaves'**
  String get termIfLeaves;

  /// No description provided for @ifLeavesValue.
  ///
  /// In en, this message translates to:
  /// **'Your price stays the same for up to {months} months. Whoever leaves pays for the first; Poolr\'s price guarantee covers the rest.'**
  String ifLeavesValue(int months);

  /// No description provided for @termData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get termData;

  /// No description provided for @dataValue.
  ///
  /// In en, this message translates to:
  /// **'Yours to export, any time'**
  String get dataValue;

  /// No description provided for @termHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden fees'**
  String get termHidden;

  /// No description provided for @hiddenValue.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get hiddenValue;

  /// No description provided for @stampTitle.
  ///
  /// In en, this message translates to:
  /// **'Poolr Stamp of Trust'**
  String get stampTitle;

  /// No description provided for @stampInspectedSince.
  ///
  /// In en, this message translates to:
  /// **'Inspected {month} · vetted since {since}'**
  String stampInspectedSince(String month, String since);

  /// No description provided for @firstInspectionDue.
  ///
  /// In en, this message translates to:
  /// **'First inspection due {month}'**
  String firstInspectionDue(String month);

  /// No description provided for @readFullReport.
  ///
  /// In en, this message translates to:
  /// **'Read the full report'**
  String get readFullReport;

  /// No description provided for @whatYouGet.
  ///
  /// In en, this message translates to:
  /// **'What you get'**
  String get whatYouGet;

  /// No description provided for @joinThePool.
  ///
  /// In en, this message translates to:
  /// **'Join the pool'**
  String get joinThePool;

  /// No description provided for @freeUntilStarts.
  ///
  /// In en, this message translates to:
  /// **'Free until it starts'**
  String get freeUntilStarts;

  /// No description provided for @lifetimeDealTitle.
  ///
  /// In en, this message translates to:
  /// **'Lifetime deal'**
  String get lifetimeDealTitle;

  /// No description provided for @onceAllIn.
  ///
  /// In en, this message translates to:
  /// **'once, all in'**
  String get onceAllIn;

  /// No description provided for @paysForItself.
  ///
  /// In en, this message translates to:
  /// **'Usually {usual} a month, so it pays for itself in {months} months.'**
  String paysForItself(String usual, int months);

  /// No description provided for @lifetimeProgress.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{{joined} joined · {more} more to unlock the lifetime price. Closes in 1 day if not started.} other{{joined} joined · {more} more to unlock the lifetime price. Closes in {days} days if not started.}}'**
  String lifetimeProgress(int days, int joined, int more);

  /// No description provided for @lifetimeMeansTitle.
  ///
  /// In en, this message translates to:
  /// **'What \"lifetime\" means here'**
  String get lifetimeMeansTitle;

  /// No description provided for @lifetimeMeansSub.
  ///
  /// In en, this message translates to:
  /// **'Written by {vendor}, checked by Poolr. This is the exact promise.'**
  String lifetimeMeansSub(String vendor);

  /// No description provided for @promiseFeatures.
  ///
  /// In en, this message translates to:
  /// **'Features'**
  String get promiseFeatures;

  /// No description provided for @promiseLimits.
  ///
  /// In en, this message translates to:
  /// **'Limits'**
  String get promiseLimits;

  /// No description provided for @promiseUpdates.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get promiseUpdates;

  /// No description provided for @promiseSupport.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get promiseSupport;

  /// No description provided for @promiseIfTheyClose.
  ///
  /// In en, this message translates to:
  /// **'If they close'**
  String get promiseIfTheyClose;

  /// No description provided for @promiseNotIncluded.
  ///
  /// In en, this message translates to:
  /// **'Not included'**
  String get promiseNotIncluded;

  /// No description provided for @joinForFree.
  ///
  /// In en, this message translates to:
  /// **'Join for free'**
  String get joinForFree;

  /// No description provided for @lifetimeCharge.
  ///
  /// In en, this message translates to:
  /// **'Charged {price} once, only when the {nth} business joins.'**
  String lifetimeCharge(String price, String nth);

  /// No description provided for @poolFullLead.
  ///
  /// In en, this message translates to:
  /// **'Pool {number} is full.'**
  String poolFullLead(int number);

  /// No description provided for @poolFullBody.
  ///
  /// In en, this message translates to:
  /// **' {seats} businesses are paying {price}. The next business to join starts Pool {next}, with the same prices and terms.'**
  String poolFullBody(int seats, String price, int next);

  /// No description provided for @priceAtSize.
  ///
  /// In en, this message translates to:
  /// **' /month at {n}'**
  String priceAtSize(int n);

  /// No description provided for @usuallyDownTo.
  ///
  /// In en, this message translates to:
  /// **'Usually {usual} · down to {price} at {n}'**
  String usuallyDownTo(String usual, String price, int n);

  /// No description provided for @poolJoined.
  ///
  /// In en, this message translates to:
  /// **'Pool {number} · {joined} joined'**
  String poolJoined(int number, int joined);

  /// No description provided for @moreToUnlockPricePct.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more to unlock {price}, {pct}% off} other{{count} more to unlock {price}, {pct}% off}}'**
  String moreToUnlockPricePct(int count, String price, int pct);

  /// No description provided for @waitForSeatTitle.
  ///
  /// In en, this message translates to:
  /// **'Rather wait for a seat in a full pool?'**
  String get waitForSeatTitle;

  /// No description provided for @waitForSeatBody.
  ///
  /// In en, this message translates to:
  /// **'If a seat frees up, it\'s offered to businesses waiting, Pro members first. You\'d pay {price}.'**
  String waitForSeatBody(String price);

  /// No description provided for @tellMeSeat.
  ///
  /// In en, this message translates to:
  /// **'Tell me if a seat frees up'**
  String get tellMeSeat;

  /// No description provided for @mergeNote.
  ///
  /// In en, this message translates to:
  /// **'If Pool {number} stays small, Poolr merges it with any other {vendor} pool when that lowers everyone\'s price.'**
  String mergeNote(int number, String vendor);

  /// No description provided for @joinPoolNumber.
  ///
  /// In en, this message translates to:
  /// **'Join Pool {number} for free'**
  String joinPoolNumber(int number);

  /// No description provided for @nobodyCharged.
  ///
  /// In en, this message translates to:
  /// **'Nobody is charged until {n} businesses join.'**
  String nobodyCharged(int n);

  /// No description provided for @vendorRegistered.
  ///
  /// In en, this message translates to:
  /// **'{town} · Companies House {companyNumber}'**
  String vendorRegistered(String town, String companyNumber);

  /// No description provided for @onPoolrSince.
  ///
  /// In en, this message translates to:
  /// **'On Poolr since {month}.'**
  String onPoolrSince(String month);

  /// No description provided for @stampInspectedHeader.
  ///
  /// In en, this message translates to:
  /// **'Poolr Stamp of Trust · Inspected {month}'**
  String stampInspectedHeader(String month);

  /// No description provided for @gradeOfFour.
  ///
  /// In en, this message translates to:
  /// **'Grade {n} of 4'**
  String gradeOfFour(int n);

  /// No description provided for @doesWell.
  ///
  /// In en, this message translates to:
  /// **'Does well'**
  String get doesWell;

  /// No description provided for @needsWork.
  ///
  /// In en, this message translates to:
  /// **'Needs work'**
  String get needsWork;

  /// No description provided for @readFullInspection.
  ///
  /// In en, this message translates to:
  /// **'Read the full inspection report'**
  String get readFullInspection;

  /// No description provided for @howVetted.
  ///
  /// In en, this message translates to:
  /// **'How Poolr vetted {vendor}'**
  String howVetted(String vendor);

  /// No description provided for @vetIdentityChecked.
  ///
  /// In en, this message translates to:
  /// **'Identity and Companies House checked'**
  String get vetIdentityChecked;

  /// No description provided for @vetProduct.
  ///
  /// In en, this message translates to:
  /// **'Product tested by our team'**
  String get vetProduct;

  /// No description provided for @vetTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms checked for hidden fees'**
  String get vetTerms;

  /// No description provided for @vetQuarterly.
  ///
  /// In en, this message translates to:
  /// **'Inspected every quarter'**
  String get vetQuarterly;

  /// No description provided for @fromMembers.
  ///
  /// In en, this message translates to:
  /// **'From pool members'**
  String get fromMembers;

  /// No description provided for @reviewsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 review} other{{count} reviews}}'**
  String reviewsCount(int count);

  /// No description provided for @verifiedMember.
  ///
  /// In en, this message translates to:
  /// **'Verified pool member · {reviewer}'**
  String verifiedMember(String reviewer);

  /// No description provided for @vettedThisWeek.
  ///
  /// In en, this message translates to:
  /// **'{vendor} passed Poolr\'s vetting this week. It\'s yet to have its first inspection, which is due in {month} once members have used it for a full quarter.'**
  String vettedThisWeek(String vendor, String month);

  /// No description provided for @vettedInMonth.
  ///
  /// In en, this message translates to:
  /// **'{vendor} passed Poolr\'s vetting in {since}. It\'s yet to have its first inspection, which is due in {month} once members have used it for a full quarter.'**
  String vettedInMonth(String vendor, String since, String month);

  /// No description provided for @whatVettingChecked.
  ///
  /// In en, this message translates to:
  /// **'What vetting checked'**
  String get whatVettingChecked;

  /// No description provided for @vetIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity and Companies House'**
  String get vetIdentity;

  /// No description provided for @firstInspectionDot.
  ///
  /// In en, this message translates to:
  /// **'First inspection · due {month}'**
  String firstInspectionDot(String month);

  /// No description provided for @moneyProtectedLead.
  ///
  /// In en, this message translates to:
  /// **'Your money is protected.'**
  String get moneyProtectedLead;

  /// No description provided for @moneyProtectedBody.
  ///
  /// In en, this message translates to:
  /// **' Poolr holds {vendor}\'s payments until the service is delivered, and longer for new vendors.'**
  String moneyProtectedBody(String vendor);

  /// No description provided for @noReviewsYet.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet. Members of the first pool will be asked for feedback after their first month.'**
  String get noReviewsYet;

  /// No description provided for @seeVendorPool.
  ///
  /// In en, this message translates to:
  /// **'See {vendor}\'s pool'**
  String seeVendorPool(String vendor);

  /// No description provided for @inspectionReport.
  ///
  /// In en, this message translates to:
  /// **'Inspection report'**
  String get inspectionReport;

  /// No description provided for @reportMeta.
  ///
  /// In en, this message translates to:
  /// **'Q{q} {year} · Inspected {date} · Next due {month}'**
  String reportMeta(int q, int year, String date, String month);

  /// No description provided for @overall.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get overall;

  /// No description provided for @gradeScore.
  ///
  /// In en, this message translates to:
  /// **'{grade} · {score}/100'**
  String gradeScore(String grade, int score);

  /// No description provided for @aiSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary, drafted with AI and checked by a Poolr inspector'**
  String get aiSummary;

  /// No description provided for @didRight.
  ///
  /// In en, this message translates to:
  /// **'What they did right'**
  String get didRight;

  /// No description provided for @fellShort.
  ///
  /// In en, this message translates to:
  /// **'Where they fell short'**
  String get fellShort;

  /// No description provided for @vendorResponse.
  ///
  /// In en, this message translates to:
  /// **'{vendor}\'s response'**
  String vendorResponse(String vendor);

  /// No description provided for @howReportMade.
  ///
  /// In en, this message translates to:
  /// **'How this report was made'**
  String get howReportMade;

  /// No description provided for @howReportMadeBody.
  ///
  /// In en, this message translates to:
  /// **'From delivery records, renewals, disputes and private member feedback. '**
  String get howReportMadeBody;

  /// No description provided for @seeEvidence.
  ///
  /// In en, this message translates to:
  /// **'See the evidence'**
  String get seeEvidence;

  /// No description provided for @howGradesWork.
  ///
  /// In en, this message translates to:
  /// **'How grades work'**
  String get howGradesWork;

  /// No description provided for @inboxTitle.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get inboxTitle;

  /// No description provided for @inboxSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get inboxSettings;

  /// No description provided for @inboxNeedsYou.
  ///
  /// In en, this message translates to:
  /// **'Needs you'**
  String get inboxNeedsYou;

  /// No description provided for @inboxToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get inboxToday;

  /// No description provided for @inboxThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get inboxThisWeek;

  /// No description provided for @inboxEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get inboxEarlier;

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{just now} =1{1 hr ago} other{{count} hrs ago}}'**
  String hoursAgo(int count);

  /// No description provided for @inboxEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get inboxEmpty;

  /// No description provided for @pledgeJoiningAs.
  ///
  /// In en, this message translates to:
  /// **'Joining the {vendor} pool as'**
  String pledgeJoiningAs(String vendor);

  /// No description provided for @pledgeBusinessLine.
  ///
  /// In en, this message translates to:
  /// **'{business} · {number}'**
  String pledgeBusinessLine(String business, String number);

  /// No description provided for @closeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeTooltip;

  /// No description provided for @pledgeYouPay.
  ///
  /// In en, this message translates to:
  /// **'You\'ll pay, per month, all in'**
  String get pledgeYouPay;

  /// No description provided for @pledgeYouPayOnce.
  ///
  /// In en, this message translates to:
  /// **'You\'ll pay once, all in'**
  String get pledgeYouPayOnce;

  /// No description provided for @orLess.
  ///
  /// In en, this message translates to:
  /// **'or less'**
  String get orLess;

  /// No description provided for @tierChip.
  ///
  /// In en, this message translates to:
  /// **'{n} in: {price}'**
  String tierChip(int n, String price);

  /// No description provided for @pledgeNothingTodayLead.
  ///
  /// In en, this message translates to:
  /// **'Nothing is charged today.'**
  String get pledgeNothingTodayLead;

  /// No description provided for @pledgeNothingTodayBody.
  ///
  /// In en, this message translates to:
  /// **' You\'ll be charged when the {nth} business joins. We\'ll tell you first.'**
  String pledgeNothingTodayBody(String nth);

  /// No description provided for @pledgeChangeMindLead.
  ///
  /// In en, this message translates to:
  /// **'Change your mind?'**
  String get pledgeChangeMindLead;

  /// No description provided for @pledgeChangeMindBody.
  ///
  /// In en, this message translates to:
  /// **' Cancel any time before the pool starts.'**
  String get pledgeChangeMindBody;

  /// No description provided for @pledgeFixedLead.
  ///
  /// In en, this message translates to:
  /// **'{months}-month pool.'**
  String pledgeFixedLead(int months);

  /// No description provided for @pledgeFixedBody.
  ///
  /// In en, this message translates to:
  /// **' Leave early only if someone takes your seat. Then {price}, or join a new pool. If someone else leaves, your price is protected for up to {protected} months.'**
  String pledgeFixedBody(String price, int protected);

  /// No description provided for @pledgeRollingLead.
  ///
  /// In en, this message translates to:
  /// **'Rolling pool.'**
  String get pledgeRollingLead;

  /// No description provided for @pledgeRollingBody.
  ///
  /// In en, this message translates to:
  /// **' Leave with {days} days\' notice. If someone else leaves, your price is protected for up to {protected} months.'**
  String pledgeRollingBody(int days, int protected);

  /// No description provided for @cardLine.
  ///
  /// In en, this message translates to:
  /// **'Business card ·· {last4}'**
  String cardLine(String last4);

  /// No description provided for @vatInvoiceTo.
  ///
  /// In en, this message translates to:
  /// **'VAT invoice to {email}'**
  String vatInvoiceTo(String email);

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @joinPayNothing.
  ///
  /// In en, this message translates to:
  /// **'Join the pool, pay nothing today'**
  String get joinPayNothing;

  /// No description provided for @agreePoolTermsLead.
  ///
  /// In en, this message translates to:
  /// **'By joining you agree to the '**
  String get agreePoolTermsLead;

  /// No description provided for @poolTermsLink.
  ///
  /// In en, this message translates to:
  /// **'pool terms'**
  String get poolTermsLink;

  /// No description provided for @noCardYet.
  ///
  /// In en, this message translates to:
  /// **'Add a card to join'**
  String get noCardYet;

  /// No description provided for @youreIn.
  ///
  /// In en, this message translates to:
  /// **'You\'re in'**
  String get youreIn;

  /// No description provided for @joinedMoreToStart.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more business and the {vendor} pool starts. Nothing has been charged.} other{{count} more businesses and the {vendor} pool starts. Nothing has been charged.}}'**
  String joinedMoreToStart(int count, String vendor);

  /// No description provided for @joinedStartedNow.
  ///
  /// In en, this message translates to:
  /// **'The {vendor} pool has started. Everyone is charged {price} today.'**
  String joinedStartedNow(String vendor, String price);

  /// No description provided for @joinedSeatsNote.
  ///
  /// In en, this message translates to:
  /// **'You are the highlighted seat. {start} businesses start the pool, {max} is the most.'**
  String joinedSeatsNote(int start, int max);

  /// No description provided for @knowSomeone.
  ///
  /// In en, this message translates to:
  /// **'Know someone who\'d want this?'**
  String get knowSomeone;

  /// No description provided for @knowSomeoneSub.
  ///
  /// In en, this message translates to:
  /// **'Each business that joins lowers everyone\'s price. At {max}, you\'d all pay {price} a month.'**
  String knowSomeoneSub(int max, String price);

  /// No description provided for @shareWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get shareWhatsApp;

  /// No description provided for @shareLinkedIn.
  ///
  /// In en, this message translates to:
  /// **'LinkedIn'**
  String get shareLinkedIn;

  /// No description provided for @shareEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get shareEmail;

  /// No description provided for @shareCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get shareCopyLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @shareMessageMonthly.
  ///
  /// In en, this message translates to:
  /// **'I\'m pooling with a few businesses to get {vendor} for {price} a month instead of {usual}. Want in? Nobody pays until {n} of us join.'**
  String shareMessageMonthly(String vendor, String price, String usual, int n);

  /// No description provided for @shareMessageOneOff.
  ///
  /// In en, this message translates to:
  /// **'I\'m pooling with a few businesses to get {vendor} for {price} instead of {usual}. Want in? Nobody pays until {n} of us join.'**
  String shareMessageOneOff(String vendor, String price, String usual, int n);

  /// No description provided for @shareEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'Join our {vendor} pool on Poolr'**
  String shareEmailSubject(String vendor);

  /// No description provided for @editMessage.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get editMessage;

  /// No description provided for @doneEditing.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneEditing;

  /// No description provided for @goToMyPool.
  ///
  /// In en, this message translates to:
  /// **'Go to my pool'**
  String get goToMyPool;

  /// No description provided for @followOnWebLead.
  ///
  /// In en, this message translates to:
  /// **'You can follow your pool on the web. Want alerts on your phone? '**
  String get followOnWebLead;

  /// No description provided for @getTheApp.
  ///
  /// In en, this message translates to:
  /// **'Get the app'**
  String get getTheApp;

  /// No description provided for @followOnWebTail.
  ///
  /// In en, this message translates to:
  /// **' and sign in with the same email.'**
  String get followOnWebTail;

  /// No description provided for @myPoolsTitle.
  ///
  /// In en, this message translates to:
  /// **'My Pools'**
  String get myPoolsTitle;

  /// No description provided for @startAPool.
  ///
  /// In en, this message translates to:
  /// **'Start a pool'**
  String get startAPool;

  /// No description provided for @youPayMonthly.
  ///
  /// In en, this message translates to:
  /// **'You pay each month'**
  String get youPayMonthly;

  /// No description provided for @savedThisYear.
  ///
  /// In en, this message translates to:
  /// **'Saved so far this year'**
  String get savedThisYear;

  /// No description provided for @nextPaymentLine.
  ///
  /// In en, this message translates to:
  /// **'Next payment {amount} to {vendor} on {date}'**
  String nextPaymentLine(String amount, String vendor, String date);

  /// No description provided for @groupNeedsYou.
  ///
  /// In en, this message translates to:
  /// **'Needs you'**
  String get groupNeedsYou;

  /// No description provided for @groupLive.
  ///
  /// In en, this message translates to:
  /// **'Live pools'**
  String get groupLive;

  /// No description provided for @groupFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get groupFinished;

  /// No description provided for @poolOfToStart.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{joined} of {start} · 1 more to start} other{{joined} of {start} · {count} more to start}}'**
  String poolOfToStart(int count, int joined, int start);

  /// No description provided for @livePoolLine.
  ///
  /// In en, this message translates to:
  /// **'{price}/month · {count} businesses'**
  String livePoolLine(String price, int count);

  /// No description provided for @livePoolFull.
  ///
  /// In en, this message translates to:
  /// **'{price}/month · {count} businesses · full'**
  String livePoolFull(String price, int count);

  /// No description provided for @endedPoolLine.
  ///
  /// In en, this message translates to:
  /// **'{months}-month pool ended {date}'**
  String endedPoolLine(int months, String date);

  /// No description provided for @endedLine.
  ///
  /// In en, this message translates to:
  /// **'Ended {date}'**
  String endedLine(String date);

  /// No description provided for @statusShareIt.
  ///
  /// In en, this message translates to:
  /// **'Share it'**
  String get statusShareIt;

  /// No description provided for @statusLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get statusLive;

  /// No description provided for @statusEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get statusEnded;

  /// No description provided for @noPoolsYet.
  ///
  /// In en, this message translates to:
  /// **'You\'re not in any pools yet. Join one from Poolr Deals.'**
  String get noPoolsYet;

  /// No description provided for @poolTitle.
  ///
  /// In en, this message translates to:
  /// **'{vendor} pool'**
  String poolTitle(String vendor);

  /// No description provided for @startedByLine.
  ///
  /// In en, this message translates to:
  /// **'Started by {who}'**
  String startedByLine(String who);

  /// No description provided for @backToMyPools.
  ///
  /// In en, this message translates to:
  /// **'Back to My Pools'**
  String get backToMyPools;

  /// No description provided for @waitingToStart.
  ///
  /// In en, this message translates to:
  /// **'Waiting to start'**
  String get waitingToStart;

  /// No description provided for @poolLiveHero.
  ///
  /// In en, this message translates to:
  /// **'Live · {count} businesses'**
  String poolLiveHero(int count);

  /// No description provided for @heroToUnlock.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more to unlock {price}, {pct}% off} other{{count} more to unlock {price}, {pct}% off}}'**
  String heroToUnlock(int count, String price, int pct);

  /// No description provided for @heroPaying.
  ///
  /// In en, this message translates to:
  /// **'You\'re paying {price} a month'**
  String heroPaying(String price);

  /// No description provided for @heroJoined.
  ///
  /// In en, this message translates to:
  /// **'{count} joined'**
  String heroJoined(int count);

  /// No description provided for @heroStartsAt.
  ///
  /// In en, this message translates to:
  /// **'starts at {n}'**
  String heroStartsAt(int n);

  /// No description provided for @heroFullAt.
  ///
  /// In en, this message translates to:
  /// **'full at {n}'**
  String heroFullAt(int n);

  /// No description provided for @inviteABusiness.
  ///
  /// In en, this message translates to:
  /// **'Invite a business'**
  String get inviteABusiness;

  /// No description provided for @yourPrice.
  ///
  /// In en, this message translates to:
  /// **'Your price'**
  String get yourPrice;

  /// No description provided for @tierAt.
  ///
  /// In en, this message translates to:
  /// **'At {n}'**
  String tierAt(int n);

  /// No description provided for @chargedWhenStarts.
  ///
  /// In en, this message translates to:
  /// **'You\'ll be charged {price} when the {nth} business joins, then monthly. Your card ·· {last4} is saved, not charged.'**
  String chargedWhenStarts(String price, String nth, String last4);

  /// No description provided for @whosIn.
  ///
  /// In en, this message translates to:
  /// **'Who\'s in'**
  String get whosIn;

  /// No description provided for @startedThePool.
  ///
  /// In en, this message translates to:
  /// **'Started the pool · {date}'**
  String startedThePool(String date);

  /// No description provided for @joinedToday.
  ///
  /// In en, this message translates to:
  /// **'Joined today'**
  String get joinedToday;

  /// No description provided for @joinedOn.
  ///
  /// In en, this message translates to:
  /// **'Joined {date}'**
  String joinedOn(String date);

  /// No description provided for @openSeat.
  ///
  /// In en, this message translates to:
  /// **'Open seat'**
  String get openSeat;

  /// No description provided for @membersPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Members see business names only, never card or contact details.'**
  String get membersPrivacy;

  /// No description provided for @commentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get commentsTitle;

  /// No description provided for @seeAllCount.
  ///
  /// In en, this message translates to:
  /// **'See all {count}'**
  String seeAllCount(int count);

  /// No description provided for @replyCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Reply · 1 reply} other{Reply · {count} replies}}'**
  String replyCount(int count);

  /// No description provided for @replyLabel.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get replyLabel;

  /// No description provided for @addAComment.
  ///
  /// In en, this message translates to:
  /// **'Add a comment'**
  String get addAComment;

  /// No description provided for @dictateComment.
  ///
  /// In en, this message translates to:
  /// **'Dictate a comment'**
  String get dictateComment;

  /// No description provided for @paymentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get paymentsTitle;

  /// No description provided for @noPaymentsYet.
  ///
  /// In en, this message translates to:
  /// **'No payments yet. Your first one will show here with its VAT invoice.'**
  String get noPaymentsYet;

  /// No description provided for @poolTerms.
  ///
  /// In en, this message translates to:
  /// **'Pool terms'**
  String get poolTerms;

  /// No description provided for @cancelMyPledge.
  ///
  /// In en, this message translates to:
  /// **'Cancel my pledge'**
  String get cancelMyPledge;

  /// No description provided for @freeUntilPoolStarts.
  ///
  /// In en, this message translates to:
  /// **'Free until the pool starts'**
  String get freeUntilPoolStarts;

  /// No description provided for @cancelPledgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel your pledge?'**
  String get cancelPledgeTitle;

  /// No description provided for @cancelPledgeBody.
  ///
  /// In en, this message translates to:
  /// **'Your seat in the {vendor} pool will be freed. You won\'t be charged.'**
  String cancelPledgeBody(String vendor);

  /// No description provided for @keepMyPledge.
  ///
  /// In en, this message translates to:
  /// **'Keep my pledge'**
  String get keepMyPledge;

  /// No description provided for @commentsHeader.
  ///
  /// In en, this message translates to:
  /// **'{vendor} pool · Comments'**
  String commentsHeader(String vendor);

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterQuestions.
  ///
  /// In en, this message translates to:
  /// **'Questions for {vendor}'**
  String filterQuestions(String vendor);

  /// No description provided for @filterPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get filterPinned;

  /// No description provided for @pinnedLead.
  ///
  /// In en, this message translates to:
  /// **'Pinned by Poolr:'**
  String get pinnedLead;

  /// No description provided for @pinnedBody.
  ///
  /// In en, this message translates to:
  /// **' Comments are visible to everyone in this pool and to {vendor}. Never share card or bank details here.'**
  String pinnedBody(String vendor);

  /// No description provided for @badgeTrusted.
  ///
  /// In en, this message translates to:
  /// **'Trusted'**
  String get badgeTrusted;

  /// No description provided for @badgeLongStanding.
  ///
  /// In en, this message translates to:
  /// **'Long-standing'**
  String get badgeLongStanding;

  /// No description provided for @badgeVendor.
  ///
  /// In en, this message translates to:
  /// **'Vendor'**
  String get badgeVendor;

  /// No description provided for @questionFor.
  ///
  /// In en, this message translates to:
  /// **'QUESTION FOR {vendor}'**
  String questionFor(String vendor);

  /// No description provided for @waitingForVendor.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {vendor} · they usually reply within {within}'**
  String waitingForVendor(String vendor, String within);

  /// No description provided for @withinADay.
  ///
  /// In en, this message translates to:
  /// **'a day'**
  String get withinADay;

  /// No description provided for @withinHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{an hour} other{{count} hours}}'**
  String withinHours(int count);

  /// No description provided for @withinDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String withinDays(int count);

  /// No description provided for @commentsFooter.
  ///
  /// In en, this message translates to:
  /// **'Comments stay with the pool. Replies go into threads, so nothing gets lost.'**
  String get commentsFooter;

  /// No description provided for @askVendor.
  ///
  /// In en, this message translates to:
  /// **'Ask {vendor}'**
  String askVendor(String vendor);

  /// No description provided for @sendComment.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get sendComment;

  /// No description provided for @replyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String replyingTo(String name);

  /// No description provided for @cancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelReply;

  /// No description provided for @commentHasPaymentDetails.
  ///
  /// In en, this message translates to:
  /// **'For your safety, comments can\'t include card or bank details.'**
  String get commentHasPaymentDetails;

  /// No description provided for @commentRateLimited.
  ///
  /// In en, this message translates to:
  /// **'You\'re posting quickly. Wait a moment and try again.'**
  String get commentRateLimited;

  /// No description provided for @likeCount.
  ///
  /// In en, this message translates to:
  /// **'Like, {count}'**
  String likeCount(int count);

  /// No description provided for @timeYesterday.
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get timeYesterday;

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} days ago'**
  String timeDaysAgo(int count);

  /// No description provided for @inviteBusinesses.
  ///
  /// In en, this message translates to:
  /// **'Invite businesses'**
  String get inviteBusinesses;

  /// No description provided for @shareSheetSub.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{{vendor} pool. Each extra business lowers everyone\'s price.} =1{{vendor} pool · 1 more starts it. Each extra business lowers everyone\'s price.} other{{vendor} pool · {count} more start it. Each extra business lowers everyone\'s price.}}'**
  String shareSheetSub(int count, String vendor);

  /// No description provided for @orInviteByEmail.
  ///
  /// In en, this message translates to:
  /// **'Or invite by email'**
  String get orInviteByEmail;

  /// No description provided for @businessEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Business email'**
  String get businessEmailLabel;

  /// No description provided for @businessEmailHint.
  ///
  /// In en, this message translates to:
  /// **'name@business.co.uk'**
  String get businessEmailHint;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @inviteSent.
  ///
  /// In en, this message translates to:
  /// **'Invite sent to {email}'**
  String inviteSent(String email);

  /// No description provided for @sharePrivacy.
  ///
  /// In en, this message translates to:
  /// **'People you invite see the deal, the vendor\'s grade and who\'s in. They don\'t see your card or contact details.'**
  String get sharePrivacy;

  /// No description provided for @invitedYouFromTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} from {business} has invited you to pool on {vendor}'**
  String invitedYouFromTitle(String name, String business, String vendor);

  /// No description provided for @shareMessageLifetime.
  ///
  /// In en, this message translates to:
  /// **'I\'m pooling with a few businesses to get {vendor} for life for {price}, instead of {usual} a month. Want in? Nobody pays until {n} of us join.'**
  String shareMessageLifetime(String vendor, String price, String usual, int n);

  /// No description provided for @knowSomeoneSubOneOff.
  ///
  /// In en, this message translates to:
  /// **'Each business that joins lowers everyone\'s price. At {max}, you\'d all pay {price}.'**
  String knowSomeoneSubOneOff(int max, String price);

  /// No description provided for @knowSomeoneSubSingle.
  ///
  /// In en, this message translates to:
  /// **'The {price} price unlocks when {n} businesses are in.'**
  String knowSomeoneSubSingle(String price, int n);

  /// No description provided for @liveRollingPill.
  ///
  /// In en, this message translates to:
  /// **'Live · rolling'**
  String get liveRollingPill;

  /// No description provided for @liveFixedPill.
  ///
  /// In en, this message translates to:
  /// **'Live · {months} months'**
  String liveFixedPill(int months);

  /// No description provided for @seatOpenBannerLead.
  ///
  /// In en, this message translates to:
  /// **'{name} is leaving on {date}.'**
  String seatOpenBannerLead(String name, String date);

  /// No description provided for @seatOpenBannerBody.
  ///
  /// In en, this message translates to:
  /// **' Your price stays {price} for up to {months} months. {name} pays for the first, and Poolr\'s price guarantee covers up to {more} more.'**
  String seatOpenBannerBody(String price, int months, String name, int more);

  /// No description provided for @seatOpenBannerBodyNoGuarantee.
  ///
  /// In en, this message translates to:
  /// **' Your price stays {price} for a month. {name} pays for it.'**
  String seatOpenBannerBodyNoGuarantee(String price, String name);

  /// No description provided for @whatHappensToPrice.
  ///
  /// In en, this message translates to:
  /// **'What happens to your price'**
  String get whatHappensToPrice;

  /// No description provided for @stepNowTo.
  ///
  /// In en, this message translates to:
  /// **'Now to {date}'**
  String stepNowTo(String date);

  /// No description provided for @stepNowToNote.
  ///
  /// In en, this message translates to:
  /// **'{name} works their notice and keeps paying'**
  String stepNowToNote(String name);

  /// No description provided for @stepDateRange.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String stepDateRange(String from, String to);

  /// No description provided for @stepProtected.
  ///
  /// In en, this message translates to:
  /// **'{price}, protected'**
  String stepProtected(String price);

  /// No description provided for @stepProtectedNote.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s last month at the full price covers the empty seat'**
  String stepProtectedNote(String name);

  /// No description provided for @stepGuarantee.
  ///
  /// In en, this message translates to:
  /// **'{price}, Poolr price guarantee'**
  String stepGuarantee(String price);

  /// No description provided for @stepGuaranteeNote.
  ///
  /// In en, this message translates to:
  /// **'If the seat is still empty, Poolr pays the difference from its own fee'**
  String get stepGuaranteeNote;

  /// No description provided for @stepFromIfEmpty.
  ///
  /// In en, this message translates to:
  /// **'From {date}, if still empty'**
  String stepFromIfEmpty(String date);

  /// No description provided for @stepFromIfEmptyNote.
  ///
  /// In en, this message translates to:
  /// **'The {count}-business price. Back to {price} the moment someone joins'**
  String stepFromIfEmptyNote(int count, String price);

  /// No description provided for @fillSeatTitle.
  ///
  /// In en, this message translates to:
  /// **'Fill the seat and nothing changes'**
  String get fillSeatTitle;

  /// No description provided for @fillSeatBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{You can share the open seat with businesses you know.} =1{Poolr is offering it to 1 business waiting for {vendor}. You can share it too.} other{Poolr is offering it to {count} businesses waiting for {vendor}. You can share it too.}}'**
  String fillSeatBody(int count, String vendor);

  /// No description provided for @shareOpenSeat.
  ///
  /// In en, this message translates to:
  /// **'Share the open seat'**
  String get shareOpenSeat;

  /// No description provided for @mergingLead.
  ///
  /// In en, this message translates to:
  /// **'Merging:'**
  String get mergingLead;

  /// No description provided for @mergingBody.
  ///
  /// In en, this message translates to:
  /// **' if another {vendor} pool can join yours and everyone\'s price goes down, Poolr merges them automatically. It never merges to a higher price.'**
  String mergingBody(String vendor);

  /// No description provided for @memberYou.
  ///
  /// In en, this message translates to:
  /// **'{name} · you'**
  String memberYou(String name);

  /// No description provided for @memberLeaving.
  ///
  /// In en, this message translates to:
  /// **'{name} · leaving {date}'**
  String memberLeaving(String name, String date);

  /// No description provided for @leaveThisPool.
  ///
  /// In en, this message translates to:
  /// **'Leave this pool'**
  String get leaveThisPool;

  /// No description provided for @leavePoolTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave the {vendor} pool'**
  String leavePoolTitle(String vendor);

  /// No description provided for @whyLeaving.
  ///
  /// In en, this message translates to:
  /// **'Why are you leaving?'**
  String get whyLeaving;

  /// No description provided for @whyLeavingRolling.
  ///
  /// In en, this message translates to:
  /// **'This is a rolling pool. Whoever leaves covers the cost of the empty seat, so the others\' price doesn\'t jump.'**
  String get whyLeavingRolling;

  /// No description provided for @leaveShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Bring someone to take my seat'**
  String get leaveShareTitle;

  /// No description provided for @leaveShareBody.
  ///
  /// In en, this message translates to:
  /// **'Share a link. When they join, you leave straight away.'**
  String get leaveShareBody;

  /// No description provided for @leaveFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get leaveFree;

  /// No description provided for @leaveShareCta.
  ///
  /// In en, this message translates to:
  /// **'Share my seat'**
  String get leaveShareCta;

  /// No description provided for @leaveShareNote.
  ///
  /// In en, this message translates to:
  /// **'You keep your seat until someone joins.'**
  String get leaveShareNote;

  /// No description provided for @leaveNoticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Give {days} days\' notice'**
  String leaveNoticeTitle(int days);

  /// No description provided for @leaveNoticeBody.
  ///
  /// In en, this message translates to:
  /// **'You pay {price} until {date}. Your last month is at {vendor}\'s normal price, {normal}, charged today. If your seat stays empty, that keeps everyone else at {price} for a month, then Poolr\'s price guarantee takes over.'**
  String leaveNoticeBody(String price, String date, String vendor, String normal);

  /// No description provided for @leaveNoticeCta.
  ///
  /// In en, this message translates to:
  /// **'Give notice and pay {amount}'**
  String leaveNoticeCta(String amount);

  /// No description provided for @leaveNoticeNote.
  ///
  /// In en, this message translates to:
  /// **'If someone takes your seat during your notice, you get the extra back.'**
  String get leaveNoticeNote;

  /// No description provided for @leaveProblemTitle.
  ///
  /// In en, this message translates to:
  /// **'Something is wrong with {vendor}'**
  String leaveProblemTitle(String vendor);

  /// No description provided for @leaveProblemBody.
  ///
  /// In en, this message translates to:
  /// **'Tell Poolr what\'s happened. If we agree, you leave with no extra charge and {vendor} covers the cost.'**
  String leaveProblemBody(String vendor);

  /// No description provided for @leaveProblemPrice.
  ///
  /// In en, this message translates to:
  /// **'£0 if upheld'**
  String get leaveProblemPrice;

  /// No description provided for @leaveProblemCta.
  ///
  /// In en, this message translates to:
  /// **'Report the problem'**
  String get leaveProblemCta;

  /// No description provided for @leaveProblemNote.
  ///
  /// In en, this message translates to:
  /// **'{vendor} has 2 working days to reply. Their payment is held meanwhile.'**
  String leaveProblemNote(String vendor);

  /// No description provided for @leaveFixedNote.
  ///
  /// In en, this message translates to:
  /// **'Fixed-term pools (3, 6 or 12 months) work differently: you\'re in for the term unless someone takes your seat.'**
  String get leaveFixedNote;

  /// No description provided for @noticeGiven.
  ///
  /// In en, this message translates to:
  /// **'Notice given. You leave on {date}.'**
  String noticeGiven(String date);

  /// No description provided for @whatDoYouNeed.
  ///
  /// In en, this message translates to:
  /// **'What do you need?'**
  String get whatDoYouNeed;

  /// No description provided for @needHint.
  ///
  /// In en, this message translates to:
  /// **'For example: payroll for 8 staff, under £40 a month'**
  String get needHint;

  /// No description provided for @speakTooltip.
  ///
  /// In en, this message translates to:
  /// **'Say what you need'**
  String get speakTooltip;

  /// No description provided for @typeOrSpeak.
  ///
  /// In en, this message translates to:
  /// **'Type, or tap the mic and speak'**
  String get typeOrSpeak;

  /// No description provided for @poolsYouCouldJoin.
  ///
  /// In en, this message translates to:
  /// **'Pools you could join now'**
  String get poolsYouCouldJoin;

  /// No description provided for @suggestionLine.
  ///
  /// In en, this message translates to:
  /// **'{grade} · {joined} of {start} joined · {more} more to start'**
  String suggestionLine(String grade, int joined, int start, int more);

  /// No description provided for @joiningQuickest.
  ///
  /// In en, this message translates to:
  /// **'Joining a pool that\'s already filling is the quickest way in.'**
  String get joiningQuickest;

  /// No description provided for @orStartYourOwn.
  ///
  /// In en, this message translates to:
  /// **'Or start your own'**
  String get orStartYourOwn;

  /// No description provided for @whichVendor.
  ///
  /// In en, this message translates to:
  /// **'Which vendor?'**
  String get whichVendor;

  /// No description provided for @vendorHint.
  ///
  /// In en, this message translates to:
  /// **'Vendor name'**
  String get vendorHint;

  /// No description provided for @notOnPoolrYet.
  ///
  /// In en, this message translates to:
  /// **'{vendor} isn\'t a Poolr vendor yet. You have two options:'**
  String notOnPoolrYet(String vendor);

  /// No description provided for @startConnectPool.
  ///
  /// In en, this message translates to:
  /// **'Start a Connect pool'**
  String get startConnectPool;

  /// No description provided for @connectOptionBody.
  ///
  /// In en, this message translates to:
  /// **'Find other businesses who want {vendor} and arrange it together, directly with {vendor}. Payments happen outside Poolr and aren\'t protected.'**
  String connectOptionBody(String vendor);

  /// No description provided for @proBadge.
  ///
  /// In en, this message translates to:
  /// **'PRO'**
  String get proBadge;

  /// No description provided for @inviteVendorToPoolr.
  ///
  /// In en, this message translates to:
  /// **'Invite {vendor} to Poolr'**
  String inviteVendorToPoolr(String vendor);

  /// No description provided for @inviteOptionBody.
  ///
  /// In en, this message translates to:
  /// **'We ask them to apply. If they pass vetting, you can start a full pool with payments and protection.'**
  String get inviteOptionBody;

  /// No description provided for @forPoolrVendorLead.
  ///
  /// In en, this message translates to:
  /// **'For a Poolr vendor, starting a pool is free, with payments and protection. '**
  String get forPoolrVendorLead;

  /// No description provided for @startVendorPool.
  ///
  /// In en, this message translates to:
  /// **'Start a {vendor} pool'**
  String startVendorPool(String vendor);

  /// No description provided for @connectFreeToJoin.
  ///
  /// In en, this message translates to:
  /// **'Joining a Connect pool is free. Only starting one needs Pro.'**
  String get connectFreeToJoin;

  /// No description provided for @connectPoolTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect pool'**
  String get connectPoolTitle;

  /// No description provided for @connectWarningLead.
  ///
  /// In en, this message translates to:
  /// **'Arranged outside Poolr. Not protected.'**
  String get connectWarningLead;

  /// No description provided for @connectWarningBody.
  ///
  /// In en, this message translates to:
  /// **' {vendor} isn\'t a Poolr vendor, so no money goes through Poolr. There\'s no Stamp of Trust, no held payments and no disputes.'**
  String connectWarningBody(String vendor);

  /// No description provided for @connectStartedBy.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Started by {name} · 1 business interested} other{Started by {name} · {count} businesses interested}}'**
  String connectStartedBy(int count, String name);

  /// No description provided for @bringOntoPoolr.
  ///
  /// In en, this message translates to:
  /// **'Bring {vendor} onto Poolr'**
  String bringOntoPoolr(String vendor);

  /// No description provided for @bringOntoPoolrBody.
  ///
  /// In en, this message translates to:
  /// **'If {vendor} passes vetting, this can become a full Poolr pool with one price, payments and protection.'**
  String bringOntoPoolrBody(String vendor);

  /// No description provided for @inviteAsks.
  ///
  /// In en, this message translates to:
  /// **'{asked} of {count} members have asked'**
  String inviteAsks(int asked, int count);

  /// No description provided for @youAsked.
  ///
  /// In en, this message translates to:
  /// **'You\'ve asked Poolr to invite {vendor}.'**
  String youAsked(String vendor);

  /// No description provided for @whosInterested.
  ///
  /// In en, this message translates to:
  /// **'Who\'s interested'**
  String get whosInterested;

  /// No description provided for @startedIt.
  ///
  /// In en, this message translates to:
  /// **'{name} · started it'**
  String startedIt(String name);

  /// No description provided for @joinSharesName.
  ///
  /// In en, this message translates to:
  /// **'Joining shares your business name with this group only.'**
  String get joinSharesName;

  /// No description provided for @connectJoined.
  ///
  /// In en, this message translates to:
  /// **'You\'re in this Connect pool.'**
  String get connectJoined;

  /// No description provided for @proTitle.
  ///
  /// In en, this message translates to:
  /// **'Poolr Pro'**
  String get proTitle;

  /// No description provided for @proHeading.
  ///
  /// In en, this message translates to:
  /// **'Do more with Poolr'**
  String get proHeading;

  /// No description provided for @proSub.
  ///
  /// In en, this message translates to:
  /// **'Pools for Poolr vendors are always free. Pro is for businesses who want more.'**
  String get proSub;

  /// No description provided for @proPerk1.
  ///
  /// In en, this message translates to:
  /// **'Start Connect pools'**
  String get proPerk1;

  /// No description provided for @proPerk1Body.
  ///
  /// In en, this message translates to:
  /// **'Find businesses for any tool, even if the vendor isn\'t on Poolr'**
  String get proPerk1Body;

  /// No description provided for @proPerk2.
  ///
  /// In en, this message translates to:
  /// **'Early access to new deals'**
  String get proPerk2;

  /// No description provided for @proPerk2Body.
  ///
  /// In en, this message translates to:
  /// **'See new vendors 48 hours before everyone else'**
  String get proPerk2Body;

  /// No description provided for @proPerk3.
  ///
  /// In en, this message translates to:
  /// **'First in line for freed seats'**
  String get proPerk3;

  /// No description provided for @proPerk3Body.
  ///
  /// In en, this message translates to:
  /// **'When someone leaves a full pool, you\'re offered the seat first'**
  String get proPerk3Body;

  /// No description provided for @proPerk4.
  ///
  /// In en, this message translates to:
  /// **'Priority disputes'**
  String get proPerk4;

  /// No description provided for @proPerk4Body.
  ///
  /// In en, this message translates to:
  /// **'A Poolr reviewer picks up your case first'**
  String get proPerk4Body;

  /// No description provided for @proPerk5.
  ///
  /// In en, this message translates to:
  /// **'More pools at once'**
  String get proPerk5;

  /// No description provided for @proPerk5Body.
  ///
  /// In en, this message translates to:
  /// **'Up to 15 pools, instead of 5'**
  String get proPerk5Body;

  /// No description provided for @proJoiningFree.
  ///
  /// In en, this message translates to:
  /// **'Joining any pool, including Connect pools, stays free.'**
  String get proJoiningFree;

  /// No description provided for @startPro.
  ///
  /// In en, this message translates to:
  /// **'Start Pro · {price} a month'**
  String startPro(String price);

  /// No description provided for @proCancelNote.
  ///
  /// In en, this message translates to:
  /// **'Cancel any time. Price shown is an example.'**
  String get proCancelNote;

  /// No description provided for @listeningOr.
  ///
  /// In en, this message translates to:
  /// **'Listening… or '**
  String get listeningOr;

  /// No description provided for @typeInstead.
  ///
  /// In en, this message translates to:
  /// **'type instead'**
  String get typeInstead;

  /// No description provided for @micUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech isn\'t available on this phone. Type what you need instead.'**
  String get micUnavailable;

  /// No description provided for @notOnPoolrConnect.
  ///
  /// In en, this message translates to:
  /// **'{vendor} isn\'t a Poolr vendor yet. Start a Connect pool to find other businesses who want it. Once it\'s set up, you can invite {vendor} to Poolr from there.'**
  String notOnPoolrConnect(String vendor);

  /// No description provided for @onPoolrLead.
  ///
  /// In en, this message translates to:
  /// **'{vendor} is on Poolr, so starting a pool is free and your payments are protected. '**
  String onPoolrLead(String vendor);

  /// No description provided for @fillSeatBodyQueue.
  ///
  /// In en, this message translates to:
  /// **'Poolr is offering it to businesses in the queue for {vendor}. You can share it too.'**
  String fillSeatBodyQueue(String vendor);

  /// No description provided for @joinToInvite.
  ///
  /// In en, this message translates to:
  /// **'Join this Connect pool to invite {vendor} to Poolr.'**
  String joinToInvite(String vendor);

  /// No description provided for @inviteVendorSub.
  ///
  /// In en, this message translates to:
  /// **'Share this with someone you know at {vendor}, or let Poolr email them.'**
  String inviteVendorSub(String vendor);

  /// No description provided for @vendorShareMessage.
  ///
  /// In en, this message translates to:
  /// **'Hi {vendor} team. {count} businesses want to use {vendor} together through Poolr. You can apply to join Poolr here:'**
  String vendorShareMessage(String vendor, int count);

  /// No description provided for @vendorEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'{count} businesses want {vendor} on Poolr'**
  String vendorEmailSubject(int count, String vendor);

  /// No description provided for @orPoolrEmails.
  ///
  /// In en, this message translates to:
  /// **'Or Poolr emails them'**
  String get orPoolrEmails;

  /// No description provided for @vendorEmailHint.
  ///
  /// In en, this message translates to:
  /// **'name@company.com'**
  String get vendorEmailHint;

  /// No description provided for @vendorInviteThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks, we\'ll let them know.'**
  String get vendorInviteThanks;

  /// No description provided for @vendorInviteBadEmail.
  ///
  /// In en, this message translates to:
  /// **'Check the email address.'**
  String get vendorInviteBadEmail;

  /// No description provided for @vendorInviteRateLimited.
  ///
  /// In en, this message translates to:
  /// **'You\'ve sent today\'s invites. Try again tomorrow.'**
  String get vendorInviteRateLimited;

  /// No description provided for @disputesTitle.
  ///
  /// In en, this message translates to:
  /// **'Problems and disputes'**
  String get disputesTitle;

  /// No description provided for @disputesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get disputesOpen;

  /// No description provided for @disputesSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get disputesSettled;

  /// No description provided for @disputesCaseLine.
  ///
  /// In en, this message translates to:
  /// **'{vendor} pool · case {caseNumber}'**
  String disputesCaseLine(String vendor, String caseNumber);

  /// No description provided for @disputesStatusReviewing.
  ///
  /// In en, this message translates to:
  /// **'Reviewing'**
  String get disputesStatusReviewing;

  /// No description provided for @disputesStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get disputesStatusWaiting;

  /// No description provided for @disputesStatusReplied.
  ///
  /// In en, this message translates to:
  /// **'{vendor} replied'**
  String disputesStatusReplied(String vendor);

  /// No description provided for @disputesStepReported.
  ///
  /// In en, this message translates to:
  /// **'You reported it'**
  String get disputesStepReported;

  /// No description provided for @disputesScreenshots.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 screenshot} other{{count} screenshots}}'**
  String disputesScreenshots(int count);

  /// No description provided for @disputesStepReplied.
  ///
  /// In en, this message translates to:
  /// **'{vendor} replied'**
  String disputesStepReplied(String vendor);

  /// No description provided for @disputesStepWaiting.
  ///
  /// In en, this message translates to:
  /// **'{vendor} to reply'**
  String disputesStepWaiting(String vendor);

  /// No description provided for @disputesReplyBy.
  ///
  /// In en, this message translates to:
  /// **'By {date}'**
  String disputesReplyBy(String date);

  /// No description provided for @disputesStepReviewing.
  ///
  /// In en, this message translates to:
  /// **'Poolr is reviewing'**
  String get disputesStepReviewing;

  /// No description provided for @disputesStepPoolrReview.
  ///
  /// In en, this message translates to:
  /// **'Poolr review'**
  String get disputesStepPoolrReview;

  /// No description provided for @disputesDecideBy.
  ///
  /// In en, this message translates to:
  /// **'Now · we\'ll decide by {date}'**
  String disputesDecideBy(String date);

  /// No description provided for @disputesStepDecision.
  ///
  /// In en, this message translates to:
  /// **'Decision'**
  String get disputesStepDecision;

  /// No description provided for @disputesHeld.
  ///
  /// In en, this message translates to:
  /// **'{vendor}\'s payment for your seat is on hold until this is settled.'**
  String disputesHeld(String vendor);

  /// No description provided for @disputesAddEvidence.
  ///
  /// In en, this message translates to:
  /// **'Add evidence'**
  String get disputesAddEvidence;

  /// No description provided for @disputesMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get disputesMessage;

  /// No description provided for @disputesSettledLine.
  ///
  /// In en, this message translates to:
  /// **'{vendor} · settled {date}'**
  String disputesSettledLine(String vendor, String date);

  /// No description provided for @disputesRefunded.
  ///
  /// In en, this message translates to:
  /// **'{amount} refunded'**
  String disputesRefunded(String amount);

  /// No description provided for @disputesClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get disputesClosed;

  /// No description provided for @disputesWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get disputesWithdrawn;

  /// No description provided for @disputesReportCta.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get disputesReportCta;

  /// No description provided for @disputesTryVendorFirst.
  ///
  /// In en, this message translates to:
  /// **'Try the vendor first? Poolr steps in if it isn\'t sorted.'**
  String get disputesTryVendorFirst;

  /// No description provided for @disputesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No problems reported.'**
  String get disputesEmpty;

  /// No description provided for @disputesMessageTitle.
  ///
  /// In en, this message translates to:
  /// **'Message about case {caseNumber}'**
  String disputesMessageTitle(String caseNumber);

  /// No description provided for @disputesMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Write your message'**
  String get disputesMessageHint;

  /// No description provided for @disputesMessageSent.
  ///
  /// In en, this message translates to:
  /// **'Message sent'**
  String get disputesMessageSent;

  /// No description provided for @disputesStepNoReply.
  ///
  /// In en, this message translates to:
  /// **'No reply from {vendor}'**
  String disputesStepNoReply(String vendor);

  /// No description provided for @reportProblemTitle.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get reportProblemTitle;

  /// No description provided for @reportProblemWhichPool.
  ///
  /// In en, this message translates to:
  /// **'Which pool?'**
  String get reportProblemWhichPool;

  /// No description provided for @reportProblemPoolLine.
  ///
  /// In en, this message translates to:
  /// **'{price}/month · live since {month}'**
  String reportProblemPoolLine(String price, String month);

  /// No description provided for @reportProblemPoolPrice.
  ///
  /// In en, this message translates to:
  /// **'{price}/month'**
  String reportProblemPoolPrice(String price);

  /// No description provided for @reportProblemWhatWentWrong.
  ///
  /// In en, this message translates to:
  /// **'What went wrong?'**
  String get reportProblemWhatWentWrong;

  /// No description provided for @reportProblemNotAsDescribed.
  ///
  /// In en, this message translates to:
  /// **'Not as described'**
  String get reportProblemNotAsDescribed;

  /// No description provided for @reportProblemNotDelivered.
  ///
  /// In en, this message translates to:
  /// **'Not delivered'**
  String get reportProblemNotDelivered;

  /// No description provided for @reportProblemChargedWrongly.
  ///
  /// In en, this message translates to:
  /// **'Charged wrongly'**
  String get reportProblemChargedWrongly;

  /// No description provided for @reportProblemPoorSupport.
  ///
  /// In en, this message translates to:
  /// **'Poor support'**
  String get reportProblemPoorSupport;

  /// No description provided for @reportProblemSomethingElse.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reportProblemSomethingElse;

  /// No description provided for @reportProblemTellUs.
  ///
  /// In en, this message translates to:
  /// **'Tell us what happened'**
  String get reportProblemTellUs;

  /// No description provided for @reportProblemTypeOrSpeak.
  ///
  /// In en, this message translates to:
  /// **'Type or speak'**
  String get reportProblemTypeOrSpeak;

  /// No description provided for @reportProblemSpeak.
  ///
  /// In en, this message translates to:
  /// **'Speak instead'**
  String get reportProblemSpeak;

  /// No description provided for @reportProblemAddProof.
  ///
  /// In en, this message translates to:
  /// **'Add proof (optional)'**
  String get reportProblemAddProof;

  /// No description provided for @reportProblemAddProofButton.
  ///
  /// In en, this message translates to:
  /// **'Add screenshots or emails'**
  String get reportProblemAddProofButton;

  /// No description provided for @reportProblemPutRight.
  ///
  /// In en, this message translates to:
  /// **'What would put it right?'**
  String get reportProblemPutRight;

  /// No description provided for @reportProblemGiveWhatPromised.
  ///
  /// In en, this message translates to:
  /// **'Give me what was promised'**
  String get reportProblemGiveWhatPromised;

  /// No description provided for @reportProblemRefundThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Refund this month'**
  String get reportProblemRefundThisMonth;

  /// No description provided for @reportProblemLeaveFree.
  ///
  /// In en, this message translates to:
  /// **'Let me leave the pool for free'**
  String get reportProblemLeaveFree;

  /// No description provided for @reportProblemSend.
  ///
  /// In en, this message translates to:
  /// **'Send to {vendor} and Poolr'**
  String reportProblemSend(String vendor);

  /// No description provided for @reportProblemReplyNote.
  ///
  /// In en, this message translates to:
  /// **'{vendor} has {days, plural, =1{1 working day} other{{days} working days}} to reply. Their payment is held meanwhile.'**
  String reportProblemReplyNote(String vendor, int days);

  /// No description provided for @reportProblemSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to {vendor} and Poolr. Your case number is {number}.'**
  String reportProblemSent(String vendor, int number);

  /// No description provided for @reportProblemRateLimited.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reported a lot of problems today. Try again tomorrow.'**
  String get reportProblemRateLimited;

  /// No description provided for @reportProblemAlreadyOpen.
  ///
  /// In en, this message translates to:
  /// **'There\'s already an open problem for this pool.'**
  String get reportProblemAlreadyOpen;

  /// No description provided for @reportProblemNotReportable.
  ///
  /// In en, this message translates to:
  /// **'You can report a problem on a pool you\'re in, or one you left in the last 90 days.'**
  String get reportProblemNotReportable;

  /// No description provided for @reportProblemNotSent.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t send. Try again.'**
  String get reportProblemNotSent;

  /// No description provided for @reportProblemRemoveFile.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String reportProblemRemoveFile(String name);

  /// No description provided for @nextPoolOnList.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the list. We\'ll tell you if a seat frees up.'**
  String get nextPoolOnList;

  /// No description provided for @nextPoolListFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t add you to the list. Please try again.'**
  String get nextPoolListFailed;

  /// No description provided for @reauthTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm it\'s you'**
  String get reauthTitle;

  /// No description provided for @reauthSub1.
  ///
  /// In en, this message translates to:
  /// **'We\'ve sent a code to '**
  String get reauthSub1;

  /// No description provided for @reauthSub2.
  ///
  /// In en, this message translates to:
  /// **' to confirm this change.'**
  String get reauthSub2;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// No description provided for @accountRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get accountRoleOwner;

  /// No description provided for @accountRoleCanJoin.
  ///
  /// In en, this message translates to:
  /// **'Can join pools'**
  String get accountRoleCanJoin;

  /// No description provided for @accountRoleInvoicesOnly.
  ///
  /// In en, this message translates to:
  /// **'Invoices only'**
  String get accountRoleInvoicesOnly;

  /// No description provided for @accountRoleAtBusiness.
  ///
  /// In en, this message translates to:
  /// **'{role} · {business}'**
  String accountRoleAtBusiness(String role, String business);

  /// No description provided for @accountBusinessVerified.
  ///
  /// In en, this message translates to:
  /// **'Business verified'**
  String get accountBusinessVerified;

  /// No description provided for @accountTryPro.
  ///
  /// In en, this message translates to:
  /// **'Try Poolr Pro'**
  String get accountTryPro;

  /// No description provided for @accountTryProBody.
  ///
  /// In en, this message translates to:
  /// **'Start Connect pools, early access to deals'**
  String get accountTryProBody;

  /// No description provided for @accountStandingMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get accountStandingMember;

  /// No description provided for @accountYourStanding.
  ///
  /// In en, this message translates to:
  /// **'Your standing'**
  String get accountYourStanding;

  /// No description provided for @accountPaymentsOnTime.
  ///
  /// In en, this message translates to:
  /// **'{onTime} of {due} payments on time'**
  String accountPaymentsOnTime(int onTime, int due);

  /// No description provided for @accountGroupMoney.
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get accountGroupMoney;

  /// No description provided for @accountPaymentMethods.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get accountPaymentMethods;

  /// No description provided for @accountCardDefault.
  ///
  /// In en, this message translates to:
  /// **'{brand} ·· {last4}, default'**
  String accountCardDefault(String brand, String last4);

  /// No description provided for @accountBilling.
  ///
  /// In en, this message translates to:
  /// **'Payments and VAT invoices'**
  String get accountBilling;

  /// No description provided for @accountNextPayment.
  ///
  /// In en, this message translates to:
  /// **'Next: {amount} on {date}'**
  String accountNextPayment(String amount, String date);

  /// No description provided for @accountDisputes.
  ///
  /// In en, this message translates to:
  /// **'Problems and disputes'**
  String get accountDisputes;

  /// No description provided for @accountDisputesOpen.
  ///
  /// In en, this message translates to:
  /// **'{count} open, Poolr is reviewing'**
  String accountDisputesOpen(int count);

  /// No description provided for @accountGroupBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get accountGroupBusiness;

  /// No description provided for @accountBusinessDetails.
  ///
  /// In en, this message translates to:
  /// **'Business details'**
  String get accountBusinessDetails;

  /// No description provided for @accountBusinessDetailsSub.
  ///
  /// In en, this message translates to:
  /// **'Name, address, VAT number'**
  String get accountBusinessDetailsSub;

  /// No description provided for @accountTeam.
  ///
  /// In en, this message translates to:
  /// **'Team and permissions'**
  String get accountTeam;

  /// No description provided for @accountTeamSub.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}} · who can join pools'**
  String accountTeamSub(int count);

  /// No description provided for @accountGroupApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get accountGroupApp;

  /// No description provided for @accountNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get accountNotifications;

  /// No description provided for @accountNotificationsSub.
  ///
  /// In en, this message translates to:
  /// **'Push and email'**
  String get accountNotificationsSub;

  /// No description provided for @accountSignInSecurity.
  ///
  /// In en, this message translates to:
  /// **'Sign-in and security'**
  String get accountSignInSecurity;

  /// No description provided for @accountPasskeyHere.
  ///
  /// In en, this message translates to:
  /// **'Face ID passkey on this phone'**
  String get accountPasskeyHere;

  /// No description provided for @accountPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy and your data'**
  String get accountPrivacy;

  /// No description provided for @accountPrivacySub.
  ///
  /// In en, this message translates to:
  /// **'What other members see · download data'**
  String get accountPrivacySub;

  /// No description provided for @accountGroupHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get accountGroupHelp;

  /// No description provided for @accountHelpCentre.
  ///
  /// In en, this message translates to:
  /// **'Help centre'**
  String get accountHelpCentre;

  /// No description provided for @accountContact.
  ///
  /// In en, this message translates to:
  /// **'Contact Poolr'**
  String get accountContact;

  /// No description provided for @accountContactSub.
  ///
  /// In en, this message translates to:
  /// **'Chat, usually replies within an hour'**
  String get accountContactSub;

  /// No description provided for @accountSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// No description provided for @accountCloseBusiness.
  ///
  /// In en, this message translates to:
  /// **'Close my business account'**
  String get accountCloseBusiness;

  /// No description provided for @businessTeamTitle.
  ///
  /// In en, this message translates to:
  /// **'Business and team'**
  String get businessTeamTitle;

  /// No description provided for @businessTeamDetails.
  ///
  /// In en, this message translates to:
  /// **'Business details'**
  String get businessTeamDetails;

  /// No description provided for @businessTeamName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get businessTeamName;

  /// No description provided for @businessTeamCompanyNo.
  ///
  /// In en, this message translates to:
  /// **'Company no.'**
  String get businessTeamCompanyNo;

  /// No description provided for @businessTeamCompanyNoValue.
  ///
  /// In en, this message translates to:
  /// **'{number} · from Companies House'**
  String businessTeamCompanyNoValue(String number);

  /// No description provided for @businessTeamAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get businessTeamAddress;

  /// No description provided for @businessTeamSector.
  ///
  /// In en, this message translates to:
  /// **'Sector'**
  String get businessTeamSector;

  /// No description provided for @businessTeamSectorValue.
  ///
  /// In en, this message translates to:
  /// **'{sector} · {count} staff'**
  String businessTeamSectorValue(String sector, int count);

  /// No description provided for @businessTeamCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get businessTeamCountry;

  /// No description provided for @businessTeamCountryValue.
  ///
  /// In en, this message translates to:
  /// **'{country} · {currency} · {vat}% VAT'**
  String businessTeamCountryValue(String country, String currency, String vat);

  /// No description provided for @businessTeamShownAs.
  ///
  /// In en, this message translates to:
  /// **'Shown to members as'**
  String get businessTeamShownAs;

  /// No description provided for @businessTeamAutoUpdate.
  ///
  /// In en, this message translates to:
  /// **'Name and address update from Companies House automatically.'**
  String get businessTeamAutoUpdate;

  /// No description provided for @businessTeamSomethingWrong.
  ///
  /// In en, this message translates to:
  /// **'Something wrong?'**
  String get businessTeamSomethingWrong;

  /// No description provided for @businessTeamTeam.
  ///
  /// In en, this message translates to:
  /// **'Team'**
  String get businessTeamTeam;

  /// No description provided for @businessTeamYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get businessTeamYou;

  /// No description provided for @businessTeamRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get businessTeamRoleOwner;

  /// No description provided for @businessTeamRoleCanJoin.
  ///
  /// In en, this message translates to:
  /// **'Can join pools'**
  String get businessTeamRoleCanJoin;

  /// No description provided for @businessTeamRoleInvoices.
  ///
  /// In en, this message translates to:
  /// **'Invoices only'**
  String get businessTeamRoleInvoices;

  /// No description provided for @businessTeamInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite someone'**
  String get businessTeamInvite;

  /// No description provided for @businessTeamRolesTitle.
  ///
  /// In en, this message translates to:
  /// **'What each role can do'**
  String get businessTeamRolesTitle;

  /// No description provided for @businessTeamRoleOwnerBody.
  ///
  /// In en, this message translates to:
  /// **'everything, including cards and closing the account.'**
  String get businessTeamRoleOwnerBody;

  /// No description provided for @businessTeamRoleCanJoinBody.
  ///
  /// In en, this message translates to:
  /// **'join and start pools up to a monthly limit you set.'**
  String get businessTeamRoleCanJoinBody;

  /// No description provided for @businessTeamRoleInvoicesBody.
  ///
  /// In en, this message translates to:
  /// **'see and download invoices. Handy for your accountant.'**
  String get businessTeamRoleInvoicesBody;

  /// No description provided for @businessTeamMonthlyLimit.
  ///
  /// In en, this message translates to:
  /// **'Monthly limit for team pools'**
  String get businessTeamMonthlyLimit;

  /// No description provided for @businessTeamNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Business name'**
  String get businessTeamNameLabel;

  /// No description provided for @businessTeamNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Names can\'t contain web or email addresses.'**
  String get businessTeamNameInvalid;

  /// No description provided for @businessTeamSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get businessTeamSave;

  /// No description provided for @businessTeamEmail.
  ///
  /// In en, this message translates to:
  /// **'Work email'**
  String get businessTeamEmail;

  /// No description provided for @businessTeamRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get businessTeamRole;

  /// No description provided for @businessTeamSendInvite.
  ///
  /// In en, this message translates to:
  /// **'Send invite'**
  String get businessTeamSendInvite;

  /// No description provided for @businessTeamInviteSent.
  ///
  /// In en, this message translates to:
  /// **'Invite sent to {email}.'**
  String businessTeamInviteSent(String email);

  /// No description provided for @businessTeamInvited.
  ///
  /// In en, this message translates to:
  /// **'Invite sent'**
  String get businessTeamInvited;

  /// No description provided for @businessTeamRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from team'**
  String get businessTeamRemove;

  /// No description provided for @businessTeamRemoved.
  ///
  /// In en, this message translates to:
  /// **'{name} removed from the team.'**
  String businessTeamRemoved(String name);

  /// No description provided for @businessTeamRoleChanged.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s role is now {role}.'**
  String businessTeamRoleChanged(String name, String role);

  /// No description provided for @privacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy and security'**
  String get privacyTitle;

  /// No description provided for @privacySigningIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in'**
  String get privacySigningIn;

  /// No description provided for @privacyFaceId.
  ///
  /// In en, this message translates to:
  /// **'Open the app with Face ID'**
  String get privacyFaceId;

  /// No description provided for @privacyFaceIdDevice.
  ///
  /// In en, this message translates to:
  /// **'This {device} · added {date}'**
  String privacyFaceIdDevice(String device, String date);

  /// No description provided for @privacyOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get privacyOn;

  /// No description provided for @privacyOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get privacyOff;

  /// No description provided for @privacyAddPasskey.
  ///
  /// In en, this message translates to:
  /// **'Add a passkey on another device'**
  String get privacyAddPasskey;

  /// No description provided for @privacyDevices.
  ///
  /// In en, this message translates to:
  /// **'Signed-in devices'**
  String get privacyDevices;

  /// No description provided for @privacyThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get privacyThisDevice;

  /// No description provided for @privacyLastActive.
  ///
  /// In en, this message translates to:
  /// **'Last active {date}'**
  String privacyLastActive(String date);

  /// No description provided for @privacyWhatOthersSee.
  ///
  /// In en, this message translates to:
  /// **'What others see'**
  String get privacyWhatOthersSee;

  /// No description provided for @privacyMembersWho.
  ///
  /// In en, this message translates to:
  /// **'Other pool members'**
  String get privacyMembersWho;

  /// No description provided for @privacyMembersSee.
  ///
  /// In en, this message translates to:
  /// **' see your business name and when you joined.'**
  String get privacyMembersSee;

  /// No description provided for @privacyVendorsWho.
  ///
  /// In en, this message translates to:
  /// **'Vendors'**
  String get privacyVendorsWho;

  /// No description provided for @privacyVendorsSee.
  ///
  /// In en, this message translates to:
  /// **' see your business name, the pool, and what you need to get set up.'**
  String get privacyVendorsSee;

  /// No description provided for @privacyNobodyWho.
  ///
  /// In en, this message translates to:
  /// **'Nobody'**
  String get privacyNobodyWho;

  /// No description provided for @privacyNobodySee.
  ///
  /// In en, this message translates to:
  /// **' sees your card, your contact details, or your other pools.'**
  String get privacyNobodySee;

  /// No description provided for @privacyShowInitials.
  ///
  /// In en, this message translates to:
  /// **'Show initials instead of my business name in pools'**
  String get privacyShowInitials;

  /// No description provided for @privacyYourData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get privacyYourData;

  /// No description provided for @privacyDownload.
  ///
  /// In en, this message translates to:
  /// **'Download my data'**
  String get privacyDownload;

  /// No description provided for @privacyDownloadSub.
  ///
  /// In en, this message translates to:
  /// **'Pools, payments, invoices and messages'**
  String get privacyDownloadSub;

  /// No description provided for @privacyDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t prepare your data. Try again.'**
  String get privacyDownloadFailed;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @standingTitle.
  ///
  /// In en, this message translates to:
  /// **'Your standing'**
  String get standingTitle;

  /// No description provided for @standingLevelMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get standingLevelMember;

  /// No description provided for @standingLevelTrusted.
  ///
  /// In en, this message translates to:
  /// **'Trusted member'**
  String get standingLevelTrusted;

  /// No description provided for @standingLevelLongStanding.
  ///
  /// In en, this message translates to:
  /// **'Long-standing member'**
  String get standingLevelLongStanding;

  /// No description provided for @standingBadgeNote.
  ///
  /// In en, this message translates to:
  /// **'Vendors and other members see this badge next to your business name.'**
  String get standingBadgeNote;

  /// No description provided for @standingToTrusted.
  ///
  /// In en, this message translates to:
  /// **'{months, plural, =1{1 more month of on-time payments to Trusted} other{{months} more months of on-time payments to Trusted}}'**
  String standingToTrusted(int months);

  /// No description provided for @standingToLongStanding.
  ///
  /// In en, this message translates to:
  /// **'{months, plural, =1{1 more month of on-time payments to Long-standing} other{{months} more months of on-time payments to Long-standing}}'**
  String standingToLongStanding(int months);

  /// No description provided for @standingBasedOn.
  ///
  /// In en, this message translates to:
  /// **'What it\'s based on'**
  String get standingBasedOn;

  /// No description provided for @standingPaymentsOnTime.
  ///
  /// In en, this message translates to:
  /// **'Payments on time'**
  String get standingPaymentsOnTime;

  /// No description provided for @standingPoolsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Pools completed or still in'**
  String get standingPoolsCompleted;

  /// No description provided for @standingLeftWithReplacement.
  ///
  /// In en, this message translates to:
  /// **'Left a pool with a replacement'**
  String get standingLeftWithReplacement;

  /// No description provided for @standingProblemsRaised.
  ///
  /// In en, this message translates to:
  /// **'Problems raised fairly'**
  String get standingProblemsRaised;

  /// No description provided for @standingLostChargebacks.
  ///
  /// In en, this message translates to:
  /// **'Lost chargebacks'**
  String get standingLostChargebacks;

  /// No description provided for @standingOf.
  ///
  /// In en, this message translates to:
  /// **'{n} of {total}'**
  String standingOf(int n, int total);

  /// No description provided for @standingNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get standingNone;

  /// No description provided for @standingProblemsAllUpheld.
  ///
  /// In en, this message translates to:
  /// **'{count}, upheld'**
  String standingProblemsAllUpheld(int count);

  /// No description provided for @standingProblemsSomeUpheld.
  ///
  /// In en, this message translates to:
  /// **'{count}, {upheld} upheld'**
  String standingProblemsSomeUpheld(int count, int upheld);

  /// No description provided for @standingLevels.
  ///
  /// In en, this message translates to:
  /// **'The levels'**
  String get standingLevels;

  /// No description provided for @standingLevelMemberRule.
  ///
  /// In en, this message translates to:
  /// **' · when you join'**
  String get standingLevelMemberRule;

  /// No description provided for @standingLevelTrustedRule.
  ///
  /// In en, this message translates to:
  /// **' · 6 months of on-time payments'**
  String get standingLevelTrustedRule;

  /// No description provided for @standingLevelLongStandingRule.
  ///
  /// In en, this message translates to:
  /// **' · 12 months, no missed payments'**
  String get standingLevelLongStandingRule;

  /// No description provided for @standingDropsNote.
  ///
  /// In en, this message translates to:
  /// **'Standing only drops for missed payments or a lost chargeback. Leaving a pool the fair way never counts against you.'**
  String get standingDropsNote;

  /// No description provided for @notificationSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationSettingsTitle;

  /// No description provided for @notificationSettingsIntro.
  ///
  /// In en, this message translates to:
  /// **'We only tell you what matters. Money messages are always on, so you\'re never charged without warning.'**
  String get notificationSettingsIntro;

  /// No description provided for @notificationSettingsMoney.
  ///
  /// In en, this message translates to:
  /// **'Money · always on'**
  String get notificationSettingsMoney;

  /// No description provided for @notificationSettingsBeforeCharged.
  ///
  /// In en, this message translates to:
  /// **'Before you\'re charged'**
  String get notificationSettingsBeforeCharged;

  /// No description provided for @notificationSettingsBeforeChargedSub.
  ///
  /// In en, this message translates to:
  /// **'3 days before every payment'**
  String get notificationSettingsBeforeChargedSub;

  /// No description provided for @notificationSettingsPaymentTaken.
  ///
  /// In en, this message translates to:
  /// **'Payment taken or failed'**
  String get notificationSettingsPaymentTaken;

  /// No description provided for @notificationSettingsOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get notificationSettingsOn;

  /// No description provided for @notificationSettingsYourPools.
  ///
  /// In en, this message translates to:
  /// **'Your pools'**
  String get notificationSettingsYourPools;

  /// No description provided for @notificationSettingsPoolStarted.
  ///
  /// In en, this message translates to:
  /// **'Pool started'**
  String get notificationSettingsPoolStarted;

  /// No description provided for @notificationSettingsPoolStartedSub.
  ///
  /// In en, this message translates to:
  /// **'When the pool you joined reaches 3'**
  String get notificationSettingsPoolStartedSub;

  /// No description provided for @notificationSettingsSomeoneJoined.
  ///
  /// In en, this message translates to:
  /// **'Someone joined'**
  String get notificationSettingsSomeoneJoined;

  /// No description provided for @notificationSettingsSomeoneJoinedSub.
  ///
  /// In en, this message translates to:
  /// **'And your price dropped'**
  String get notificationSettingsSomeoneJoinedSub;

  /// No description provided for @notificationSettingsGrade.
  ///
  /// In en, this message translates to:
  /// **'Vendor grade changed'**
  String get notificationSettingsGrade;

  /// No description provided for @notificationSettingsGradeSub.
  ///
  /// In en, this message translates to:
  /// **'After each inspection'**
  String get notificationSettingsGradeSub;

  /// No description provided for @notificationSettingsComments.
  ///
  /// In en, this message translates to:
  /// **'New comments in your pools'**
  String get notificationSettingsComments;

  /// No description provided for @notificationSettingsFeed.
  ///
  /// In en, this message translates to:
  /// **'Resources feed'**
  String get notificationSettingsFeed;

  /// No description provided for @notificationSettingsFreebies.
  ///
  /// In en, this message translates to:
  /// **'Freebies and new vendors'**
  String get notificationSettingsFreebies;

  /// No description provided for @notificationSettingsFreebiesSub.
  ///
  /// In en, this message translates to:
  /// **'Weekly round-up'**
  String get notificationSettingsFreebiesSub;

  /// No description provided for @notificationSettingsEvents.
  ///
  /// In en, this message translates to:
  /// **'Events near you'**
  String get notificationSettingsEvents;

  /// No description provided for @notificationSettingsSponsored.
  ///
  /// In en, this message translates to:
  /// **'Sponsored offers'**
  String get notificationSettingsSponsored;

  /// No description provided for @notificationSettingsSponsoredSub.
  ///
  /// In en, this message translates to:
  /// **'Labelled, never more than one a week'**
  String get notificationSettingsSponsoredSub;

  /// No description provided for @notificationSettingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save that change. Try again.'**
  String get notificationSettingsSaveFailed;

  /// No description provided for @paymentMethodsTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get paymentMethodsTitle;

  /// No description provided for @paymentMethodsCardLine.
  ///
  /// In en, this message translates to:
  /// **'{brand} ·· {last4}'**
  String paymentMethodsCardLine(String brand, String last4);

  /// No description provided for @paymentMethodsBrandVisa.
  ///
  /// In en, this message translates to:
  /// **'Visa'**
  String get paymentMethodsBrandVisa;

  /// No description provided for @paymentMethodsBrandMastercard.
  ///
  /// In en, this message translates to:
  /// **'Mastercard'**
  String get paymentMethodsBrandMastercard;

  /// No description provided for @paymentMethodsBrandAmex.
  ///
  /// In en, this message translates to:
  /// **'Amex'**
  String get paymentMethodsBrandAmex;

  /// No description provided for @paymentMethodsBrandOther.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get paymentMethodsBrandOther;

  /// No description provided for @paymentMethodsExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires {expiry}'**
  String paymentMethodsExpires(String expiry);

  /// No description provided for @paymentMethodsExpiresNotUsed.
  ///
  /// In en, this message translates to:
  /// **'Expires {expiry} · not used'**
  String paymentMethodsExpiresNotUsed(String expiry);

  /// No description provided for @paymentMethodsDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get paymentMethodsDefault;

  /// No description provided for @paymentMethodsUsedFor.
  ///
  /// In en, this message translates to:
  /// **'Used for'**
  String get paymentMethodsUsedFor;

  /// No description provided for @paymentMethodsPoolUse.
  ///
  /// In en, this message translates to:
  /// **'{product} pool'**
  String paymentMethodsPoolUse(String product);

  /// No description provided for @paymentMethodsPledgeUse.
  ///
  /// In en, this message translates to:
  /// **'{product} pledge'**
  String paymentMethodsPledgeUse(String product);

  /// No description provided for @paymentMethodsPerMonth.
  ///
  /// In en, this message translates to:
  /// **'{price}/month'**
  String paymentMethodsPerMonth(String price);

  /// No description provided for @paymentMethodsChargedWhenStarts.
  ///
  /// In en, this message translates to:
  /// **'Charged when it starts'**
  String get paymentMethodsChargedWhenStarts;

  /// No description provided for @paymentMethodsEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get paymentMethodsEdit;

  /// No description provided for @paymentMethodsEditLabel.
  ///
  /// In en, this message translates to:
  /// **'Edit {card}'**
  String paymentMethodsEditLabel(String card);

  /// No description provided for @paymentMethodsAddCard.
  ///
  /// In en, this message translates to:
  /// **'Add a card'**
  String get paymentMethodsAddCard;

  /// No description provided for @paymentMethodsStoredNote.
  ///
  /// In en, this message translates to:
  /// **'Card details are stored by our payment provider, never by Poolr, and never shown to vendors or other members.'**
  String get paymentMethodsStoredNote;

  /// No description provided for @paymentMethodsRemoveNote.
  ///
  /// In en, this message translates to:
  /// **'To remove your default card, set another card as default first. A card used by a live pool can\'t be removed until you move that pool to another card.'**
  String get paymentMethodsRemoveNote;

  /// No description provided for @paymentMethodsMakeDefault.
  ///
  /// In en, this message translates to:
  /// **'Make default'**
  String get paymentMethodsMakeDefault;

  /// No description provided for @paymentMethodsRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove card'**
  String get paymentMethodsRemove;

  /// No description provided for @paymentMethodsCardInUse.
  ///
  /// In en, this message translates to:
  /// **'A card used by a live pool can\'t be removed until you move that pool to another card.'**
  String get paymentMethodsCardInUse;

  /// No description provided for @addCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a card'**
  String get addCardTitle;

  /// No description provided for @addCardApplePay.
  ///
  /// In en, this message translates to:
  /// **'Apple Pay'**
  String get addCardApplePay;

  /// No description provided for @addCardGooglePay.
  ///
  /// In en, this message translates to:
  /// **'Google Pay'**
  String get addCardGooglePay;

  /// No description provided for @addCardOr.
  ///
  /// In en, this message translates to:
  /// **'or enter card details'**
  String get addCardOr;

  /// No description provided for @addCardNumber.
  ///
  /// In en, this message translates to:
  /// **'Card number'**
  String get addCardNumber;

  /// No description provided for @addCardNumberHint.
  ///
  /// In en, this message translates to:
  /// **'1234 5678 9012 3456'**
  String get addCardNumberHint;

  /// No description provided for @addCardExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get addCardExpiry;

  /// No description provided for @addCardExpiryHint.
  ///
  /// In en, this message translates to:
  /// **'MM / YY'**
  String get addCardExpiryHint;

  /// No description provided for @addCardCvc.
  ///
  /// In en, this message translates to:
  /// **'Security code'**
  String get addCardCvc;

  /// No description provided for @addCardCvcHint.
  ///
  /// In en, this message translates to:
  /// **'3 digits'**
  String get addCardCvcHint;

  /// No description provided for @addCardName.
  ///
  /// In en, this message translates to:
  /// **'Name on card'**
  String get addCardName;

  /// No description provided for @addCardNameHint.
  ///
  /// In en, this message translates to:
  /// **'As it appears on the card'**
  String get addCardNameHint;

  /// No description provided for @addCardPostcode.
  ///
  /// In en, this message translates to:
  /// **'Billing postcode'**
  String get addCardPostcode;

  /// No description provided for @addCardPostcodeHint.
  ///
  /// In en, this message translates to:
  /// **'LS1 4AP'**
  String get addCardPostcodeHint;

  /// No description provided for @addCardDefault.
  ///
  /// In en, this message translates to:
  /// **'Make this my default card'**
  String get addCardDefault;

  /// No description provided for @addCardDefaultBody.
  ///
  /// In en, this message translates to:
  /// **'New pools will use it. Live pools stay on their card.'**
  String get addCardDefaultBody;

  /// No description provided for @addCardSave.
  ///
  /// In en, this message translates to:
  /// **'Save card'**
  String get addCardSave;

  /// No description provided for @addCardHoldNote.
  ///
  /// In en, this message translates to:
  /// **'We\'ll check the card with a £0 hold. Nothing is charged.'**
  String get addCardHoldNote;

  /// No description provided for @addCardFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t save this card. Check the details and try again.'**
  String get addCardFailed;

  /// No description provided for @billingTitle.
  ///
  /// In en, this message translates to:
  /// **'Payments and invoices'**
  String get billingTitle;

  /// No description provided for @billingSpentIn.
  ///
  /// In en, this message translates to:
  /// **'Spent in {year}'**
  String billingSpentIn(int year);

  /// No description provided for @billingSavedVsFull.
  ///
  /// In en, this message translates to:
  /// **'Saved vs full price'**
  String get billingSavedVsFull;

  /// No description provided for @billingDownloadYear.
  ///
  /// In en, this message translates to:
  /// **'Download all {year} invoices for my accountant'**
  String billingDownloadYear(int year);

  /// No description provided for @billingComingUp.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get billingComingUp;

  /// No description provided for @billingPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get billingPaid;

  /// No description provided for @billingInvoiceDetails.
  ///
  /// In en, this message translates to:
  /// **'Invoice details'**
  String get billingInvoiceDetails;

  /// No description provided for @billingDueOnCard.
  ///
  /// In en, this message translates to:
  /// **'{date} · {card}'**
  String billingDueOnCard(String date, String card);

  /// No description provided for @billingCard.
  ///
  /// In en, this message translates to:
  /// **'{brand} ·· {last4}'**
  String billingCard(String brand, String last4);

  /// No description provided for @billingWhenPoolStarts.
  ///
  /// In en, this message translates to:
  /// **'When the pool starts'**
  String get billingWhenPoolStarts;

  /// No description provided for @billingVatInvoice.
  ///
  /// In en, this message translates to:
  /// **'{date} · VAT invoice {invoice}'**
  String billingVatInvoice(String date, String invoice);

  /// No description provided for @billingFinalPayment.
  ///
  /// In en, this message translates to:
  /// **'{date} · final payment'**
  String billingFinalPayment(String date);

  /// No description provided for @billingPriceDropped.
  ///
  /// In en, this message translates to:
  /// **'{date} · price dropped to {price}'**
  String billingPriceDropped(String date, String price);

  /// No description provided for @billingInvoice.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get billingInvoice;

  /// No description provided for @billingInvoicesSentTo.
  ///
  /// In en, this message translates to:
  /// **'Invoices sent to'**
  String get billingInvoicesSentTo;

  /// No description provided for @billingVatNumber.
  ///
  /// In en, this message translates to:
  /// **'VAT number'**
  String get billingVatNumber;

  /// No description provided for @billingSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get billingSave;

  /// No description provided for @billingCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get billingCancel;

  /// No description provided for @billingEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get billingEmailInvalid;

  /// No description provided for @billingChangeFailed.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t save. Try again.'**
  String get billingChangeFailed;

  /// No description provided for @resourcesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Freebies, new products and ideas for your business'**
  String get resourcesSubtitle;

  /// No description provided for @resourcesFilterForYou.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get resourcesFilterForYou;

  /// No description provided for @resourcesFilterFreebies.
  ///
  /// In en, this message translates to:
  /// **'Freebies'**
  String get resourcesFilterFreebies;

  /// No description provided for @resourcesFilterNew.
  ///
  /// In en, this message translates to:
  /// **'New on Poolr'**
  String get resourcesFilterNew;

  /// No description provided for @resourcesFilterGuides.
  ///
  /// In en, this message translates to:
  /// **'Guides'**
  String get resourcesFilterGuides;

  /// No description provided for @resourcesFilterEvents.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get resourcesFilterEvents;

  /// No description provided for @resourcesCommunityTitle.
  ///
  /// In en, this message translates to:
  /// **'Your community · {place}'**
  String resourcesCommunityTitle(String place);

  /// No description provided for @resourcesCommunitySaved.
  ///
  /// In en, this message translates to:
  /// **'{amount} saved this year'**
  String resourcesCommunitySaved(String amount);

  /// No description provided for @resourcesCommunityByPractices.
  ///
  /// In en, this message translates to:
  /// **'by {count} practices pooling on Poolr · you saved {amount}'**
  String resourcesCommunityByPractices(int count, String amount);

  /// No description provided for @resourcesCommunityByBusinesses.
  ///
  /// In en, this message translates to:
  /// **'by {count} businesses pooling on Poolr · you saved {amount}'**
  String resourcesCommunityByBusinesses(int count, String amount);

  /// No description provided for @resourcesCommunityYouSaved.
  ///
  /// In en, this message translates to:
  /// **'You saved {amount} this year'**
  String resourcesCommunityYouSaved(String amount);

  /// No description provided for @resourcesTopPool.
  ///
  /// In en, this message translates to:
  /// **'Top pool: {name}'**
  String resourcesTopPool(String name);

  /// No description provided for @resourcesFormingNearYou.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 pool forming near you} other{{count} pools forming near you}}'**
  String resourcesFormingNearYou(int count);

  /// No description provided for @resourcesVettedVendor.
  ///
  /// In en, this message translates to:
  /// **'vetted vendor'**
  String get resourcesVettedVendor;

  /// No description provided for @resourcesJustJoined.
  ///
  /// In en, this message translates to:
  /// **'just joined Poolr'**
  String get resourcesJustJoined;

  /// No description provided for @resourcesKindFreebie.
  ///
  /// In en, this message translates to:
  /// **'Freebie'**
  String get resourcesKindFreebie;

  /// No description provided for @resourcesKindSponsored.
  ///
  /// In en, this message translates to:
  /// **'Sponsored'**
  String get resourcesKindSponsored;

  /// No description provided for @resourcesKindGuide.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get resourcesKindGuide;

  /// No description provided for @resourcesKindGuideRead.
  ///
  /// In en, this message translates to:
  /// **'Guide · {n} min read'**
  String resourcesKindGuideRead(int n);

  /// No description provided for @resourcesKindEvent.
  ///
  /// In en, this message translates to:
  /// **'Event · {when}'**
  String resourcesKindEvent(String when);

  /// No description provided for @resourcesGetItFree.
  ///
  /// In en, this message translates to:
  /// **'Get it free'**
  String get resourcesGetItFree;

  /// No description provided for @resourcesSeeVendor.
  ///
  /// In en, this message translates to:
  /// **'See the vendor'**
  String get resourcesSeeVendor;

  /// No description provided for @resourcesReadGuide.
  ///
  /// In en, this message translates to:
  /// **'Read the guide'**
  String get resourcesReadGuide;

  /// No description provided for @resourcesGoing.
  ///
  /// In en, this message translates to:
  /// **'I\'m going'**
  String get resourcesGoing;

  /// No description provided for @resourcesYouAreGoing.
  ///
  /// In en, this message translates to:
  /// **'You\'re going'**
  String get resourcesYouAreGoing;

  /// No description provided for @resourcesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet. Check back soon.'**
  String get resourcesEmpty;

  /// No description provided for @resourcesAdvertImage.
  ///
  /// In en, this message translates to:
  /// **'Advert image'**
  String get resourcesAdvertImage;

  /// No description provided for @connectNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Names can\'t contain web or email addresses.'**
  String get connectNameInvalid;

  /// No description provided for @connectVendorOnPoolr.
  ///
  /// In en, this message translates to:
  /// **'This vendor is already on Poolr. Start a normal pool with them instead.'**
  String get connectVendorOnPoolr;

  /// No description provided for @connectStartLimit.
  ///
  /// In en, this message translates to:
  /// **'You can start 3 Connect pools a day. Try again tomorrow.'**
  String get connectStartLimit;

  /// No description provided for @connectStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start the Connect pool. Please try again.'**
  String get connectStartFailed;

  /// No description provided for @inboxCardExpiringTitle.
  ///
  /// In en, this message translates to:
  /// **'Your card expires soon'**
  String get inboxCardExpiringTitle;

  /// No description provided for @inboxCardExpiringDetail.
  ///
  /// In en, this message translates to:
  /// **'Add a new card so your pools carry on'**
  String get inboxCardExpiringDetail;

  /// No description provided for @inboxChargeFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your payment didn\'t go through'**
  String get inboxChargeFailedTitle;

  /// No description provided for @inboxChargeFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Update your card to keep your seat'**
  String get inboxChargeFailedDetail;

  /// No description provided for @inboxChargeNeedsActionTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm your payment'**
  String get inboxChargeNeedsActionTitle;

  /// No description provided for @inboxChargeNeedsActionDetail.
  ///
  /// In en, this message translates to:
  /// **'Your bank needs you to confirm a pool payment'**
  String get inboxChargeNeedsActionDetail;

  /// No description provided for @inboxSeatRemovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your seat was removed'**
  String get inboxSeatRemovedTitle;

  /// No description provided for @inboxSeatRemovedDetail.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t take payment. Open it to see what to do'**
  String get inboxSeatRemovedDetail;

  /// No description provided for @inboxChargeSucceededTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment taken'**
  String get inboxChargeSucceededTitle;

  /// No description provided for @inboxChargeSucceededDetail.
  ///
  /// In en, this message translates to:
  /// **'Your invoice is in Poolr'**
  String get inboxChargeSucceededDetail;

  /// No description provided for @inboxPoolStartedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your pool has started'**
  String get inboxPoolStartedTitle;

  /// No description provided for @inboxPoolStartedDetail.
  ///
  /// In en, this message translates to:
  /// **'Enough businesses joined. Your deal is now live'**
  String get inboxPoolStartedDetail;

  /// No description provided for @inboxMemberJoinedTitle.
  ///
  /// In en, this message translates to:
  /// **'Someone joined your pool'**
  String get inboxMemberJoinedTitle;

  /// No description provided for @inboxMemberJoinedDetail.
  ///
  /// In en, this message translates to:
  /// **'See the new price in your pool'**
  String get inboxMemberJoinedDetail;

  /// No description provided for @inboxSeatOfferedTitle.
  ///
  /// In en, this message translates to:
  /// **'A seat is free'**
  String get inboxSeatOfferedTitle;

  /// No description provided for @inboxSeatOfferedDetail.
  ///
  /// In en, this message translates to:
  /// **'A seat opened in a pool you were waiting for'**
  String get inboxSeatOfferedDetail;

  /// No description provided for @inboxPriceDroppedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your pool price dropped'**
  String get inboxPriceDroppedTitle;

  /// No description provided for @inboxPriceRoseTitle.
  ///
  /// In en, this message translates to:
  /// **'Your pool price changed'**
  String get inboxPriceRoseTitle;

  /// No description provided for @inboxPriceChangedDetail.
  ///
  /// In en, this message translates to:
  /// **'From your next bill'**
  String get inboxPriceChangedDetail;

  /// No description provided for @inboxCommentTitle.
  ///
  /// In en, this message translates to:
  /// **'New comment in your pool'**
  String get inboxCommentTitle;

  /// No description provided for @inboxCommentDetail.
  ///
  /// In en, this message translates to:
  /// **'Open the pool to read it'**
  String get inboxCommentDetail;

  /// No description provided for @inboxReportTitle.
  ///
  /// In en, this message translates to:
  /// **'A new inspection report is out'**
  String get inboxReportTitle;

  /// No description provided for @inboxReportDetail.
  ///
  /// In en, this message translates to:
  /// **'See the grade and what inspectors found'**
  String get inboxReportDetail;

  /// No description provided for @inboxDisputeRepliedTitle.
  ///
  /// In en, this message translates to:
  /// **'The vendor replied to your problem'**
  String get inboxDisputeRepliedTitle;

  /// No description provided for @inboxDisputeRepliedDetail.
  ///
  /// In en, this message translates to:
  /// **'Open your case to see their answer'**
  String get inboxDisputeRepliedDetail;

  /// No description provided for @inboxDisputeEscalatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Poolr is looking at your case'**
  String get inboxDisputeEscalatedTitle;

  /// No description provided for @inboxDisputeEscalatedDetail.
  ///
  /// In en, this message translates to:
  /// **'A reviewer will decide. We\'ll tell you when'**
  String get inboxDisputeEscalatedDetail;

  /// No description provided for @inboxDisputeDecidedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your case has been decided'**
  String get inboxDisputeDecidedTitle;

  /// No description provided for @inboxDisputeDecidedDetail.
  ///
  /// In en, this message translates to:
  /// **'Open your case to see the decision'**
  String get inboxDisputeDecidedDetail;

  /// No description provided for @inboxDisputeSettledTitle.
  ///
  /// In en, this message translates to:
  /// **'Your case is settled'**
  String get inboxDisputeSettledTitle;

  /// No description provided for @inboxDisputeSettledDetail.
  ///
  /// In en, this message translates to:
  /// **'Open your case to see the details'**
  String get inboxDisputeSettledDetail;

  /// No description provided for @feedbackTitle.
  ///
  /// In en, this message translates to:
  /// **'How is {vendor} going?'**
  String feedbackTitle(String vendor);

  /// No description provided for @feedbackIntro.
  ///
  /// In en, this message translates to:
  /// **'Poolr uses your ratings in {vendor}\'s quarterly inspection.'**
  String feedbackIntro(String vendor);

  /// No description provided for @feedbackDelivery.
  ///
  /// In en, this message translates to:
  /// **'Did what they promised'**
  String get feedbackDelivery;

  /// No description provided for @feedbackValue.
  ///
  /// In en, this message translates to:
  /// **'Value for money'**
  String get feedbackValue;

  /// No description provided for @feedbackSupport.
  ///
  /// In en, this message translates to:
  /// **'Help when you needed it'**
  String get feedbackSupport;

  /// No description provided for @feedbackRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'{n} out of 5'**
  String feedbackRatingLabel(int n);

  /// No description provided for @feedbackCommentLabel.
  ///
  /// In en, this message translates to:
  /// **'Anything to add? (optional)'**
  String get feedbackCommentLabel;

  /// No description provided for @feedbackShowToVendor.
  ///
  /// In en, this message translates to:
  /// **'Show my comment to {vendor}, with my business type and town'**
  String feedbackShowToVendor(String vendor);

  /// No description provided for @feedbackShowToVendorNote.
  ///
  /// In en, this message translates to:
  /// **'Never your name. You can turn this off any time.'**
  String get feedbackShowToVendorNote;

  /// No description provided for @feedbackSend.
  ///
  /// In en, this message translates to:
  /// **'Send feedback'**
  String get feedbackSend;

  /// No description provided for @feedbackSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get feedbackSaveChanges;

  /// No description provided for @feedbackSaved.
  ///
  /// In en, this message translates to:
  /// **'Thanks, your feedback is saved.'**
  String get feedbackSaved;

  /// No description provided for @feedbackNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save your feedback. Try again.'**
  String get feedbackNotSaved;

  /// No description provided for @feedbackGiveOn.
  ///
  /// In en, this message translates to:
  /// **'Give feedback on {vendor}'**
  String feedbackGiveOn(String vendor);

  /// No description provided for @proStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start Pro. Try again.'**
  String get proStartFailed;

  /// No description provided for @proStarted.
  ///
  /// In en, this message translates to:
  /// **'You\'re on Pro.'**
  String get proStarted;

  /// No description provided for @proStartPending.
  ///
  /// In en, this message translates to:
  /// **'Payment received. Pro will switch on in a moment.'**
  String get proStartPending;

  /// No description provided for @reportProblemProofRefused.
  ///
  /// In en, this message translates to:
  /// **'Attach photos or PDFs up to 10 MB.'**
  String get reportProblemProofRefused;

  /// No description provided for @loadFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your account. Check your connection.'**
  String get loadFailedMessage;

  /// No description provided for @loadFailedTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get loadFailedTryAgain;

  /// No description provided for @notSetUpMessage.
  ///
  /// In en, this message translates to:
  /// **'This build isn\'t set up. Please update the app.'**
  String get notSetUpMessage;

  /// No description provided for @sampleCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Sample app: no email is sent. Type any 6 digits, for example 123456.'**
  String get sampleCodeHint;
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
