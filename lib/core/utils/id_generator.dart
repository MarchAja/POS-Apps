import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

/// Generator ID untuk berbagai entity.
class IdGenerator {
  IdGenerator._();

  static const _uuid = Uuid();
  static final _yyyymmdd = DateFormat('yyyyMMdd');

  /// UUID v4 — untuk primary key tabel.
  static String uuid() => _uuid.v4();

  /// Kode transaksi human-readable: `TRX-YYYYMMDD-NNNN`.
  ///
  /// `sequence` adalah nomor urut transaksi pada tanggal tersebut
  /// (caller bertanggung jawab menghitungnya dari DB, biasanya
  /// `count(transactions WHERE date(created_at) = today) + 1`).
  static String transactionCode(DateTime date, int sequence) {
    final datePart = _yyyymmdd.format(date);
    final seqPart = sequence.toString().padLeft(4, '0');
    return 'TRX-$datePart-$seqPart';
  }

  /// Kode pesanan dapur (kitchen order): `KOT-YYYYMMDD-NNNN`.
  static String kitchenOrderCode(DateTime date, int sequence) {
    final datePart = _yyyymmdd.format(date);
    final seqPart = sequence.toString().padLeft(4, '0');
    return 'KOT-$datePart-$seqPart';
  }
}
