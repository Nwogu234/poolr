import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/common/speech.dart';
import 'package:poolr_member/src/features/disputes/report_problem_providers.dart';
import 'package:poolr_member/src/providers.dart';

import 'helpers.dart';

class _FakeSpeech implements SpeechService {
  void Function(String, bool)? _onWords;

  void say(String words, {bool done = false}) => _onWords?.call(words, done);

  @override
  Future<bool> start({required void Function(String words, bool done) onWords}) async {
    _onWords = onWords;
    return true;
  }

  @override
  Future<void> stop() async {}
}

class _FakePicker implements EvidencePicker {
  _FakePicker(this.names);

  final List<String> names;

  @override
  Future<List<EvidenceFile>> pick() async => [for (final n in names) EvidenceFile(name: n, bytes: Uint8List(0))];
}

const _location = '/pools/p_shieldbox_2/problem';

Finder _send(String vendor) => find.text('Send to $vendor and Poolr');

bool _sendEnabled(WidgetTester tester) =>
    tester.widget<InkWell>(find.ancestor(of: _send('Shieldbox'), matching: find.byType(InkWell)).first).onTap != null;

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _fillIn(WidgetTester tester, {String details = ReportProblemSamples.details}) async {
  await _tap(tester, find.text('Not as described'));
  await tester.enterText(find.byType(TextField), details);
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('Give me what was promised'));
}

void main() {
  testWidgets('report a problem: terms note, proof in my own folder, sent to the vendor and Poolr', (tester) async {
    final repo = MockReportProblemRepository(now: () => boardTime);
    final app = await pumpMemberApp(
      tester,
      user: aisha,
      location: _location,
      overrides: [reportProblemRepositoryProvider.overrideWithValue(repo)],
    );
    expect(find.text('Shieldbox'), findsOneWidget);
    expect(find.text('£24/month · live since August'), findsOneWidget);
    expect(find.text('Shieldbox has 2 working days to reply. Their payment is held meanwhile.'), findsOneWidget);
    expect(_sendEnabled(tester), isFalse);

    await _fillIn(tester);
    expect(find.text(ReportProblemSamples.shieldboxTermsNote), findsOneWidget);
    await _tap(tester, find.text('Add screenshots or emails'));
    expect(find.text('Shieldbox email.png'), findsOneWidget);
    expect(_sendEnabled(tester), isTrue);

    await tester.tap(_send('Shieldbox'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/account/disputes');
    expect(find.text('Sent to Shieldbox and Poolr. Your case number is 1042.'), findsOneWidget);
    final sent = repo.reports.single;
    expect(sent.seatId, 's_shieldbox');
    expect(sent.category, ProblemCategory.notAsDescribed);
    expect(sent.fix, ProblemFix.giveWhatPromised);
    expect(sent.details, ReportProblemSamples.details);
    expect(sent.paths, hasLength(1));
    expect(sent.paths.single, startsWith('u_aisha/'));
  });

  testWidgets('evidence names cannot leave my own folder', (tester) async {
    final repo = MockReportProblemRepository(now: () => boardTime);
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _location,
      overrides: [
        reportProblemRepositoryProvider.overrideWithValue(repo),
        evidencePickerProvider.overrideWithValue(_FakePicker(['../../u_other/evil.png', 'receipt (1).pdf'])),
      ],
    );
    await _fillIn(tester);
    await _tap(tester, find.text('Add screenshots or emails'));
    await _tap(tester, find.byTooltip('Remove receipt (1).pdf'));
    expect(find.text('receipt (1).pdf'), findsNothing);
    await tester.tap(_send('Shieldbox'));
    await tester.pumpAndSettle();
    final path = repo.reports.single.paths.single;
    expect(EvidencePaths.isOwn('u_aisha', path), isTrue, reason: path);
    expect(path, isNot(contains('..')));
  });

  testWidgets('card or bank details are refused with the safety message', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: _location);
    await _fillIn(tester, details: 'They charged my card 4242 4242 4242 4242 twice.');
    await tester.tap(_send('Shieldbox'));
    await tester.pumpAndSettle();
    expect(find.text("For your safety, comments can't include card or bank details."), findsOneWidget);
    expect(app.router.state.uri.path, _location);
  });

  testWidgets('one open problem per pool', (tester) async {
    final repo = MockReportProblemRepository(now: () => boardTime);
    await repo.report(
      seatId: 's_shieldbox',
      category: ProblemCategory.poorSupport,
      details: 'No reply for a week.',
      wantedFix: ProblemFix.refundThisMonth,
    );
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _location,
      overrides: [reportProblemRepositoryProvider.overrideWithValue(repo)],
    );
    await _fillIn(tester);
    await tester.tap(_send('Shieldbox'));
    await tester.pumpAndSettle();
    expect(find.text("There's already an open problem for this pool."), findsOneWidget);
  });

  testWidgets('change pool and speak instead of typing', (tester) async {
    final speech = _FakeSpeech();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _location,
      overrides: [speechServiceProvider.overrideWithValue(speech)],
    );
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clearcall').last);
    await tester.pumpAndSettle();
    expect(find.text('Send to Clearcall and Poolr'), findsOneWidget);

    await tester.tap(find.byTooltip('Speak instead'));
    await tester.pump();
    speech.say('Calls keep dropping', done: true);
    await tester.pumpAndSettle();
    expect(find.text('Calls keep dropping'), findsOneWidget);
  });

  testWidgets('a pool I cannot report on says so', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_brightdesk_1/problem');
    expect(
      find.text("You can report a problem on a pool you're in, or one you left in the last 90 days."),
      findsOneWidget,
    );
  });
}
