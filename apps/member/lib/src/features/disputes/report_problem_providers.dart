import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/problems/supabase_report_problem_repository.dart';
import '../../providers.dart';

/// Where "Report a problem" reads and writes. Mock until Supabase lands.
final reportProblemRepositoryProvider = Provider<ReportProblemRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseReportProblemRepository(
          ref.watch(poolrApiProvider),
          businessId: () => signedInBusinessId(ref),
          now: ref.watch(clockProvider),
        )
      : MockReportProblemRepository(now: ref.watch(clockProvider)),
);

/// The member's seats they can report on.
final reportablePoolsProvider = FutureProvider.autoDispose<List<ReportablePool>>(
  (ref) => ref.watch(reportProblemRepositoryProvider).reportablePools(),
);

/// Picks screenshots or emails to attach as proof.
abstract interface class EvidencePicker {
  /// The files the member chose; empty if they cancelled.
  Future<List<EvidenceFile>> pick();
}

/// Stands in for the phone's photo and file picker until one is added
/// (image_picker / file_picker). It never reads the phone's files.
class SampleEvidencePicker implements EvidencePicker {
  const SampleEvidencePicker();

  @override
  Future<List<EvidenceFile>> pick() async => [EvidenceFile(name: 'Shieldbox email.png', bytes: Uint8List(0))];
}

// TODO(member): swap for the device picker once a picker package is added.
final evidencePickerProvider = Provider<EvidencePicker>((ref) => const SampleEvidencePicker());
