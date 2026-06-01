import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/utils/id_generator.dart';
import '../../core/utils/pin_hasher.dart';
import '../dao/user_dao.dart';
import '../models/user.dart';

class AuthRepository {
  final UserDao _userDao;

  AuthRepository({required UserDao userDao}) : _userDao = userDao;

  /// PIN yang terlalu mudah ditebak (default lama, berulang, atau berurutan).
  static bool isWeakPin(String pin) {
    const blocked = {
      '123456', '654321', '000000', '111111', '123123', '112233',
      '1234', '4321', '0000', '1111', '12345', '54321',
    };
    if (blocked.contains(pin)) return true;
    if (RegExp(r'^(\d)\1*$').hasMatch(pin)) return true; // semua digit sama
    return false;
  }

  /// Cek apakah ada minimal 1 admin aktif di sistem.
  Future<bool> hasAdmin() => _userDao.hasAnyAdmin();

  Future<List<User>> listUsers({bool activeOnly = true}) =>
      _userDao.findAll(activeOnly: activeOnly);

  Future<int> countUsers() => _userDao.count();

  /// Coba login dengan name + PIN.
  ///
  /// Returns user jika berhasil, atau Failure jika gagal.
  Future<Result<User>> login({
    required String name,
    required String pin,
  }) async {
    if (name.trim().isEmpty || pin.isEmpty) {
      return const Err(ValidationFailure('Nama dan PIN wajib diisi'));
    }

    final candidates = await _userDao.findByName(name.trim());
    for (final u in candidates) {
      if (PinHasher.verify(
        pin: pin,
        salt: u.salt,
        expectedHash: u.pinHash,
      )) {
        await _userDao.updateLastLogin(u.id, DateTime.now());
        return Ok(u);
      }
    }
    return const Err(ValidationFailure('Nama atau PIN salah'));
  }

  /// Login dengan PIN saja (bila hanya ada 1 user — UX simpler).
  Future<Result<User>> loginByPin(String pin) async {
    if (pin.isEmpty) {
      return const Err(ValidationFailure('PIN wajib diisi'));
    }
    final users = await _userDao.findAll(activeOnly: true);
    for (final u in users) {
      if (PinHasher.verify(
        pin: pin,
        salt: u.salt,
        expectedHash: u.pinHash,
      )) {
        await _userDao.updateLastLogin(u.id, DateTime.now());
        return Ok(u);
      }
    }
    return const Err(ValidationFailure('PIN salah'));
  }

  /// Buat user baru (admin atau cashier).
  Future<Result<User>> createUser({
    required String name,
    required String pin,
    required UserRole role,
  }) async {
    if (name.trim().isEmpty) {
      return const Err(ValidationFailure('Nama wajib diisi'));
    }
    if (pin.length < 4 || pin.length > 6) {
      return const Err(ValidationFailure('PIN harus 4–6 digit'));
    }
    if (!RegExp(r'^\d+$').hasMatch(pin)) {
      return const Err(ValidationFailure('PIN hanya boleh angka'));
    }
    if (isWeakPin(pin)) {
      return const Err(ValidationFailure('PIN terlalu mudah ditebak'));
    }

    final salt = PinHasher.generateSalt();
    final user = User(
      id: IdGenerator.uuid(),
      name: name.trim(),
      pinHash: PinHasher.hash(pin, salt),
      salt: salt,
      role: role,
      createdAt: DateTime.now(),
    );

    try {
      await _userDao.insert(user);
      return Ok(user);
    } catch (e, st) {
      return Err(DatabaseFailure(
        'Gagal menyimpan user',
        cause: e,
        stack: st,
      ));
    }
  }

  /// Reset PIN user (butuh hak admin di caller).
  Future<Result<User>> resetPin({
    required String userId,
    required String newPin,
  }) async {
    if (newPin.length < 4 || newPin.length > 6) {
      return const Err(ValidationFailure('PIN harus 4–6 digit'));
    }
    if (!RegExp(r'^\d+$').hasMatch(newPin)) {
      return const Err(ValidationFailure('PIN hanya boleh angka'));
    }
    if (isWeakPin(newPin)) {
      return const Err(ValidationFailure('PIN terlalu mudah ditebak'));
    }

    final user = await _userDao.findById(userId);
    if (user == null) {
      return const Err(NotFoundFailure('User tidak ditemukan'));
    }

    final salt = PinHasher.generateSalt();
    final updated = user.copyWith(
      salt: salt,
      pinHash: PinHasher.hash(newPin, salt),
    );
    await _userDao.update(updated);
    return Ok(updated);
  }

  Future<Result<void>> renameUser({
    required String userId,
    required String newName,
  }) async {
    if (newName.trim().isEmpty) {
      return const Err(ValidationFailure('Nama tidak boleh kosong'));
    }
    final user = await _userDao.findById(userId);
    if (user == null) {
      return const Err(NotFoundFailure('User tidak ditemukan'));
    }
    await _userDao.update(user.copyWith(name: newName.trim()));
    return const Ok(null);
  }

  Future<Result<void>> deactivateUser(String userId) async {
    final user = await _userDao.findById(userId);
    if (user == null) {
      return const Err(NotFoundFailure('User tidak ditemukan'));
    }
    await _userDao.deactivate(userId);
    return const Ok(null);
  }
}
