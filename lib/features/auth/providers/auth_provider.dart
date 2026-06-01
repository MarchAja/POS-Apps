import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../data/models/user.dart';

/// State user yang sedang login.
///
/// `null` = belum login. UI auth-redirect membaca provider ini.
class AuthNotifier extends Notifier<User?> {
  @override
  User? build() => null;

  Future<Result<User>> login(String pin) async {
    final repo = ref.read(authRepositoryProvider);
    final result = await repo.loginByPin(pin);
    if (result is Ok<User>) {
      state = result.value;
    }
    return result;
  }

  Future<Result<User>> loginWithName({
    required String name,
    required String pin,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final result = await repo.login(name: name, pin: pin);
    if (result is Ok<User>) {
      state = result.value;
    }
    return result;
  }

  void logout() {
    state = null;
  }
}

final currentUserProvider = NotifierProvider<AuthNotifier, User?>(
  AuthNotifier.new,
);

/// Apakah user yang login adalah admin.
final isAdminProvider = Provider<bool>(
  (ref) => ref.watch(currentUserProvider)?.isAdmin ?? false,
);

/// Apakah ada user yang sedang login.
final isLoggedInProvider = Provider<bool>(
  (ref) => ref.watch(currentUserProvider) != null,
);

/// Proteksi brute-force login PIN: kunci sementara setelah beberapa gagal.
class LoginLockout extends Notifier<int> {
  int _fails = 0;
  DateTime? _until;

  @override
  int build() => 0;

  /// Sisa durasi lockout, atau `null` jika tidak terkunci.
  Duration? get remaining {
    final u = _until;
    if (u == null) return null;
    final d = u.difference(DateTime.now());
    return d.isNegative ? null : d;
  }

  void recordFailure() {
    _fails++;
    if (_fails >= 5) {
      // 30s, 60s, 120s, ... maksimum 15 menit.
      final secs = (30 * (1 << (_fails - 5))).clamp(30, 900);
      _until = DateTime.now().add(Duration(seconds: secs));
    }
    state++;
  }

  void reset() {
    _fails = 0;
    _until = null;
    state++;
  }
}

final loginLockoutProvider =
    NotifierProvider<LoginLockout, int>(LoginLockout.new);
