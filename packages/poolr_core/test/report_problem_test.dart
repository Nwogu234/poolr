import 'package:poolr_core/poolr_core.dart';
import 'package:test/test.dart';

void main() {
  group('EvidencePaths', () {
    test('keeps uploads in the user\'s own folder', () {
      expect(EvidencePaths.forUpload('u1', 'Shieldbox email.png', unique: '7'), 'u1/7-Shieldbox_email.png');
      expect(EvidencePaths.forUpload('u1', '../../u2/evil.png', unique: '1'), 'u1/1-evil.png');
      expect(EvidencePaths.forUpload('u1', r'C:\a\..\b.pdf', unique: '1'), 'u1/1-b.pdf');
      expect(EvidencePaths.forUpload('u1', '..', unique: '1'), 'u1/1-file');
      final long = EvidencePaths.forUpload('u1', '${'a' * 300}.png', unique: '1');
      expect(EvidencePaths.isOwn('u1', long), isTrue);
    });

    test('isOwn matches the server check', () {
      expect(EvidencePaths.isOwn('u1', 'u1/a.png'), isTrue);
      expect(EvidencePaths.isOwn('u1', 'u2/a.png'), isFalse);
      expect(EvidencePaths.isOwn('u1', 'u1/../u2/a.png'), isFalse);
      expect(EvidencePaths.isOwn('u1', 'u1/sub/a.png'), isFalse);
      expect(EvidencePaths.isOwn('u1', 'u1/a..png'), isFalse);
      expect(EvidencePaths.isOwn('u1', 'dispute/1/a.png'), isFalse);
    });

    test('rejects an unsafe user id', () {
      expect(() => EvidencePaths.forUpload('u1/../u2', 'a.png', unique: '1'), throwsArgumentError);
    });
  });

  test('the mock refuses evidence it did not upload', () async {
    final repo = MockReportProblemRepository();
    expect(
      () => repo.report(
        seatId: 's_shieldbox',
        category: ProblemCategory.notDelivered,
        details: 'Never arrived.',
        wantedFix: ProblemFix.leaveFree,
        evidencePaths: ['u_other/x.png'],
      ),
      throwsA(isA<ReportProblemException>().having((e) => e.code, 'code', 'INVALID_INPUT')),
    );
  });
}
