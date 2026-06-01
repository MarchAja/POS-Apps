import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/utils/id_generator.dart';
import '../dao/product_dao.dart';
import '../models/product.dart';

class ProductRepository {
  final ProductDao _dao;
  ProductRepository({required ProductDao dao}) : _dao = dao;

  Future<List<Product>> list({
    String? query,
    String? categoryId,
    bool isActive = true,
    bool? lowStock,
    int? limit,
    int offset = 0,
  }) =>
      _dao.find(
        query: query,
        categoryId: categoryId,
        isActive: isActive,
        lowStock: lowStock,
        limit: limit,
        offset: offset,
      );

  Future<Product?> getById(String id) => _dao.findById(id);

  Future<Product?> getByBarcode(String barcode) => _dao.findByBarcode(barcode);

  Future<int> count({bool? isActive}) => _dao.count(isActive: isActive);

  Future<Result<Product>> create({
    required String name,
    String? categoryId,
    String? barcode,
    int price = 0,
    int cost = 0,
    double stock = 0,
    bool trackStock = true,
    double minStock = 0,
    String? imagePath,
  }) async {
    final validate = _validate(name: name, price: price);
    if (validate != null) return Err(validate);

    final now = DateTime.now();
    final p = Product(
      id: IdGenerator.uuid(),
      name: name.trim(),
      categoryId: categoryId,
      barcode: barcode?.trim().isEmpty == true ? null : barcode?.trim(),
      price: price,
      cost: cost,
      stock: stock,
      trackStock: trackStock,
      minStock: minStock,
      imagePath: imagePath,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _dao.insert(p);
      return Ok(p);
    } catch (e, st) {
      return Err(DatabaseFailure('Gagal simpan produk', cause: e, stack: st));
    }
  }

  Future<Result<Product>> update(Product p) async {
    final validate = _validate(name: p.name, price: p.price);
    if (validate != null) return Err(validate);

    final updated = p.copyWith(updatedAt: DateTime.now());
    try {
      await _dao.update(updated);
      return Ok(updated);
    } catch (e, st) {
      return Err(DatabaseFailure('Gagal update produk', cause: e, stack: st));
    }
  }

  Future<Result<void>> softDelete(String id) async {
    try {
      await _dao.softDelete(id);
      return const Ok(null);
    } catch (e, st) {
      return Err(DatabaseFailure('Gagal hapus produk', cause: e, stack: st));
    }
  }

  ValidationFailure? _validate({required String name, required int price}) {
    if (name.trim().isEmpty) {
      return const ValidationFailure('Nama produk tidak boleh kosong');
    }
    if (price < 0) {
      return const ValidationFailure('Harga tidak boleh negatif');
    }
    return null;
  }
}
