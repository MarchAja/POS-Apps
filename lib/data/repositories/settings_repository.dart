import '../../core/constants/app_constants.dart';
import '../dao/settings_dao.dart';
import '../dao/store_dao.dart';
import '../models/store.dart';

/// Repository untuk profil toko & key-value settings.
class SettingsRepository {
  final SettingsDao _settingsDao;
  final StoreDao _storeDao;

  SettingsRepository({
    required SettingsDao settingsDao,
    required StoreDao storeDao,
  })  : _settingsDao = settingsDao,
        _storeDao = storeDao;

  // ─── Settings (key-value) ───────────────────────────────────────

  Future<String?> get(String key) => _settingsDao.get(key);

  Future<bool> getBool(String key, {bool defaultValue = false}) async {
    final v = await _settingsDao.get(key);
    if (v == null) return defaultValue;
    return v.toLowerCase() == 'true' || v == '1';
  }

  Future<int> getInt(String key, {int defaultValue = 0}) async {
    final v = await _settingsDao.get(key);
    return int.tryParse(v ?? '') ?? defaultValue;
  }

  Future<double> getDouble(String key, {double defaultValue = 0}) async {
    final v = await _settingsDao.get(key);
    return double.tryParse(v ?? '') ?? defaultValue;
  }

  Future<Map<String, String?>> getAll() => _settingsDao.getAll();

  Future<void> set(String key, String? value) => _settingsDao.set(key, value);

  Future<void> setBool(String key, bool value) =>
      _settingsDao.set(key, value ? 'true' : 'false');

  Future<void> setMany(Map<String, String?> values) =>
      _settingsDao.setAll(values);

  // ─── Store profile ──────────────────────────────────────────────

  Future<Store?> getStore() => _storeDao.get();

  Future<bool> hasStore() => _storeDao.exists();

  Future<void> saveStore(Store store) => _storeDao.upsert(store);

  // ─── Convenient getters ─────────────────────────────────────────

  Future<String> getBusinessMode() async {
    final v = await _settingsDao.get('business_mode');
    return v ?? AppConstants.modeRetail;
  }

  Future<bool> isRestoMode() async {
    final mode = await getBusinessMode();
    return mode == AppConstants.modeResto || mode == AppConstants.modeHybrid;
  }

  Future<bool> isFirstRun() async => getBool('first_run', defaultValue: true);

  Future<void> markFirstRunDone() async {
    await _settingsDao.set('first_run', 'false');
  }
}
