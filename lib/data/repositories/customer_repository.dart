import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/utils/id_generator.dart';
import '../dao/customer_dao.dart';
import '../models/customer.dart';

class CustomerRepository {
  final CustomerDao _dao;
  CustomerRepository({required CustomerDao dao}) : _dao = dao;

  Future<List<Customer>> list({String? query, int? limit, int offset = 0}) =>
      _dao.find(query: query, limit: limit, offset: offset);

  Future<Customer?> getById(String id) => _dao.findById(id);

  Future<int> count() => _dao.count();

  Future<Result<Customer>> create({
    required String name,
    String? phone,
  }) async {
    if (name.trim().isEmpty) {
      return const Err(ValidationFailure('Nama tidak boleh kosong'));
    }
    final c = Customer(
      id: IdGenerator.uuid(),
      name: name.trim(),
      phone: phone?.trim().isEmpty == true ? null : phone?.trim(),
      createdAt: DateTime.now(),
    );
    try {
      await _dao.insert(c);
      return Ok(c);
    } catch (e, st) {
      return Err(DatabaseFailure('Gagal simpan pelanggan', cause: e, stack: st));
    }
  }

  Future<Result<Customer>> update(Customer c) async {
    if (c.name.trim().isEmpty) {
      return const Err(ValidationFailure('Nama tidak boleh kosong'));
    }
    try {
      await _dao.update(c);
      return Ok(c);
    } catch (e, st) {
      return Err(DatabaseFailure('Gagal update pelanggan', cause: e, stack: st));
    }
  }

  Future<Result<void>> delete(String id) async {
    try {
      await _dao.delete(id);
      return const Ok(null);
    } catch (e, st) {
      return Err(DatabaseFailure('Gagal hapus pelanggan', cause: e, stack: st));
    }
  }
}
