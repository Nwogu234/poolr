import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where this install's device id lives. `register_device` is called with
/// it after every sign-in, so the backend can tell a new phone (and email
/// the member, C5) from one it has seen before.
abstract interface class InstallIdStore {
  Future<String?> read();

  Future<void> write(String id);
}

/// The id in the keychain / keystore (web: the plugin's browser storage).
/// On iOS it stays on this device, so a restored backup counts as a new
/// device.
class SecureInstallIdStore implements InstallIdStore {
  SecureInstallIdStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
          );

  final FlutterSecureStorage _storage;
  static const _key = 'poolr.install_id';

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String id) => _storage.write(key: _key, value: id);
}

/// In-memory store for tests.
class MemoryInstallIdStore implements InstallIdStore {
  MemoryInstallIdStore([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String id) async => value = id;
}

/// The stored id, or a new random one saved for next time.
Future<String> installId(InstallIdStore store, {Random? random}) async {
  final existing = await store.read();
  if (existing != null && existing.isNotEmpty) return existing;
  final id = randomUuidV4(random ?? Random.secure());
  await store.write(id);
  return id;
}

/// A random (version 4) uuid.
String randomUuidV4(Random random) {
  final b = List<int>.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}
