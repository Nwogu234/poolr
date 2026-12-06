import 'dart:math';
import 'dart:typed_data';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

/// The private `evidence` bucket: each person uploads only into their own
/// folder (`<user id>/<file>`), images and PDFs only, at most 10 MB, and
/// files are shown only through short-lived signed links.
class EvidenceStorage {
  EvidenceStorage(this._api, {String Function()? unique}) : _unique = unique ?? _randomUnique;

  final PoolrApi _api;
  final String Function() _unique;

  static const bucket = 'evidence';

  /// 10 MB.
  static const maxBytes = 10 * 1024 * 1024;

  /// How long a signed link to a proof file works.
  static const linkLifetime = Duration(minutes: 2);

  /// A storage path the server would accept: `<folder>/<safe name>`.
  static final _storagePath = RegExp(r'^[A-Za-z0-9_-]{1,64}/[A-Za-z0-9._-]{1,120}$');

  /// The content type of [bytes] when they really are a PDF, JPEG, PNG,
  /// WebP or HEIC file (checked by content, not by the file name). Null for
  /// anything else.
  static String? sniffContentType(Uint8List bytes) {
    bool at(int offset, List<int> sig) {
      if (bytes.length < offset + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (bytes[offset + i] != sig[i]) return false;
      }
      return true;
    }

    if (at(0, '%PDF-'.codeUnits)) return 'application/pdf';
    if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return 'image/png';
    if (at(0, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)) return 'image/webp';
    if (at(4, 'ftyp'.codeUnits)) {
      for (final brand in const ['heic', 'heix', 'heim', 'heis', 'hevc', 'hevx', 'mif1', 'msf1']) {
        if (at(8, brand.codeUnits)) return 'image/heic';
      }
    }
    return null;
  }

  /// Checks [bytes] and uploads them to `<userId>/<unique>-<safe name>`.
  /// Returns the path. Throws [EvidenceRejected] before any upload when the
  /// file is too big or not an image or PDF.
  Future<String> upload({required String userId, required String fileName, required Uint8List bytes}) async {
    if (bytes.length > maxBytes) throw const EvidenceRejected(EvidenceRejected.tooLarge);
    final contentType = sniffContentType(bytes);
    if (contentType == null) throw const EvidenceRejected(EvidenceRejected.wrongType);
    final path = EvidencePaths.forUpload(userId, fileName, unique: _unique());
    if (!EvidencePaths.isOwn(userId, path)) throw const EvidenceRejected(EvidenceRejected.badPath);
    await _api.upload(bucket, path, bytes, contentType: contentType);
    return path;
  }

  /// A short-lived link to view a proof file on a case (the member's own or
  /// the vendor's). Refuses anything that isn't a plain `<folder>/<file>`.
  Future<String> signedUrl(String path) {
    if (!_storagePath.hasMatch(path) || path.contains('..')) {
      throw const EvidenceRejected(EvidenceRejected.badPath);
    }
    return _api.signedUrl(bucket, path, expiresIn: linkLifetime);
  }

  static String _randomUnique() {
    final r = Random.secure();
    return List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
  }
}

/// A proof file refused on the phone, before upload. [code] says why.
class EvidenceRejected implements Exception {
  const EvidenceRejected(this.code);

  final String code;

  static const tooLarge = 'FILE_TOO_LARGE';
  static const wrongType = 'FILE_TYPE_NOT_ALLOWED';
  static const badPath = 'INVALID_INPUT';

  @override
  String toString() => 'EvidenceRejected($code)';
}
