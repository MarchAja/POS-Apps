import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db/app_database.dart';
import '../../data/dao/category_dao.dart';
import '../../data/dao/customer_dao.dart';
import '../../data/dao/product_dao.dart';
import '../../data/dao/settings_dao.dart';
import '../../data/dao/stock_movement_dao.dart';
import '../../data/dao/store_dao.dart';
import '../../data/dao/transaction_dao.dart';
import '../../data/dao/user_dao.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/customer_repository.dart';
import '../../data/repositories/product_repository.dart';
import '../../data/repositories/report_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/stock_repository.dart';
import '../../data/repositories/transaction_repository.dart';

/// Provider untuk AppDatabase singleton.
///
/// Note: `AppDatabase.instance.init()` HARUS sudah dipanggil di main()
/// sebelum widget tree runs. Provider ini hanya wrapper untuk akses ke
/// instance yang sudah ada.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

// ─── DAOs ──────────────────────────────────────────────────────────────

final settingsDaoProvider = Provider<SettingsDao>(
  (ref) => SettingsDao(ref.watch(appDatabaseProvider).db),
);

final storeDaoProvider = Provider<StoreDao>(
  (ref) => StoreDao(ref.watch(appDatabaseProvider).db),
);

final userDaoProvider = Provider<UserDao>(
  (ref) => UserDao(ref.watch(appDatabaseProvider).db),
);

final categoryDaoProvider = Provider<CategoryDao>(
  (ref) => CategoryDao(ref.watch(appDatabaseProvider).db),
);

final productDaoProvider = Provider<ProductDao>(
  (ref) => ProductDao(ref.watch(appDatabaseProvider).db),
);

final customerDaoProvider = Provider<CustomerDao>(
  (ref) => CustomerDao(ref.watch(appDatabaseProvider).db),
);

final transactionDaoProvider = Provider<TransactionDao>(
  (ref) => TransactionDao(ref.watch(appDatabaseProvider).db),
);

final stockMovementDaoProvider = Provider<StockMovementDao>(
  (ref) => StockMovementDao(ref.watch(appDatabaseProvider).db),
);

// ─── Repositories ──────────────────────────────────────────────────────

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(
    settingsDao: ref.watch(settingsDaoProvider),
    storeDao: ref.watch(storeDaoProvider),
  ),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(userDao: ref.watch(userDaoProvider)),
);

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(dao: ref.watch(categoryDaoProvider)),
);

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => ProductRepository(dao: ref.watch(productDaoProvider)),
);

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => CustomerRepository(dao: ref.watch(customerDaoProvider)),
);

final transactionRepositoryProvider = Provider<TransactionRepository>(
  (ref) => TransactionRepository(
    txDao: ref.watch(transactionDaoProvider),
    appDb: ref.watch(appDatabaseProvider),
  ),
);

final stockRepositoryProvider = Provider<StockRepository>(
  (ref) => StockRepository(
    appDb: ref.watch(appDatabaseProvider),
    moveDao: ref.watch(stockMovementDaoProvider),
  ),
);

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => ReportRepository(appDb: ref.watch(appDatabaseProvider)),
);
