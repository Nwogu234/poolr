import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/problems/evidence_storage.dart';
import 'package:poolr_member/src/features/disputes/device_evidence_picker.dart';
import 'package:poolr_member/src/features/disputes/report_problem_providers.dart';
import 'package:poolr_member/src/providers.dart';

import 'helpers.dart';

const _mb = 1024 * 1024;

/// A picked file whose size is known up front; records reads.
final class _File extends PlatformFile {
  _File(this.name, this.size, {this.knownSize = true});

  @override
  final String name;
  final int size;
  final bool knownSize;
  int reads = 0;

  @override
  Uri get uri => Uri.file('/tmp/$name');

  @override
  Never get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => knownSize ? size : null;

  @override
  Future<int?> length() async => size;

  @override
  Future<Uint8List> readAsBytes() async {
    reads++;
    return Uint8List(size);
  }

  @override
  Stream<Uint8List> readAsByteStream() => Stream.fromFuture(readAsBytes());
}

class _Platform extends FilePickerPlatform {
  _Platform(this.files);

  final List<_File> files;
  FileType? type;
  List<String>? extensions;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    this.type = type;
    extensions = allowedExtensions;
    return files;
  }
}

void main() {
  group('evidenceFileProblem', () {
    test('images and PDFs up to 10 MB pass, any letter case', () {
      for (final name in ['a.jpg', 'b.JPEG', 'c.png', 'd.webp', 'e.HEIC', 'receipt (1).pdf']) {
        expect(evidenceFileProblem(name, 10 * _mb), isNull, reason: name);
      }
      expect(evidenceFileProblem('photo.png', null), isNull);
    });

    test('anything else is the wrong type', () {
      for (final name in ['a.gif', 'b.mov', 'c.html', 'd.svg', 'e.pdf.exe', 'noext', 'png', '.png.zip']) {
        expect(evidenceFileProblem(name, 10), EvidenceRejected.wrongType, reason: name);
      }
    });

    test('over 10 MB is too large', () {
      expect(evidenceFileProblem('big.pdf', 10 * _mb + 1), EvidenceRejected.tooLarge);
      expect(EvidenceStorage.maxBytes, 10 * _mb);
    });
  });

  group('DeviceEvidencePicker', () {
    late FilePickerPlatform before;
    setUp(() => before = FilePickerPlatform.instance);
    tearDown(() => FilePickerPlatform.instance = before);

    test('asks for images and PDFs only and reads the bytes of good files', () async {
      final file = _File('IMG_2041.png', 1200);
      final platform = _Platform([file]);
      FilePickerPlatform.instance = platform;
      final picked = await const DeviceEvidencePicker().pick();
      expect(platform.type, FileType.custom);
      expect(platform.extensions, ['jpg', 'jpeg', 'png', 'webp', 'heic', 'pdf']);
      expect(picked.single.name, 'IMG_2041.png');
      expect(picked.single.bytes, hasLength(1200));
    });

    test('a file over 10 MB is refused before its bytes are read', () async {
      final big = _File('scan.pdf', 11 * _mb);
      FilePickerPlatform.instance = _Platform([big]);
      await expectLater(
        const DeviceEvidencePicker().pick(),
        throwsA(isA<ReportProblemException>().having((e) => e.code, 'code', EvidenceRejected.tooLarge)),
      );
      expect(big.reads, 0);
    });

    test('a file of size unknown up front is measured before reading', () async {
      final big = _File('scan.pdf', 11 * _mb, knownSize: false);
      FilePickerPlatform.instance = _Platform([big]);
      await expectLater(const DeviceEvidencePicker().pick(), throwsA(isA<ReportProblemException>()));
      expect(big.reads, 0);
    });

    test('a wrong type is refused without reading', () async {
      final gif = _File('funny.gif', 10);
      FilePickerPlatform.instance = _Platform([gif]);
      await expectLater(
        const DeviceEvidencePicker().pick(),
        throwsA(isA<ReportProblemException>().having((e) => e.code, 'code', EvidenceRejected.wrongType)),
      );
      expect(gif.reads, 0);
    });

    test('cancelling picks nothing', () async {
      FilePickerPlatform.instance = _Platform([]);
      expect(await const DeviceEvidencePicker().pick(), isEmpty);
    });
  });

  test('the sample picker stays on mock data; the device picker on the backend', () {
    final mock = ProviderContainer(overrides: [useBackendProvider.overrideWithValue(false)]);
    addTearDown(mock.dispose);
    expect(mock.read(evidencePickerProvider), isA<SampleEvidencePicker>());
    final real = ProviderContainer(overrides: [useBackendProvider.overrideWithValue(true)]);
    addTearDown(real.dispose);
    expect(real.read(evidencePickerProvider), isA<DeviceEvidencePicker>());
  });

  testWidgets('report a problem: a refused proof file gets the plain message', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/pools/p_shieldbox_2/problem',
      overrides: [evidencePickerProvider.overrideWithValue(const _RefusingPicker())],
    );
    final add = find.text('Add screenshots or emails');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('Attach photos or PDFs up to 10 MB.'), findsOneWidget);
  });
}

class _RefusingPicker implements EvidencePicker {
  const _RefusingPicker();

  @override
  Future<List<EvidenceFile>> pick() async => throw const ReportProblemException(EvidenceRejected.tooLarge);
}
