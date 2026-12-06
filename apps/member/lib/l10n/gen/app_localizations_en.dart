// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Poolr';

  @override
  String get back => 'Back';

  @override
  String get tabDeals => 'Poolr Deals';

  @override
  String get tabResources => 'Resources';

  @override
  String get tabPools => 'My Pools';

  @override
  String get inboxTooltip => 'Notifications';

  @override
  String get accountTooltip => 'Account and settings';

  @override
  String get welcomeOnYourOwn => 'On your own';

  @override
  String welcomeInAPoolOf(int count) {
    return 'In a pool of $count';
  }

  @override
  String get welcomeTitle => 'Buy business tools together. Pay less.';

  @override
  String get welcomeSub => 'Team up with other businesses for a better price from vendors Poolr checks and inspects.';

  @override
  String get welcomeStep1 => 'Join or start a pool for free';

  @override
  String welcomeStep2(int count) {
    return 'When $count businesses join, it starts';
  }

  @override
  String get welcomeStep3 => 'More businesses, lower price for all';

  @override
  String get getStarted => 'Get started';

  @override
  String get haveAccount => 'I already have an account';

  @override
  String stepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get createAccountTitle => 'Create your account';

  @override
  String get createAccountSub => 'Use your work email. You won\'t need a password.';

  @override
  String get continueWithApple => 'Continue with Apple';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get workEmail => 'Work email';

  @override
  String get emailMeACode => 'Email me a code';

  @override
  String get agreePrefix => 'By continuing you agree to Poolr\'s ';

  @override
  String get agreeLink => 'terms and privacy policy';

  @override
  String get agreeSuffix => '.';

  @override
  String get emailInvalid => 'Enter your work email';

  @override
  String get checkEmailTitle => 'Check your email';

  @override
  String get checkEmailSub1 => 'We sent a 6-digit code to ';

  @override
  String get checkEmailSub2 => '. It proves the email is yours.';

  @override
  String get codeFieldLabel => '6-digit code';

  @override
  String get didntGetIt => 'Didn\'t get it? ';

  @override
  String get sendAgain => 'Send again';

  @override
  String sendAgainIn(String time) {
    return ' in $time';
  }

  @override
  String get confirm => 'Confirm';

  @override
  String get codeWrong => 'That code didn\'t work. Check it, or send a new one.';

  @override
  String get businessTitle => 'Tell us your business';

  @override
  String get businessSub =>
      'Poolr is for businesses only. We check the company exists with Companies House, so everyone in a pool is a real business. We don\'t ask for your passport or ID.';

  @override
  String get businessField => 'Business name or company number';

  @override
  String companyLine(String number, String status, String place) {
    return 'Company $number · $status · $place';
  }

  @override
  String get soleTraderOrCharity => 'Sole trader or charity? ';

  @override
  String get addAnotherWay => 'Add your business another way';

  @override
  String get notAvailableYet => 'Not available yet';

  @override
  String get yourName => 'Your name';

  @override
  String get howManyPeople => 'How many people work there?';

  @override
  String get sizeJustMe => 'Just me';

  @override
  String get size2to9 => '2 to 9';

  @override
  String get size10to49 => '10 to 49';

  @override
  String get size50plus => '50+';

  @override
  String get continueLabel => 'Continue';

  @override
  String get pickYourCompany => 'Pick your company from the list';

  @override
  String get nameRequired => 'Enter your name';

  @override
  String get interestsTitle => 'What does your business pay for?';

  @override
  String get interestsSub => 'Pick any. We\'ll show deals for these first. You can change this any time.';

  @override
  String get interestsNotListedPrefix => 'Already pay for something not listed? You can ';

  @override
  String get interestsNotListedBold => 'start a pool';

  @override
  String get interestsNotListedSuffix => ' for any tool once you\'re in.';

  @override
  String get skipForNow => 'Skip for now';

  @override
  String get choicesTitle => 'Two quick choices';

  @override
  String get choicesSub => 'Both optional. Change them later in Account.';

  @override
  String get choiceNotifications => 'Notifications';

  @override
  String get choiceNotificationsSub =>
      'Know when your pool starts, when you\'ll be charged and when someone replies. No marketing.';

  @override
  String get choiceFaceId => 'Open Poolr with Face ID';

  @override
  String get choiceFaceIdSub =>
      'Unlock the app with your face or fingerprint instead of an email code. It stays on your phone. It\'s not an ID check.';

  @override
  String doneTitle(String name) {
    return 'You\'re in, $name';
  }

  @override
  String doneSub(String business) {
    return 'Here are pools for what $business pays for. Join one, or look around first.';
  }

  @override
  String moreToStart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more to start',
      one: '1 more to start',
    );
    return '$_temp0';
  }

  @override
  String get poolOpen => 'pool open';

  @override
  String perMonthShort(String price) {
    return '$price/mo';
  }

  @override
  String get alreadyPayTitle => 'Already pay for a tool?';

  @override
  String get alreadyPaySub => 'Start a pool and invite businesses you know.';

  @override
  String get goToDeals => 'Go to Poolr Deals';

  @override
  String get welcomeBackTitle => 'Welcome back';

  @override
  String get welcomeBackSub =>
      'Joined a pool on the web from an invite? Use the same email and your pools will be here.';

  @override
  String get newToPoolr => 'New to Poolr? ';

  @override
  String get createAnAccount => 'Create an account';

  @override
  String invitedYouTitle(String name, String vendor) {
    return '$name has invited you to pool on $vendor';
  }

  @override
  String invitedYouSub(String name, String vendor) {
    return '$name found $vendor and wants to share the cost with businesses they trust, so you all pay less than you would alone.';
  }

  @override
  String get howAPoolWorks => 'How a pool works';

  @override
  String get invStep1Bold => 'Join for free.';

  @override
  String get invStep1 => ' Your card is saved, not charged.';

  @override
  String invStep2Bold(int count) {
    return 'When $count businesses have joined,';
  }

  @override
  String get invStep2 => ' the pool starts and everyone pays the pool price.';

  @override
  String get invStep3Bold => 'Every extra business lowers everyone\'s price,';

  @override
  String invStep3(int max) {
    return ' up to $max.';
  }

  @override
  String tierBusinesses(int count) {
    return '$count businesses';
  }

  @override
  String invitePriceNote(String usual, String term) {
    return 'Per business, per month, all in. Usually $usual. $term If someone leaves, your price is protected.';
  }

  @override
  String termFixed(int months) {
    return '$months-month pool.';
  }

  @override
  String get termRolling => 'Rolling pool.';

  @override
  String get whosInSoFar => 'Who\'s in so far';

  @override
  String justInviterSoFar(String name) {
    return 'Just $name so far. ';
  }

  @override
  String joinAndStarts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Join, and $count more start the pool.',
      one: 'Join, and 1 more starts the pool.',
      zero: 'Join, and the pool starts.',
    );
    return '$_temp0';
  }

  @override
  String businessesInSoFar(int count) {
    return '$count businesses in so far. ';
  }

  @override
  String get joinThisPoolFree => 'Join this pool for free';

  @override
  String noChargeUntil(int count) {
    return 'No charge until $count businesses join. No app needed.';
  }

  @override
  String get linkNotFound => 'This pool link doesn\'t work any more. Ask the person who sent it for a new one.';

  @override
  String get webStepLabel => 'Step 1 of 2 · then your card';

  @override
  String get webBusinessSub =>
      'Poolr is for businesses only. We check the company exists with Companies House, so everyone in a pool is real. No passport or ID needed.';

  @override
  String get soleTrader => 'Sole trader? ';

  @override
  String get webFootnote => 'We\'ll email you a code to confirm. No password, no app needed.';

  @override
  String get alreadyHaveAccount => 'Already have an account? ';

  @override
  String get signIn => 'Sign in';

  @override
  String greetingMorning(String name) {
    return 'Good morning, $name';
  }

  @override
  String greetingAfternoon(String name) {
    return 'Good afternoon, $name';
  }

  @override
  String greetingEvening(String name) {
    return 'Good evening, $name';
  }

  @override
  String get searchHint => 'Search tools, or say what you need';

  @override
  String get speakToSearch => 'Speak to search';

  @override
  String get poolsFillingNow => 'Pools filling now';

  @override
  String get seeAll => 'See all';

  @override
  String get perMonthAllIn => ' /month, all in';

  @override
  String get onceLifetime => ' once, lifetime';

  @override
  String usuallySave(String usual) {
    return 'Usually $usual · ';
  }

  @override
  String savePct(int pct) {
    return 'save $pct%';
  }

  @override
  String usuallyPerMonth(String usual) {
    return 'Usually $usual/month · ';
  }

  @override
  String get lifetimeDeal => 'lifetime deal';

  @override
  String moreToUnlockPct(int count, int pct) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more to unlock $pct% off',
      one: '1 more to unlock $pct% off',
    );
    return '$_temp0';
  }

  @override
  String moreToUnlockLifetime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more to unlock the lifetime price',
      one: '1 more to unlock the lifetime price',
    );
    return '$_temp0';
  }

  @override
  String poolForming(int number) {
    return 'Pool $number forming';
  }

  @override
  String get termsMonthly => 'Monthly';

  @override
  String get termsOneOff => 'One-off';

  @override
  String termsFixedPool(int months) {
    return '$months-month pool';
  }

  @override
  String get termsRolling => 'rolling';

  @override
  String termsNotice(int days) {
    return '$days days\' notice to leave';
  }

  @override
  String termsNoticeLastMonth(int days, String price) {
    return '$days days\' notice, last month at $price';
  }

  @override
  String termsClosesIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'closes in $days days if not started',
      one: 'closes in 1 day if not started',
    );
    return '$_temp0';
  }

  @override
  String get noDealsYet => 'No pools here yet.';

  @override
  String get somethingWentWrong => 'Something went wrong. Pull down to try again.';

  @override
  String get comingNext => 'Coming in the next update';

  @override
  String invitedYouFromTitle(String name, String business, String vendor) {
    return '$name from $business has invited you to pool on $vendor';
  }
}
