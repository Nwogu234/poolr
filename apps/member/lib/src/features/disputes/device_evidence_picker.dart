import 'package:file_picker/file_picker.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/problems/evidence_storage.dart';
import 'report_problem_providers.dart';

/// File extensions a proof file may have: images and PDFs only.
const evidenceExtensions = ['jpg', 'jpeg', 'png', 'webp', 'heic', 'pdf'];

/// Why a picked file can't be attached, before reading it: an
/// [EvidenceRejected] code, or null if it may be read. [size] is in bytes;
/// null when the picker doesn't know it yet (checked again after reading).
///
/// This only screens on the phone; [EvidenceStorage] still checks the type
/// from the file's content before uploading, and the server checks again.
String? evidenceFileProblem(String name, int? size) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  if (!evidenceExtensions.contains(ext)) return EvidenceRejected.wrongType;
  if (size != null && size > EvidenceStorage.maxBytes) return EvidenceRejected.tooLarge;
  return null;
}

/// The phone's own file and photo picker (file_picker). Only reads the files
/// the member picks, never uploads (that is [EvidenceStorage]'s job, into
/// their own folder). Refuses anything but images and PDFs, and anything
/// over 10 MB before reading its bytes where the size is known.
class DeviceEvidencePicker implements EvidencePicker {
  const DeviceEvidencePicker();

  /// Throws [ReportProblemException] with an [EvidenceRejected] code when
  /// any picked file is refused; nothing is attached then.
  @override
  Future<List<EvidenceFile>> pick() async {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: evidenceExtensions);
    final files = <EvidenceFile>[];
    for (final f in picked) {
      final size = f.lengthSync() ?? await f.length();
      final problem = evidenceFileProblem(f.name, size);
      if (problem != null) throw ReportProblemException(problem);
      final bytes = await f.readAsBytes();
      final after = evidenceFileProblem(f.name, bytes.length);
      if (after != null) throw ReportProblemException(after);
      files.add(EvidenceFile(name: f.name, bytes: bytes));
    }
    return files;
  }
}
