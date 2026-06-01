import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/utils/id_generator.dart';
import '../dao/category_dao.dart';
import '../models/category.dart';

class CategoryRepository {
  final CategoryDao _dao;
  CategoryRepository({required CategoryDao dao}) : _dao = dao;

  Future<List<Category>> list() => _dao.findAll();

  Future<Category?> getById(String id) => _dao.findById(id);

  Future<int> count() => _dao.count();

  Future<Result<Category>> create({
    required String name,
    int? color,
    String? icon,
    int sortOrder = 0,
  }) async {
    if (name.trim().isEmpty) {
      return const Err(ValidationFailure('Nama kategori tidak boleh kosong'));
    }
    final cat = Category(
      id: IdGenerator.uuid(),
      name: name.trim(),
      color: color,
      icon: icon,
      sortOrder: sortOrder,
      createdAt: DateTime.now(),
    );
    try {
      await _dao.insert(cat);
      return Ok(cat);
    } catch (e, st) {
      return Err(DatabaseFailure(
        'Gagal menyimpan kategori',
        cause: e,
        stack: st,
      ));
    }
  }

  Future<Result<Category>> update(Category cat) async {
    if (cat.name.trim().isEmpty) {
      return const Err(ValidationFailure('Nama kategori tidak boleh kosong'));
    }
    try {
      await _dao.update(cat);
      return Ok(cat);
    } catch (e, st) {
      return Err(DatabaseFailure(
        'Gagal update kategori',
        cause: e,
        stack: st,
      ));
    }
  }

  Future<Result<void>> delete(String id) async {
    try {
      await _dao.delete(id);
      return const Ok(null);
    } catch (e, st) {
      return Err(DatabaseFailure(
        'Gagal hapus kategori',
        cause: e,
        stack: st,
      ));
    }
  }
}
