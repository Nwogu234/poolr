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
  String welcomeSlide2Sub(int count) {
    return 'Your pool starts when $count businesses are in. Nobody is charged before then.';
  }

  @override
  String get welcomeSlide3Sub => 'When more businesses join, everyone\'s price drops from the next bill.';

  @override
  String get welcomeFreeChip => 'Free to join';

  @override
  String welcomeStartsChip(int count) {
    return '$count joined. It starts!';
  }

  @override
  String get welcomeNext => 'Next';

  @override
  String get welcomeSkip => 'Skip';

  @override
  String welcomeSlideOf(int page, int total) {
    return 'Slide $page of $total';
  }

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
  String get shareTooltip => 'Share';

  @override
  String get inviteBusinessTooltip => 'Invite a business';

  @override
  String get perMonthAllInLong => 'per month, all in';

  @override
  String saveAYear(String amount) {
    return 'save $amount a year';
  }

  @override
  String joinedToUnlock(int joined, int more, String price) {
    return '$joined joined · $more more to unlock $price';
  }

  @override
  String joinedStarted(int joined) {
    return '$joined joined · pool started';
  }

  @override
  String maxSeats(int max) {
    return '$max max';
  }

  @override
  String tierIn(int n) {
    return '$n in';
  }

  @override
  String dealFreeToJoin(int n) {
    return 'Free to join. Nobody is charged until $n businesses are in. When more join, everyone\'s price drops from the next bill.';
  }

  @override
  String get termsUpFront => 'The terms, up front';

  @override
  String get termBilling => 'Billing';

  @override
  String get billingMonthly => 'Monthly, from the day the pool starts';

  @override
  String get termLength => 'Pool length';

  @override
  String lengthFixed(int months, String price) {
    return '$months months, then $price or a new pool';
  }

  @override
  String get lengthRolling => 'Rolling, no end date';

  @override
  String get termLeaving => 'Leaving';

  @override
  String leavingFixed(int months) {
    return 'In for $months months, unless someone takes your seat. Free to leave if Poolr upholds a problem with the vendor.';
  }

  @override
  String leavingRolling(int days) {
    return '$days days\' notice. Free to leave if someone takes your seat, or if Poolr upholds a problem with the vendor.';
  }

  @override
  String get termIfLeaves => 'If someone leaves';

  @override
  String ifLeavesValue(int months) {
    return 'Your price stays the same for up to $months months. Whoever leaves pays for the first; Poolr\'s price guarantee covers the rest.';
  }

  @override
  String get termData => 'Your data';

  @override
  String get dataValue => 'Yours to export, any time';

  @override
  String get termHidden => 'Hidden fees';

  @override
  String get hiddenValue => 'None';

  @override
  String get stampTitle => 'Poolr Stamp of Trust';

  @override
  String stampInspectedSince(String month, String since) {
    return 'Inspected $month · vetted since $since';
  }

  @override
  String firstInspectionDue(String month) {
    return 'First inspection due $month';
  }

  @override
  String get readFullReport => 'Read the full report';

  @override
  String get whatYouGet => 'What you get';

  @override
  String get joinThePool => 'Join the pool';

  @override
  String get freeUntilStarts => 'Free until it starts';

  @override
  String get lifetimeDealTitle => 'Lifetime deal';

  @override
  String get onceAllIn => 'once, all in';

  @override
  String paysForItself(String usual, int months) {
    return 'Usually $usual a month, so it pays for itself in $months months.';
  }

  @override
  String lifetimeProgress(int days, int joined, int more) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$joined joined · $more more to unlock the lifetime price. Closes in $days days if not started.',
      one: '$joined joined · $more more to unlock the lifetime price. Closes in 1 day if not started.',
    );
    return '$_temp0';
  }

  @override
  String get lifetimeMeansTitle => 'What \"lifetime\" means here';

  @override
  String lifetimeMeansSub(String vendor) {
    return 'Written by $vendor, checked by Poolr. This is the exact promise.';
  }

  @override
  String get promiseFeatures => 'Features';

  @override
  String get promiseLimits => 'Limits';

  @override
  String get promiseUpdates => 'Updates';

  @override
  String get promiseSupport => 'Support';

  @override
  String get promiseIfTheyClose => 'If they close';

  @override
  String get promiseNotIncluded => 'Not included';

  @override
  String get joinForFree => 'Join for free';

  @override
  String lifetimeCharge(String price, String nth) {
    return 'Charged $price once, only when the $nth business joins.';
  }

  @override
  String poolFullLead(int number) {
    return 'Pool $number is full.';
  }

  @override
  String poolFullBody(int seats, String price, int next) {
    return ' $seats businesses are paying $price. The next business to join starts Pool $next, with the same prices and terms.';
  }

  @override
  String priceAtSize(int n) {
    return ' /month at $n';
  }

  @override
  String usuallyDownTo(String usual, String price, int n) {
    return 'Usually $usual · down to $price at $n';
  }

  @override
  String poolJoined(int number, int joined) {
    return 'Pool $number · $joined joined';
  }

  @override
  String moreToUnlockPricePct(int count, String price, int pct) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more to unlock $price, $pct% off',
      one: '1 more to unlock $price, $pct% off',
    );
    return '$_temp0';
  }

  @override
  String get waitForSeatTitle => 'Rather wait for a seat in a full pool?';

  @override
  String waitForSeatBody(String price) {
    return 'If a seat frees up, it\'s offered to businesses waiting, Pro members first. You\'d pay $price.';
  }

  @override
  String get tellMeSeat => 'Tell me if a seat frees up';

  @override
  String mergeNote(int number, String vendor) {
    return 'If Pool $number stays small, Poolr merges it with any other $vendor pool when that lowers everyone\'s price.';
  }

  @override
  String joinPoolNumber(int number) {
    return 'Join Pool $number for free';
  }

  @override
  String nobodyCharged(int n) {
    return 'Nobody is charged until $n businesses join.';
  }

  @override
  String vendorRegistered(String town, String companyNumber) {
    return '$town · Companies House $companyNumber';
  }

  @override
  String onPoolrSince(String month) {
    return 'On Poolr since $month.';
  }

  @override
  String stampInspectedHeader(String month) {
    return 'Poolr Stamp of Trust · Inspected $month';
  }

  @override
  String gradeOfFour(int n) {
    return 'Grade $n of 4';
  }

  @override
  String get doesWell => 'Does well';

  @override
  String get needsWork => 'Needs work';

  @override
  String get readFullInspection => 'Read the full inspection report';

  @override
  String howVetted(String vendor) {
    return 'How Poolr vetted $vendor';
  }

  @override
  String get vetIdentityChecked => 'Identity and Companies House checked';

  @override
  String get vetProduct => 'Product tested by our team';

  @override
  String get vetTerms => 'Terms checked for hidden fees';

  @override
  String get vetQuarterly => 'Inspected every quarter';

  @override
  String get fromMembers => 'From pool members';

  @override
  String reviewsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count reviews', one: '1 review');
    return '$_temp0';
  }

  @override
  String verifiedMember(String reviewer) {
    return 'Verified pool member · $reviewer';
  }

  @override
  String vettedThisWeek(String vendor, String month) {
    return '$vendor passed Poolr\'s vetting this week. It\'s yet to have its first inspection, which is due in $month once members have used it for a full quarter.';
  }

  @override
  String vettedInMonth(String vendor, String since, String month) {
    return '$vendor passed Poolr\'s vetting in $since. It\'s yet to have its first inspection, which is due in $month once members have used it for a full quarter.';
  }

  @override
  String get whatVettingChecked => 'What vetting checked';

  @override
  String get vetIdentity => 'Identity and Companies House';

  @override
  String firstInspectionDot(String month) {
    return 'First inspection · due $month';
  }

  @override
  String get moneyProtectedLead => 'Your money is protected.';

  @override
  String moneyProtectedBody(String vendor) {
    return ' Poolr holds $vendor\'s payments until the service is delivered, and longer for new vendors.';
  }

  @override
  String get noReviewsYet =>
      'No reviews yet. Members of the first pool will be asked for feedback after their first month.';

  @override
  String seeVendorPool(String vendor) {
    return 'See $vendor\'s pool';
  }

  @override
  String get inspectionReport => 'Inspection report';

  @override
  String reportMeta(int q, int year, String date, String month) {
    return 'Q$q $year · Inspected $date · Next due $month';
  }

  @override
  String get overall => 'Overall';

  @override
  String gradeScore(String grade, int score) {
    return '$grade · $score/100';
  }

  @override
  String get aiSummary => 'Summary, drafted with AI and checked by a Poolr inspector';

  @override
  String get didRight => 'What they did right';

  @override
  String get fellShort => 'Where they fell short';

  @override
  String vendorResponse(String vendor) {
    return '$vendor\'s response';
  }

  @override
  String get howReportMade => 'How this report was made';

  @override
  String get howReportMadeBody => 'From delivery records, renewals, disputes and private member feedback. ';

  @override
  String get seeEvidence => 'See the evidence';

  @override
  String get howGradesWork => 'How grades work';

  @override
  String get inboxTitle => 'Inbox';

  @override
  String get inboxSettings => 'Settings';

  @override
  String get inboxNeedsYou => 'Needs you';

  @override
  String get inboxToday => 'Today';

  @override
  String get inboxThisWeek => 'This week';

  @override
  String get inboxEarlier => 'Earlier';

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hrs ago',
      one: '1 hr ago',
      zero: 'just now',
    );
    return '$_temp0';
  }

  @override
  String get inboxEmpty => 'Nothing here yet.';

  @override
  String pledgeJoiningAs(String vendor) {
    return 'Joining the $vendor pool as';
  }

  @override
  String pledgeBusinessLine(String business, String number) {
    return '$business · $number';
  }

  @override
  String get closeTooltip => 'Close';

  @override
  String get pledgeYouPay => 'You\'ll pay, per month, all in';

  @override
  String get pledgeYouPayOnce => 'You\'ll pay once, all in';

  @override
  String get orLess => 'or less';

  @override
  String tierChip(int n, String price) {
    return '$n in: $price';
  }

  @override
  String get pledgeNothingTodayLead => 'Nothing is charged today.';

  @override
  String pledgeNothingTodayBody(String nth) {
    return ' You\'ll be charged when the $nth business joins. We\'ll tell you first.';
  }

  @override
  String get pledgeChangeMindLead => 'Change your mind?';

  @override
  String get pledgeChangeMindBody => ' Cancel any time before the pool starts.';

  @override
  String pledgeFixedLead(int months) {
    return '$months-month pool.';
  }

  @override
  String pledgeFixedBody(String price, int protected) {
    return ' Leave early only if someone takes your seat. Then $price, or join a new pool. If someone else leaves, your price is protected for up to $protected months.';
  }

  @override
  String get pledgeRollingLead => 'Rolling pool.';

  @override
  String pledgeRollingBody(int days, int protected) {
    return ' Leave with $days days\' notice. If someone else leaves, your price is protected for up to $protected months.';
  }

  @override
  String cardLine(String last4) {
    return 'Business card ·· $last4';
  }

  @override
  String vatInvoiceTo(String email) {
    return 'VAT invoice to $email';
  }

  @override
  String get change => 'Change';

  @override
  String get joinPayNothing => 'Join the pool, pay nothing today';

  @override
  String get agreePoolTermsLead => 'By joining you agree to the ';

  @override
  String get poolTermsLink => 'pool terms';

  @override
  String get noCardYet => 'Add a card to join';

  @override
  String get youreIn => 'You\'re in';

  @override
  String joinedMoreToStart(int count, String vendor) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more businesses and the $vendor pool starts. Nothing has been charged.',
      one: '1 more business and the $vendor pool starts. Nothing has been charged.',
    );
    return '$_temp0';
  }

  @override
  String joinedStartedNow(String vendor, String price) {
    return 'The $vendor pool has started. Everyone is charged $price today.';
  }

  @override
  String joinedSeatsNote(int start, int max) {
    return 'You are the highlighted seat. $start businesses start the pool, $max is the most.';
  }

  @override
  String get knowSomeone => 'Know someone who\'d want this?';

  @override
  String knowSomeoneSub(int max, String price) {
    return 'Each business that joins lowers everyone\'s price. At $max, you\'d all pay $price a month.';
  }

  @override
  String get shareWhatsApp => 'WhatsApp';

  @override
  String get shareLinkedIn => 'LinkedIn';

  @override
  String get shareEmail => 'Email';

  @override
  String get shareCopyLink => 'Copy link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String shareMessageMonthly(String vendor, String price, String usual, int n) {
    return 'I\'m pooling with a few businesses to get $vendor for $price a month instead of $usual. Want in? Nobody pays until $n of us join.';
  }

  @override
  String shareMessageOneOff(String vendor, String price, String usual, int n) {
    return 'I\'m pooling with a few businesses to get $vendor for $price instead of $usual. Want in? Nobody pays until $n of us join.';
  }

  @override
  String shareEmailSubject(String vendor) {
    return 'Join our $vendor pool on Poolr';
  }

  @override
  String get editMessage => 'Edit message';

  @override
  String get doneEditing => 'Done';

  @override
  String get goToMyPool => 'Go to my pool';

  @override
  String get followOnWebLead => 'You can follow your pool on the web. Want alerts on your phone? ';

  @override
  String get getTheApp => 'Get the app';

  @override
  String get followOnWebTail => ' and sign in with the same email.';

  @override
  String get myPoolsTitle => 'My Pools';

  @override
  String get startAPool => 'Start a pool';

  @override
  String get youPayMonthly => 'You pay each month';

  @override
  String get savedThisYear => 'Saved so far this year';

  @override
  String nextPaymentLine(String amount, String vendor, String date) {
    return 'Next payment $amount to $vendor on $date';
  }

  @override
  String get groupNeedsYou => 'Needs you';

  @override
  String get groupLive => 'Live pools';

  @override
  String get groupFinished => 'Finished';

  @override
  String poolOfToStart(int count, int joined, int start) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$joined of $start · $count more to start',
      one: '$joined of $start · 1 more to start',
    );
    return '$_temp0';
  }

  @override
  String livePoolLine(String price, int count) {
    return '$price/month · $count businesses';
  }

  @override
  String livePoolFull(String price, int count) {
    return '$price/month · $count businesses · full';
  }

  @override
  String endedPoolLine(int months, String date) {
    return '$months-month pool ended $date';
  }

  @override
  String endedLine(String date) {
    return 'Ended $date';
  }

  @override
  String get statusShareIt => 'Share it';

  @override
  String get statusLive => 'Live';

  @override
  String get statusEnded => 'Ended';

  @override
  String get noPoolsYet => 'You\'re not in any pools yet. Join one from Poolr Deals.';

  @override
  String poolTitle(String vendor) {
    return '$vendor pool';
  }

  @override
  String startedByLine(String who) {
    return 'Started by $who';
  }

  @override
  String get backToMyPools => 'Back to My Pools';

  @override
  String get waitingToStart => 'Waiting to start';

  @override
  String poolLiveHero(int count) {
    return 'Live · $count businesses';
  }

  @override
  String heroToUnlock(int count, String price, int pct) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more to unlock $price, $pct% off',
      one: '1 more to unlock $price, $pct% off',
    );
    return '$_temp0';
  }

  @override
  String heroPaying(String price) {
    return 'You\'re paying $price a month';
  }

  @override
  String heroJoined(int count) {
    return '$count joined';
  }

  @override
  String heroStartsAt(int n) {
    return 'starts at $n';
  }

  @override
  String heroFullAt(int n) {
    return 'full at $n';
  }

  @override
  String get inviteABusiness => 'Invite a business';

  @override
  String get yourPrice => 'Your price';

  @override
  String tierAt(int n) {
    return 'At $n';
  }

  @override
  String chargedWhenStarts(String price, String nth, String last4) {
    return 'You\'ll be charged $price when the $nth business joins, then monthly. Your card ·· $last4 is saved, not charged.';
  }

  @override
  String get whosIn => 'Who\'s in';

  @override
  String startedThePool(String date) {
    return 'Started the pool · $date';
  }

  @override
  String get joinedToday => 'Joined today';

  @override
  String joinedOn(String date) {
    return 'Joined $date';
  }

  @override
  String get openSeat => 'Open seat';

  @override
  String get membersPrivacy => 'Members see business names only, never card or contact details.';

  @override
  String get commentsTitle => 'Comments';

  @override
  String seeAllCount(int count) {
    return 'See all $count';
  }

  @override
  String replyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reply · $count replies',
      one: 'Reply · 1 reply',
    );
    return '$_temp0';
  }

  @override
  String get replyLabel => 'Reply';

  @override
  String get addAComment => 'Add a comment';

  @override
  String get dictateComment => 'Dictate a comment';

  @override
  String get paymentsTitle => 'Payments';

  @override
  String get noPaymentsYet => 'No payments yet. Your first one will show here with its VAT invoice.';

  @override
  String get poolTerms => 'Pool terms';

  @override
  String get cancelMyPledge => 'Cancel my pledge';

  @override
  String get freeUntilPoolStarts => 'Free until the pool starts';

  @override
  String get cancelPledgeTitle => 'Cancel your pledge?';

  @override
  String cancelPledgeBody(String vendor) {
    return 'Your seat in the $vendor pool will be freed. You won\'t be charged.';
  }

  @override
  String get keepMyPledge => 'Keep my pledge';

  @override
  String commentsHeader(String vendor) {
    return '$vendor pool · Comments';
  }

  @override
  String get filterAll => 'All';

  @override
  String filterQuestions(String vendor) {
    return 'Questions for $vendor';
  }

  @override
  String get filterPinned => 'Pinned';

  @override
  String get pinnedLead => 'Pinned by Poolr:';

  @override
  String pinnedBody(String vendor) {
    return ' Comments are visible to everyone in this pool and to $vendor. Never share card or bank details here.';
  }

  @override
  String get badgeTrusted => 'Trusted';

  @override
  String get badgeLongStanding => 'Long-standing';

  @override
  String get badgeVendor => 'Vendor';

  @override
  String questionFor(String vendor) {
    return 'QUESTION FOR $vendor';
  }

  @override
  String waitingForVendor(String vendor, String within) {
    return 'Waiting for $vendor · they usually reply within $within';
  }

  @override
  String get withinADay => 'a day';

  @override
  String withinHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count hours', one: 'an hour');
    return '$_temp0';
  }

  @override
  String withinDays(int count) {
    return '$count days';
  }

  @override
  String get commentsFooter => 'Comments stay with the pool. Replies go into threads, so nothing gets lost.';

  @override
  String askVendor(String vendor) {
    return 'Ask $vendor';
  }

  @override
  String get sendComment => 'Send';

  @override
  String replyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get cancelReply => 'Cancel';

  @override
  String get commentHasPaymentDetails => 'For your safety, comments can\'t include card or bank details.';

  @override
  String get commentRateLimited => 'You\'re posting quickly. Wait a moment and try again.';

  @override
  String likeCount(int count) {
    return 'Like, $count';
  }

  @override
  String get timeYesterday => 'yesterday';

  @override
  String timeDaysAgo(int count) {
    return '$count days ago';
  }

  @override
  String get inviteBusinesses => 'Invite businesses';

  @override
  String shareSheetSub(int count, String vendor) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$vendor pool · $count more start it. Each extra business lowers everyone\'s price.',
      one: '$vendor pool · 1 more starts it. Each extra business lowers everyone\'s price.',
      zero: '$vendor pool. Each extra business lowers everyone\'s price.',
    );
    return '$_temp0';
  }

  @override
  String get orInviteByEmail => 'Or invite by email';

  @override
  String get businessEmailLabel => 'Business email';

  @override
  String get businessEmailHint => 'name@business.co.uk';

  @override
  String get send => 'Send';

  @override
  String inviteSent(String email) {
    return 'Invite sent to $email';
  }

  @override
  String get sharePrivacy =>
      'People you invite see the deal, the vendor\'s grade and who\'s in. They don\'t see your card or contact details.';

  @override
  String invitedYouFromTitle(String name, String business, String vendor) {
    return '$name from $business has invited you to pool on $vendor';
  }

  @override
  String shareMessageLifetime(String vendor, String price, String usual, int n) {
    return 'I\'m pooling with a few businesses to get $vendor for life for $price, instead of $usual a month. Want in? Nobody pays until $n of us join.';
  }

  @override
  String knowSomeoneSubOneOff(int max, String price) {
    return 'Each business that joins lowers everyone\'s price. At $max, you\'d all pay $price.';
  }

  @override
  String knowSomeoneSubSingle(String price, int n) {
    return 'The $price price unlocks when $n businesses are in.';
  }

  @override
  String get liveRollingPill => 'Live · rolling';

  @override
  String liveFixedPill(int months) {
    return 'Live · $months months';
  }

  @override
  String seatOpenBannerLead(String name, String date) {
    return '$name is leaving on $date.';
  }

  @override
  String seatOpenBannerBody(String price, int months, String name, int more) {
    return ' Your price stays $price for up to $months months. $name pays for the first, and Poolr\'s price guarantee covers up to $more more.';
  }

  @override
  String seatOpenBannerBodyNoGuarantee(String price, String name) {
    return ' Your price stays $price for a month. $name pays for it.';
  }

  @override
  String get whatHappensToPrice => 'What happens to your price';

  @override
  String stepNowTo(String date) {
    return 'Now to $date';
  }

  @override
  String stepNowToNote(String name) {
    return '$name works their notice and keeps paying';
  }

  @override
  String stepDateRange(String from, String to) {
    return '$from to $to';
  }

  @override
  String stepProtected(String price) {
    return '$price, protected';
  }

  @override
  String stepProtectedNote(String name) {
    return '$name\'s last month at the full price covers the empty seat';
  }

  @override
  String stepGuarantee(String price) {
    return '$price, Poolr price guarantee';
  }

  @override
  String get stepGuaranteeNote => 'If the seat is still empty, Poolr pays the difference from its own fee';

  @override
  String stepFromIfEmpty(String date) {
    return 'From $date, if still empty';
  }

  @override
  String stepFromIfEmptyNote(int count, String price) {
    return 'The $count-business price. Back to $price the moment someone joins';
  }

  @override
  String get fillSeatTitle => 'Fill the seat and nothing changes';

  @override
  String fillSeatBody(int count, String vendor) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Poolr is offering it to $count businesses waiting for $vendor. You can share it too.',
      one: 'Poolr is offering it to 1 business waiting for $vendor. You can share it too.',
      zero: 'You can share the open seat with businesses you know.',
    );
    return '$_temp0';
  }

  @override
  String get shareOpenSeat => 'Share the open seat';

  @override
  String get mergingLead => 'Merging:';

  @override
  String mergingBody(String vendor) {
    return ' if another $vendor pool can join yours and everyone\'s price goes down, Poolr merges them automatically. It never merges to a higher price.';
  }

  @override
  String memberYou(String name) {
    return '$name · you';
  }

  @override
  String memberLeaving(String name, String date) {
    return '$name · leaving $date';
  }

  @override
  String get leaveThisPool => 'Leave this pool';

  @override
  String leavePoolTitle(String vendor) {
    return 'Leave the $vendor pool';
  }

  @override
  String get whyLeaving => 'Why are you leaving?';

  @override
  String get whyLeavingRolling =>
      'This is a rolling pool. Whoever leaves covers the cost of the empty seat, so the others\' price doesn\'t jump.';

  @override
  String get leaveShareTitle => 'Bring someone to take my seat';

  @override
  String get leaveShareBody => 'Share a link. When they join, you leave straight away.';

  @override
  String get leaveFree => 'Free';

  @override
  String get leaveShareCta => 'Share my seat';

  @override
  String get leaveShareNote => 'You keep your seat until someone joins.';

  @override
  String leaveNoticeTitle(int days) {
    return 'Give $days days\' notice';
  }

  @override
  String leaveNoticeBody(String price, String date, String vendor, String normal) {
    return 'You pay $price until $date. Your last month is at $vendor\'s normal price, $normal, charged today. If your seat stays empty, that keeps everyone else at $price for a month, then Poolr\'s price guarantee takes over.';
  }

  @override
  String leaveNoticeCta(String amount) {
    return 'Give notice and pay $amount';
  }

  @override
  String get leaveNoticeNote => 'If someone takes your seat during your notice, you get the extra back.';

  @override
  String leaveProblemTitle(String vendor) {
    return 'Something is wrong with $vendor';
  }

  @override
  String leaveProblemBody(String vendor) {
    return 'Tell Poolr what\'s happened. If we agree, you leave with no extra charge and $vendor covers the cost.';
  }

  @override
  String get leaveProblemPrice => '£0 if upheld';

  @override
  String get leaveProblemCta => 'Report the problem';

  @override
  String leaveProblemNote(String vendor) {
    return '$vendor has 2 working days to reply. Their payment is held meanwhile.';
  }

  @override
  String get leaveFixedNote =>
      'Fixed-term pools (3, 6 or 12 months) work differently: you\'re in for the term unless someone takes your seat.';

  @override
  String noticeGiven(String date) {
    return 'Notice given. You leave on $date.';
  }

  @override
  String get whatDoYouNeed => 'What do you need?';

  @override
  String get needHint => 'For example: payroll for 8 staff, under £40 a month';

  @override
  String get speakTooltip => 'Say what you need';

  @override
  String get typeOrSpeak => 'Type, or tap the mic and speak';

  @override
  String get poolsYouCouldJoin => 'Pools you could join now';

  @override
  String suggestionLine(String grade, int joined, int start, int more) {
    return '$grade · $joined of $start joined · $more more to start';
  }

  @override
  String get joiningQuickest => 'Joining a pool that\'s already filling is the quickest way in.';

  @override
  String get orStartYourOwn => 'Or start your own';

  @override
  String get whichVendor => 'Which vendor?';

  @override
  String get vendorHint => 'Vendor name';

  @override
  String notOnPoolrYet(String vendor) {
    return '$vendor isn\'t a Poolr vendor yet. You have two options:';
  }

  @override
  String get startConnectPool => 'Start a Connect pool';

  @override
  String connectOptionBody(String vendor) {
    return 'Find other businesses who want $vendor and arrange it together, directly with $vendor. Payments happen outside Poolr and aren\'t protected.';
  }

  @override
  String get proBadge => 'PRO';

  @override
  String inviteVendorToPoolr(String vendor) {
    return 'Invite $vendor to Poolr';
  }

  @override
  String get inviteOptionBody =>
      'We ask them to apply. If they pass vetting, you can start a full pool with payments and protection.';

  @override
  String get forPoolrVendorLead => 'For a Poolr vendor, starting a pool is free, with payments and protection. ';

  @override
  String startVendorPool(String vendor) {
    return 'Start a $vendor pool';
  }

  @override
  String get connectFreeToJoin => 'Joining a Connect pool is free. Only starting one needs Pro.';

  @override
  String get connectPoolTitle => 'Connect pool';

  @override
  String get connectWarningLead => 'Arranged outside Poolr. Not protected.';

  @override
  String connectWarningBody(String vendor) {
    return ' $vendor isn\'t a Poolr vendor, so no money goes through Poolr. There\'s no Stamp of Trust, no held payments and no disputes.';
  }

  @override
  String connectStartedBy(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Started by $name · $count businesses interested',
      one: 'Started by $name · 1 business interested',
    );
    return '$_temp0';
  }

  @override
  String bringOntoPoolr(String vendor) {
    return 'Bring $vendor onto Poolr';
  }

  @override
  String bringOntoPoolrBody(String vendor) {
    return 'If $vendor passes vetting, this can become a full Poolr pool with one price, payments and protection.';
  }

  @override
  String inviteAsks(int asked, int count) {
    return '$asked of $count members have asked';
  }

  @override
  String youAsked(String vendor) {
    return 'You\'ve asked Poolr to invite $vendor.';
  }

  @override
  String get whosInterested => 'Who\'s interested';

  @override
  String startedIt(String name) {
    return '$name · started it';
  }

  @override
  String get joinSharesName => 'Joining shares your business name with this group only.';

  @override
  String get connectJoined => 'You\'re in this Connect pool.';

  @override
  String get proTitle => 'Poolr Pro';

  @override
  String get proHeading => 'Do more with Poolr';

  @override
  String get proSub => 'Pools for Poolr vendors are always free. Pro is for businesses who want more.';

  @override
  String get proPerk1 => 'Start Connect pools';

  @override
  String get proPerk1Body => 'Find businesses for any tool, even if the vendor isn\'t on Poolr';

  @override
  String get proPerk2 => 'Early access to new deals';

  @override
  String get proPerk2Body => 'See new vendors 48 hours before everyone else';

  @override
  String get proPerk3 => 'First in line for freed seats';

  @override
  String get proPerk3Body => 'When someone leaves a full pool, you\'re offered the seat first';

  @override
  String get proPerk4 => 'Priority disputes';

  @override
  String get proPerk4Body => 'A Poolr reviewer picks up your case first';

  @override
  String get proPerk5 => 'More pools at once';

  @override
  String get proPerk5Body => 'Up to 15 pools, instead of 5';

  @override
  String get proJoiningFree => 'Joining any pool, including Connect pools, stays free.';

  @override
  String startPro(String price) {
    return 'Start Pro · $price a month';
  }

  @override
  String get proCancelNote => 'Cancel any time. Price shown is an example.';

  @override
  String get listeningOr => 'Listening… or ';

  @override
  String get typeInstead => 'type instead';

  @override
  String get micUnavailable => 'Speech isn\'t available on this phone. Type what you need instead.';

  @override
  String notOnPoolrConnect(String vendor) {
    return '$vendor isn\'t a Poolr vendor yet. Start a Connect pool to find other businesses who want it. Once it\'s set up, you can invite $vendor to Poolr from there.';
  }

  @override
  String onPoolrLead(String vendor) {
    return '$vendor is on Poolr, so starting a pool is free and your payments are protected. ';
  }

  @override
  String fillSeatBodyQueue(String vendor) {
    return 'Poolr is offering it to businesses in the queue for $vendor. You can share it too.';
  }

  @override
  String joinToInvite(String vendor) {
    return 'Join this Connect pool to invite $vendor to Poolr.';
  }

  @override
  String inviteVendorSub(String vendor) {
    return 'Share this with someone you know at $vendor, or let Poolr email them.';
  }

  @override
  String vendorShareMessage(String vendor, int count) {
    return 'Hi $vendor team. $count businesses want to use $vendor together through Poolr. You can apply to join Poolr here:';
  }

  @override
  String vendorEmailSubject(int count, String vendor) {
    return '$count businesses want $vendor on Poolr';
  }

  @override
  String get orPoolrEmails => 'Or Poolr emails them';

  @override
  String get vendorEmailHint => 'name@company.com';

  @override
  String get vendorInviteThanks => 'Thanks, we\'ll let them know.';

  @override
  String get vendorInviteBadEmail => 'Check the email address.';

  @override
  String get vendorInviteRateLimited => 'You\'ve sent today\'s invites. Try again tomorrow.';

  @override
  String get disputesTitle => 'Problems and disputes';

  @override
  String get disputesOpen => 'Open';

  @override
  String get disputesSettled => 'Settled';

  @override
  String disputesCaseLine(String vendor, String caseNumber) {
    return '$vendor pool · case $caseNumber';
  }

  @override
  String get disputesStatusReviewing => 'Reviewing';

  @override
  String get disputesStatusWaiting => 'Waiting';

  @override
  String disputesStatusReplied(String vendor) {
    return '$vendor replied';
  }

  @override
  String get disputesStepReported => 'You reported it';

  @override
  String disputesScreenshots(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count screenshots', one: '1 screenshot');
    return '$_temp0';
  }

  @override
  String disputesStepReplied(String vendor) {
    return '$vendor replied';
  }

  @override
  String disputesStepWaiting(String vendor) {
    return '$vendor to reply';
  }

  @override
  String disputesReplyBy(String date) {
    return 'By $date';
  }

  @override
  String get disputesStepReviewing => 'Poolr is reviewing';

  @override
  String get disputesStepPoolrReview => 'Poolr review';

  @override
  String disputesDecideBy(String date) {
    return 'Now · we\'ll decide by $date';
  }

  @override
  String get disputesStepDecision => 'Decision';

  @override
  String disputesHeld(String vendor) {
    return '$vendor\'s payment for your seat is on hold until this is settled.';
  }

  @override
  String get disputesAddEvidence => 'Add evidence';

  @override
  String get disputesMessage => 'Message';

  @override
  String disputesSettledLine(String vendor, String date) {
    return '$vendor · settled $date';
  }

  @override
  String disputesRefunded(String amount) {
    return '$amount refunded';
  }

  @override
  String get disputesClosed => 'Closed';

  @override
  String get disputesWithdrawn => 'Withdrawn';

  @override
  String get disputesReportCta => 'Report a problem';

  @override
  String get disputesTryVendorFirst => 'Try the vendor first? Poolr steps in if it isn\'t sorted.';

  @override
  String get disputesEmpty => 'No problems reported.';

  @override
  String disputesMessageTitle(String caseNumber) {
    return 'Message about case $caseNumber';
  }

  @override
  String get disputesMessageHint => 'Write your message';

  @override
  String get disputesMessageSent => 'Message sent';

  @override
  String disputesStepNoReply(String vendor) {
    return 'No reply from $vendor';
  }

  @override
  String get reportProblemTitle => 'Report a problem';

  @override
  String get reportProblemWhichPool => 'Which pool?';

  @override
  String reportProblemPoolLine(String price, String month) {
    return '$price/month · live since $month';
  }

  @override
  String reportProblemPoolPrice(String price) {
    return '$price/month';
  }

  @override
  String get reportProblemWhatWentWrong => 'What went wrong?';

  @override
  String get reportProblemNotAsDescribed => 'Not as described';

  @override
  String get reportProblemNotDelivered => 'Not delivered';

  @override
  String get reportProblemChargedWrongly => 'Charged wrongly';

  @override
  String get reportProblemPoorSupport => 'Poor support';

  @override
  String get reportProblemSomethingElse => 'Something else';

  @override
  String get reportProblemTellUs => 'Tell us what happened';

  @override
  String get reportProblemTypeOrSpeak => 'Type or speak';

  @override
  String get reportProblemSpeak => 'Speak instead';

  @override
  String get reportProblemAddProof => 'Add proof (optional)';

  @override
  String get reportProblemAddProofButton => 'Add screenshots or emails';

  @override
  String get reportProblemPutRight => 'What would put it right?';

  @override
  String get reportProblemGiveWhatPromised => 'Give me what was promised';

  @override
  String get reportProblemRefundThisMonth => 'Refund this month';

  @override
  String get reportProblemLeaveFree => 'Let me leave the pool for free';

  @override
  String reportProblemSend(String vendor) {
    return 'Send to $vendor and Poolr';
  }

  @override
  String reportProblemReplyNote(String vendor, int days) {
    String _temp0 = intl.Intl.pluralLogic(days, locale: localeName, other: '$days working days', one: '1 working day');
    return '$vendor has $_temp0 to reply. Their payment is held meanwhile.';
  }

  @override
  String reportProblemSent(String vendor, int number) {
    return 'Sent to $vendor and Poolr. Your case number is $number.';
  }

  @override
  String get reportProblemRateLimited => 'You\'ve reported a lot of problems today. Try again tomorrow.';

  @override
  String get reportProblemAlreadyOpen => 'There\'s already an open problem for this pool.';

  @override
  String get reportProblemNotReportable =>
      'You can report a problem on a pool you\'re in, or one you left in the last 90 days.';

  @override
  String get reportProblemNotSent => 'That didn\'t send. Try again.';

  @override
  String reportProblemRemoveFile(String name) {
    return 'Remove $name';
  }

  @override
  String get nextPoolOnList => 'You\'re on the list. We\'ll tell you if a seat frees up.';

  @override
  String get nextPoolListFailed => 'We couldn\'t add you to the list. Please try again.';

  @override
  String get reauthTitle => 'Confirm it\'s you';

  @override
  String get reauthSub1 => 'We\'ve sent a code to ';

  @override
  String get reauthSub2 => ' to confirm this change.';

  @override
  String get accountTitle => 'Account';

  @override
  String get accountRoleOwner => 'Owner';

  @override
  String get accountRoleCanJoin => 'Can join pools';

  @override
  String get accountRoleInvoicesOnly => 'Invoices only';

  @override
  String accountRoleAtBusiness(String role, String business) {
    return '$role · $business';
  }

  @override
  String get accountBusinessVerified => 'Business verified';

  @override
  String get accountTryPro => 'Try Poolr Pro';

  @override
  String get accountTryProBody => 'Start Connect pools, early access to deals';

  @override
  String get accountStandingMember => 'Member';

  @override
  String get accountYourStanding => 'Your standing';

  @override
  String accountPaymentsOnTime(int onTime, int due) {
    return '$onTime of $due payments on time';
  }

  @override
  String get accountGroupMoney => 'Money';

  @override
  String get accountPaymentMethods => 'Payment methods';

  @override
  String accountCardDefault(String brand, String last4) {
    return '$brand ·· $last4, default';
  }

  @override
  String get accountBilling => 'Payments and VAT invoices';

  @override
  String accountNextPayment(String amount, String date) {
    return 'Next: $amount on $date';
  }

  @override
  String get accountDisputes => 'Problems and disputes';

  @override
  String accountDisputesOpen(int count) {
    return '$count open, Poolr is reviewing';
  }

  @override
  String get accountGroupBusiness => 'Business';

  @override
  String get accountBusinessDetails => 'Business details';

  @override
  String get accountBusinessDetailsSub => 'Name, address, VAT number';

  @override
  String get accountTeam => 'Team and permissions';

  @override
  String accountTeamSub(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count people', one: '1 person');
    return '$_temp0 · who can join pools';
  }

  @override
  String get accountGroupApp => 'App';

  @override
  String get accountNotifications => 'Notifications';

  @override
  String get accountNotificationsSub => 'Push and email';

  @override
  String get accountSignInSecurity => 'Sign-in and security';

  @override
  String get accountPasskeyHere => 'Face ID passkey on this phone';

  @override
  String get accountPrivacy => 'Privacy and your data';

  @override
  String get accountPrivacySub => 'What other members see · download data';

  @override
  String get accountGroupHelp => 'Help';

  @override
  String get accountHelpCentre => 'Help centre';

  @override
  String get accountContact => 'Contact Poolr';

  @override
  String get accountContactSub => 'Chat, usually replies within an hour';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountCloseBusiness => 'Close my business account';

  @override
  String get businessTeamTitle => 'Business and team';

  @override
  String get businessTeamDetails => 'Business details';

  @override
  String get businessTeamName => 'Name';

  @override
  String get businessTeamCompanyNo => 'Company no.';

  @override
  String businessTeamCompanyNoValue(String number) {
    return '$number · from Companies House';
  }

  @override
  String get businessTeamAddress => 'Address';

  @override
  String get businessTeamSector => 'Sector';

  @override
  String businessTeamSectorValue(String sector, int count) {
    return '$sector · $count staff';
  }

  @override
  String get businessTeamCountry => 'Country';

  @override
  String businessTeamCountryValue(String country, String currency, String vat) {
    return '$country · $currency · $vat% VAT';
  }

  @override
  String get businessTeamShownAs => 'Shown to members as';

  @override
  String get businessTeamAutoUpdate => 'Name and address update from Companies House automatically.';

  @override
  String get businessTeamSomethingWrong => 'Something wrong?';

  @override
  String get businessTeamTeam => 'Team';

  @override
  String get businessTeamYou => 'You';

  @override
  String get businessTeamRoleOwner => 'Owner';

  @override
  String get businessTeamRoleCanJoin => 'Can join pools';

  @override
  String get businessTeamRoleInvoices => 'Invoices only';

  @override
  String get businessTeamInvite => 'Invite someone';

  @override
  String get businessTeamRolesTitle => 'What each role can do';

  @override
  String get businessTeamRoleOwnerBody => 'everything, including cards and closing the account.';

  @override
  String get businessTeamRoleCanJoinBody => 'join and start pools up to a monthly limit you set.';

  @override
  String get businessTeamRoleInvoicesBody => 'see and download invoices. Handy for your accountant.';

  @override
  String get businessTeamMonthlyLimit => 'Monthly limit for team pools';

  @override
  String get businessTeamNameLabel => 'Business name';

  @override
  String get businessTeamNameInvalid => 'Names can\'t contain web or email addresses.';

  @override
  String get businessTeamSave => 'Save';

  @override
  String get businessTeamEmail => 'Work email';

  @override
  String get businessTeamRole => 'Role';

  @override
  String get businessTeamSendInvite => 'Send invite';

  @override
  String businessTeamInviteSent(String email) {
    return 'Invite sent to $email.';
  }

  @override
  String get businessTeamInvited => 'Invite sent';

  @override
  String get businessTeamRemove => 'Remove from team';

  @override
  String businessTeamRemoved(String name) {
    return '$name removed from the team.';
  }

  @override
  String businessTeamRoleChanged(String name, String role) {
    return '$name\'s role is now $role.';
  }

  @override
  String get privacyTitle => 'Privacy and security';

  @override
  String get privacySigningIn => 'Signing in';

  @override
  String get privacyFaceId => 'Open the app with Face ID';

  @override
  String privacyFaceIdDevice(String device, String date) {
    return 'This $device · added $date';
  }

  @override
  String get privacyOn => 'On';

  @override
  String get privacyOff => 'Off';

  @override
  String get privacyAddPasskey => 'Add a passkey on another device';

  @override
  String get privacyDevices => 'Signed-in devices';

  @override
  String get privacyThisDevice => 'This device';

  @override
  String privacyLastActive(String date) {
    return 'Last active $date';
  }

  @override
  String get privacyWhatOthersSee => 'What others see';

  @override
  String get privacyMembersWho => 'Other pool members';

  @override
  String get privacyMembersSee => ' see your business name and when you joined.';

  @override
  String get privacyVendorsWho => 'Vendors';

  @override
  String get privacyVendorsSee => ' see your business name, the pool, and what you need to get set up.';

  @override
  String get privacyNobodyWho => 'Nobody';

  @override
  String get privacyNobodySee => ' sees your card, your contact details, or your other pools.';

  @override
  String get privacyShowInitials => 'Show initials instead of my business name in pools';

  @override
  String get privacyYourData => 'Your data';

  @override
  String get privacyDownload => 'Download my data';

  @override
  String get privacyDownloadSub => 'Pools, payments, invoices and messages';

  @override
  String get privacyDownloadFailed => 'We couldn\'t prepare your data. Try again.';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get standingTitle => 'Your standing';

  @override
  String get standingLevelMember => 'Member';

  @override
  String get standingLevelTrusted => 'Trusted member';

  @override
  String get standingLevelLongStanding => 'Long-standing member';

  @override
  String get standingBadgeNote => 'Vendors and other members see this badge next to your business name.';

  @override
  String standingToTrusted(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months more months of on-time payments to Trusted',
      one: '1 more month of on-time payments to Trusted',
    );
    return '$_temp0';
  }

  @override
  String standingToLongStanding(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months more months of on-time payments to Long-standing',
      one: '1 more month of on-time payments to Long-standing',
    );
    return '$_temp0';
  }

  @override
  String get standingBasedOn => 'What it\'s based on';

  @override
  String get standingPaymentsOnTime => 'Payments on time';

  @override
  String get standingPoolsCompleted => 'Pools completed or still in';

  @override
  String get standingLeftWithReplacement => 'Left a pool with a replacement';

  @override
  String get standingProblemsRaised => 'Problems raised fairly';

  @override
  String get standingLostChargebacks => 'Lost chargebacks';

  @override
  String standingOf(int n, int total) {
    return '$n of $total';
  }

  @override
  String get standingNone => 'None';

  @override
  String standingProblemsAllUpheld(int count) {
    return '$count, upheld';
  }

  @override
  String standingProblemsSomeUpheld(int count, int upheld) {
    return '$count, $upheld upheld';
  }

  @override
  String get standingLevels => 'The levels';

  @override
  String get standingLevelMemberRule => ' · when you join';

  @override
  String get standingLevelTrustedRule => ' · 6 months of on-time payments';

  @override
  String get standingLevelLongStandingRule => ' · 12 months, no missed payments';

  @override
  String get standingDropsNote =>
      'Standing only drops for missed payments or a lost chargeback. Leaving a pool the fair way never counts against you.';

  @override
  String get notificationSettingsTitle => 'Notifications';

  @override
  String get notificationSettingsIntro =>
      'We only tell you what matters. Money messages are always on, so you\'re never charged without warning.';

  @override
  String get notificationSettingsMoney => 'Money · always on';

  @override
  String get notificationSettingsBeforeCharged => 'Before you\'re charged';

  @override
  String get notificationSettingsBeforeChargedSub => '3 days before every payment';

  @override
  String get notificationSettingsPaymentTaken => 'Payment taken or failed';

  @override
  String get notificationSettingsOn => 'On';

  @override
  String get notificationSettingsYourPools => 'Your pools';

  @override
  String get notificationSettingsPoolStarted => 'Pool started';

  @override
  String get notificationSettingsPoolStartedSub => 'When the pool you joined reaches 3';

  @override
  String get notificationSettingsSomeoneJoined => 'Someone joined';

  @override
  String get notificationSettingsSomeoneJoinedSub => 'And your price dropped';

  @override
  String get notificationSettingsGrade => 'Vendor grade changed';

  @override
  String get notificationSettingsGradeSub => 'After each inspection';

  @override
  String get notificationSettingsComments => 'New comments in your pools';

  @override
  String get notificationSettingsFeed => 'Resources feed';

  @override
  String get notificationSettingsFreebies => 'Freebies and new vendors';

  @override
  String get notificationSettingsFreebiesSub => 'Weekly round-up';

  @override
  String get notificationSettingsEvents => 'Events near you';

  @override
  String get notificationSettingsSponsored => 'Sponsored offers';

  @override
  String get notificationSettingsSponsoredSub => 'Labelled, never more than one a week';

  @override
  String get notificationSettingsSaveFailed => 'Couldn\'t save that change. Try again.';

  @override
  String get paymentMethodsTitle => 'Payment methods';

  @override
  String paymentMethodsCardLine(String brand, String last4) {
    return '$brand ·· $last4';
  }

  @override
  String get paymentMethodsBrandVisa => 'Visa';

  @override
  String get paymentMethodsBrandMastercard => 'Mastercard';

  @override
  String get paymentMethodsBrandAmex => 'Amex';

  @override
  String get paymentMethodsBrandOther => 'Card';

  @override
  String paymentMethodsExpires(String expiry) {
    return 'Expires $expiry';
  }

  @override
  String paymentMethodsExpiresNotUsed(String expiry) {
    return 'Expires $expiry · not used';
  }

  @override
  String get paymentMethodsDefault => 'Default';

  @override
  String get paymentMethodsUsedFor => 'Used for';

  @override
  String paymentMethodsPoolUse(String product) {
    return '$product pool';
  }

  @override
  String paymentMethodsPledgeUse(String product) {
    return '$product pledge';
  }

  @override
  String paymentMethodsPerMonth(String price) {
    return '$price/month';
  }

  @override
  String get paymentMethodsChargedWhenStarts => 'Charged when it starts';

  @override
  String get paymentMethodsEdit => 'Edit';

  @override
  String paymentMethodsEditLabel(String card) {
    return 'Edit $card';
  }

  @override
  String get paymentMethodsAddCard => 'Add a card';

  @override
  String get paymentMethodsStoredNote =>
      'Card details are stored by our payment provider, never by Poolr, and never shown to vendors or other members.';

  @override
  String get paymentMethodsRemoveNote =>
      'To remove your default card, set another card as default first. A card used by a live pool can\'t be removed until you move that pool to another card.';

  @override
  String get paymentMethodsMakeDefault => 'Make default';

  @override
  String get paymentMethodsRemove => 'Remove card';

  @override
  String get paymentMethodsCardInUse =>
      'A card used by a live pool can\'t be removed until you move that pool to another card.';

  @override
  String get addCardTitle => 'Add a card';

  @override
  String get addCardApplePay => 'Apple Pay';

  @override
  String get addCardGooglePay => 'Google Pay';

  @override
  String get addCardOr => 'or enter card details';

  @override
  String get addCardNumber => 'Card number';

  @override
  String get addCardNumberHint => '1234 5678 9012 3456';

  @override
  String get addCardExpiry => 'Expiry';

  @override
  String get addCardExpiryHint => 'MM / YY';

  @override
  String get addCardCvc => 'Security code';

  @override
  String get addCardCvcHint => '3 digits';

  @override
  String get addCardName => 'Name on card';

  @override
  String get addCardNameHint => 'As it appears on the card';

  @override
  String get addCardPostcode => 'Billing postcode';

  @override
  String get addCardPostcodeHint => 'LS1 4AP';

  @override
  String get addCardDefault => 'Make this my default card';

  @override
  String get addCardDefaultBody => 'New pools will use it. Live pools stay on their card.';

  @override
  String get addCardSave => 'Save card';

  @override
  String get addCardHoldNote => 'We\'ll check the card with a £0 hold. Nothing is charged.';

  @override
  String get addCardFailed => 'We couldn\'t save this card. Check the details and try again.';

  @override
  String get billingTitle => 'Payments and invoices';

  @override
  String billingSpentIn(int year) {
    return 'Spent in $year';
  }

  @override
  String get billingSavedVsFull => 'Saved vs full price';

  @override
  String billingDownloadYear(int year) {
    return 'Download all $year invoices for my accountant';
  }

  @override
  String get billingComingUp => 'Coming up';

  @override
  String get billingPaid => 'Paid';

  @override
  String get billingInvoiceDetails => 'Invoice details';

  @override
  String billingDueOnCard(String date, String card) {
    return '$date · $card';
  }

  @override
  String billingCard(String brand, String last4) {
    return '$brand ·· $last4';
  }

  @override
  String get billingWhenPoolStarts => 'When the pool starts';

  @override
  String billingVatInvoice(String date, String invoice) {
    return '$date · VAT invoice $invoice';
  }

  @override
  String billingFinalPayment(String date) {
    return '$date · final payment';
  }

  @override
  String billingPriceDropped(String date, String price) {
    return '$date · price dropped to $price';
  }

  @override
  String get billingInvoice => 'Invoice';

  @override
  String get billingInvoicesSentTo => 'Invoices sent to';

  @override
  String get billingVatNumber => 'VAT number';

  @override
  String get billingSave => 'Save';

  @override
  String get billingCancel => 'Cancel';

  @override
  String get billingEmailInvalid => 'Enter a valid email address';

  @override
  String get billingChangeFailed => 'That didn\'t save. Try again.';

  @override
  String get resourcesSubtitle => 'Freebies, new products and ideas for your business';

  @override
  String get resourcesFilterForYou => 'For you';

  @override
  String get resourcesFilterFreebies => 'Freebies';

  @override
  String get resourcesFilterNew => 'New on Poolr';

  @override
  String get resourcesFilterGuides => 'Guides';

  @override
  String get resourcesFilterEvents => 'Events';

  @override
  String resourcesCommunityTitle(String place) {
    return 'Your community · $place';
  }

  @override
  String resourcesCommunitySaved(String amount) {
    return '$amount saved this year';
  }

  @override
  String resourcesCommunityByPractices(int count, String amount) {
    return 'by $count practices pooling on Poolr · you saved $amount';
  }

  @override
  String resourcesCommunityByBusinesses(int count, String amount) {
    return 'by $count businesses pooling on Poolr · you saved $amount';
  }

  @override
  String resourcesCommunityYouSaved(String amount) {
    return 'You saved $amount this year';
  }

  @override
  String resourcesTopPool(String name) {
    return 'Top pool: $name';
  }

  @override
  String resourcesFormingNearYou(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pools forming near you',
      one: '1 pool forming near you',
    );
    return '$_temp0';
  }

  @override
  String get resourcesVettedVendor => 'vetted vendor';

  @override
  String get resourcesJustJoined => 'just joined Poolr';

  @override
  String get resourcesKindFreebie => 'Freebie';

  @override
  String get resourcesKindSponsored => 'Sponsored';

  @override
  String get resourcesKindGuide => 'Guide';

  @override
  String resourcesKindGuideRead(int n) {
    return 'Guide · $n min read';
  }

  @override
  String resourcesKindEvent(String when) {
    return 'Event · $when';
  }

  @override
  String get resourcesGetItFree => 'Get it free';

  @override
  String get resourcesSeeVendor => 'See the vendor';

  @override
  String get resourcesReadGuide => 'Read the guide';

  @override
  String get resourcesGoing => 'I\'m going';

  @override
  String get resourcesYouAreGoing => 'You\'re going';

  @override
  String get resourcesEmpty => 'Nothing here yet. Check back soon.';

  @override
  String get resourcesAdvertImage => 'Advert image';

  @override
  String get connectNameInvalid => 'Names can\'t contain web or email addresses.';

  @override
  String get connectVendorOnPoolr => 'This vendor is already on Poolr. Start a normal pool with them instead.';

  @override
  String get connectStartLimit => 'You can start 3 Connect pools a day. Try again tomorrow.';

  @override
  String get connectStartFailed => 'Couldn\'t start the Connect pool. Please try again.';

  @override
  String get inboxCardExpiringTitle => 'Your card expires soon';

  @override
  String get inboxCardExpiringDetail => 'Add a new card so your pools carry on';

  @override
  String get inboxChargeFailedTitle => 'Your payment didn\'t go through';

  @override
  String get inboxChargeFailedDetail => 'Update your card to keep your seat';

  @override
  String get inboxChargeNeedsActionTitle => 'Confirm your payment';

  @override
  String get inboxChargeNeedsActionDetail => 'Your bank needs you to confirm a pool payment';

  @override
  String get inboxSeatRemovedTitle => 'Your seat was removed';

  @override
  String get inboxSeatRemovedDetail => 'We couldn\'t take payment. Open it to see what to do';

  @override
  String get inboxChargeSucceededTitle => 'Payment taken';

  @override
  String get inboxChargeSucceededDetail => 'Your invoice is in Poolr';

  @override
  String get inboxPoolStartedTitle => 'Your pool has started';

  @override
  String get inboxPoolStartedDetail => 'Enough businesses joined. Your deal is now live';

  @override
  String get inboxMemberJoinedTitle => 'Someone joined your pool';

  @override
  String get inboxMemberJoinedDetail => 'See the new price in your pool';

  @override
  String get inboxSeatOfferedTitle => 'A seat is free';

  @override
  String get inboxSeatOfferedDetail => 'A seat opened in a pool you were waiting for';

  @override
  String get inboxPriceDroppedTitle => 'Your pool price dropped';

  @override
  String get inboxPriceRoseTitle => 'Your pool price changed';

  @override
  String get inboxPriceChangedDetail => 'From your next bill';

  @override
  String get inboxCommentTitle => 'New comment in your pool';

  @override
  String get inboxCommentDetail => 'Open the pool to read it';

  @override
  String get inboxReportTitle => 'A new inspection report is out';

  @override
  String get inboxReportDetail => 'See the grade and what inspectors found';

  @override
  String get inboxDisputeRepliedTitle => 'The vendor replied to your problem';

  @override
  String get inboxDisputeRepliedDetail => 'Open your case to see their answer';

  @override
  String get inboxDisputeEscalatedTitle => 'Poolr is looking at your case';

  @override
  String get inboxDisputeEscalatedDetail => 'A reviewer will decide. We\'ll tell you when';

  @override
  String get inboxDisputeDecidedTitle => 'Your case has been decided';

  @override
  String get inboxDisputeDecidedDetail => 'Open your case to see the decision';

  @override
  String get inboxDisputeSettledTitle => 'Your case is settled';

  @override
  String get inboxDisputeSettledDetail => 'Open your case to see the details';

  @override
  String feedbackTitle(String vendor) {
    return 'How is $vendor going?';
  }

  @override
  String feedbackIntro(String vendor) {
    return 'Poolr uses your ratings in $vendor\'s quarterly inspection.';
  }

  @override
  String get feedbackDelivery => 'Did what they promised';

  @override
  String get feedbackValue => 'Value for money';

  @override
  String get feedbackSupport => 'Help when you needed it';

  @override
  String feedbackRatingLabel(int n) {
    return '$n out of 5';
  }

  @override
  String get feedbackCommentLabel => 'Anything to add? (optional)';

  @override
  String feedbackShowToVendor(String vendor) {
    return 'Show my comment to $vendor, with my business type and town';
  }

  @override
  String get feedbackShowToVendorNote => 'Never your name. You can turn this off any time.';

  @override
  String get feedbackSend => 'Send feedback';

  @override
  String get feedbackSaveChanges => 'Save changes';

  @override
  String get feedbackSaved => 'Thanks, your feedback is saved.';

  @override
  String get feedbackNotSaved => 'Couldn\'t save your feedback. Try again.';

  @override
  String feedbackGiveOn(String vendor) {
    return 'Give feedback on $vendor';
  }

  @override
  String get proStartFailed => 'Couldn\'t start Pro. Try again.';

  @override
  String get proStarted => 'You\'re on Pro.';

  @override
  String get proStartPending => 'Payment received. Pro will switch on in a moment.';

  @override
  String get reportProblemProofRefused => 'Attach photos or PDFs up to 10 MB.';

  @override
  String get loadFailedMessage => 'We couldn\'t load your account. Check your connection.';

  @override
  String get loadFailedTryAgain => 'Try again';

  @override
  String get notSetUpMessage => 'This build isn\'t set up. Please update the app.';

  @override
  String get sampleCodeHint => 'Sample app: no email is sent. Type any 6 digits, for example 123456.';
}
