import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../pos/pos_models.dart' show algeriaDayKey;
import 'owner_models.dart';

/// Owner mode data: unlocks with the owner PIN, then keeps the workers and
/// the chosen day live, and loads month / year figures on demand.
class OwnerController extends ChangeNotifier {
  OwnerController(
    this.uid, {
    FirebaseFirestore? db,
    FirebaseFunctions? functions,
  }) : _db = db ?? FirebaseFirestore.instance,
       _functions =
           functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  final String uid;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String, dynamic>> get _books =>
      _db.collection('ownerBooks').doc(uid);

  // ─── PIN and session ───

  DateTime? _unlockedUntil;
  Timer? _expiry;
  bool get unlocked =>
      _unlockedUntil != null && DateTime.now().isBefore(_unlockedUntil!);

  /// Wrong PINs typed since the owner last opened owner mode (someone may
  /// have tried to get in), shown once after unlocking.
  int wrongTriesWarning = 0;
  DateTime? lastOpenedAt;

  void dismissWarning() {
    wrongTriesWarning = 0;
    notifyListeners();
  }

  Future<void> createPin(String pin, {String? currentPin}) async {
    await _functions.httpsCallable('setOwnerPin').call({
      'pin': pin,
      if (currentPin != null) 'currentPin': currentPin,
    });
  }

  /// Checks the PIN on the server; returns null on success, else the reason.
  Future<String?> unlock(String pin) async {
    try {
      final result = await _functions.httpsCallable('openOwnerSession').call({
        'pin': pin,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      _unlockedUntil = DateTime.fromMillisecondsSinceEpoch(
        (data['expiresAt'] as num).toInt(),
      );
      wrongTriesWarning = (data['wrongTries'] as num?)?.toInt() ?? 0;
      final last = data['lastOpenedAt'] as num?;
      lastOpenedAt =
          last == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(last.toInt());
      // Back to the PIN screen when the session ends on the server.
      _expiry?.cancel();
      _expiry = Timer(_unlockedUntil!.difference(DateTime.now()), () {
        _stop();
        _unlockedUntil = null;
        notifyListeners();
      });
      _start();
      notifyListeners();
      return null;
    } on FirebaseFunctionsException catch (e) {
      return e.message ?? e.code;
    } catch (e) {
      return '$e';
    }
  }

  Future<void> lock() async {
    _stop();
    _expiry?.cancel();
    _unlockedUntil = null;
    notifyListeners();
    try {
      await _functions.httpsCallable('closeOwnerSession').call();
    } catch (_) {}
  }

  // ─── Live data ───

  String _dayKey = algeriaDayKey(DateTime.now());
  String get dayKey => _dayKey;

  List<OwnerWorker> workers = [];
  List<OwnerEntry> dayEntries = [];
  DayBook dayBook = DayBook(dayKey: algeriaDayKey(DateTime.now()));
  double counterSales = 0;
  double snakoSales = 0;
  ({double gold, int zakatMonth, int zakatDay}) settings = (
    gold: 0,
    zakatMonth: 9,
    zakatDay: 1,
  );
  String? error;

  /// Credit purchases and supplier payments (all days).
  List<OwnerEntry> debtEntries = [];
  Map<String, double> get supplierDebts => supplierBalances(debtEntries);
  double get totalDebts => supplierDebts.values.fold(0.0, (a, b) => a + b);

  List<StockItem> stock = [];
  double get stockValue => stock.fold(0.0, (t, s) => t + s.value);

  final List<StreamSubscription<dynamic>> _subs = [];
  final List<StreamSubscription<dynamic>> _daySubs = [];

  void _start() {
    _stop();
    _subs.add(
      _books.collection('workers').snapshots().listen((s) {
        workers =
            s.docs.map((d) => OwnerWorker.fromMap(d.id, d.data())).toList()
              ..sort((a, b) => a.name.compareTo(b.name));
        notifyListeners();
      }, onError: _onError),
    );
    _subs.add(
      _books.collection('settings').doc('main').snapshots().listen((d) {
        final m = d.data() ?? {};
        settings = (
          gold: (m['goldPrice'] as num?)?.toDouble() ?? 0,
          zakatMonth: (m['zakatMonth'] as num?)?.toInt() ?? 9,
          zakatDay: (m['zakatDay'] as num?)?.toInt() ?? 1,
        );
        notifyListeners();
      }, onError: _onError),
    );
    _subs.add(
      _books
          .collection('entries')
          .where('debt', isEqualTo: true)
          .snapshots()
          .listen((s) {
            debtEntries =
                s.docs.map((d) => OwnerEntry.fromMap(d.id, d.data())).toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            notifyListeners();
          }, onError: _onError),
    );
    _subs.add(
      _books.collection('stock').snapshots().listen((s) {
        stock =
            s.docs.map((d) => StockItem.fromMap(d.id, d.data())).toList()
              ..sort((a, b) => a.name.compareTo(b.name));
        notifyListeners();
      }, onError: _onError),
    );
    _watchDay();
  }

  void _onError(Object e) {
    error = '$e';
    notifyListeners();
  }

  void _stop() {
    for (final s in [..._subs, ..._daySubs]) {
      s.cancel();
    }
    _subs.clear();
    _daySubs.clear();
  }

  void setDay(String dayKey) {
    _dayKey = dayKey;
    _watchDay();
    notifyListeners();
  }

  /// The day starts at midnight Algeria time (UTC+1).
  static ({DateTime start, DateTime end}) dayRange(String dayKey) {
    final p = dayKey.split('-').map(int.parse).toList();
    final start = DateTime.utc(
      p[0],
      p[1],
      p[2],
    ).subtract(const Duration(hours: 1));
    return (start: start, end: start.add(const Duration(days: 1)));
  }

  void _watchDay() {
    for (final s in _daySubs) {
      s.cancel();
    }
    _daySubs.clear();
    final key = _dayKey;
    _daySubs.add(
      _books
          .collection('entries')
          .where('dayKey', isEqualTo: key)
          .snapshots()
          .listen((s) {
            dayEntries =
                s.docs.map((d) => OwnerEntry.fromMap(d.id, d.data())).toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            notifyListeners();
          }, onError: _onError),
    );
    _daySubs.add(
      _books.collection('days').doc(key).snapshots().listen((d) {
        dayBook = DayBook.fromMap(key, d.data());
        notifyListeners();
      }, onError: _onError),
    );
    _daySubs.add(
      _db
          .collection('posOrders')
          .where('restaurantId', isEqualTo: uid)
          .where('dayKey', isEqualTo: key)
          .snapshots()
          .listen((s) {
            counterSales = _counterCash(s.docs.map((d) => d.data()));
            notifyListeners();
          }, onError: _onError),
    );
    final range = dayRange(key);
    _daySubs.add(
      _db
          .collection('orders')
          .where('restaurantId', isEqualTo: uid)
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(range.start),
          )
          .where('createdAt', isLessThan: Timestamp.fromDate(range.end))
          .orderBy('createdAt', descending: true)
          .snapshots()
          .listen((s) {
            snakoSales = _snakoFood(s.docs.map((d) => d.data()));
            notifyListeners();
          }, onError: _onError),
    );
  }

  /// Cash taken at the counter (what customers paid; cancelled orders out).
  static double _counterCash(Iterable<Map<String, dynamic>> orders) => orders
      .where((o) => o['status'] != 'cancelled')
      .fold(0.0, (t, o) => t + ((o['paid'] as num?)?.toDouble() ?? 0));

  /// The food value of delivered Snako orders.
  static double _snakoFood(Iterable<Map<String, dynamic>> orders) => orders
      .where((o) => '${o['status']}'.toLowerCase() == 'delivered')
      .fold(0.0, (t, o) => t + ((o['subtotal'] as num?)?.toDouble() ?? 0));

  DaySummary get today => summarizeDay(
    dayKey: _dayKey,
    counterSales: counterSales,
    snakoSales: snakoSales,
    entries: dayEntries,
    workers: workers,
    book: dayBook,
  );

  // ─── Writes ───

  /// Adds an entry, or replaces [editing] (same day, same id). Purchases
  /// with a quantity also move the stock of that item.
  Future<void> saveEntry({
    OwnerEntry? editing,
    required EntryKind kind,
    required String category,
    required double amount,
    String label = '',
    double qty = 0,
    String unit = '',
    bool onCredit = false,
    String supplier = '',
  }) async {
    final ref =
        editing == null
            ? _books.collection('entries').doc()
            : _books.collection('entries').doc(editing.id);
    final entry = OwnerEntry(
      id: ref.id,
      dayKey: editing?.dayKey ?? _dayKey,
      kind: kind,
      category: category,
      label: label,
      qty: qty,
      unit: unit,
      amount: amount,
      createdAt: editing?.createdAt ?? DateTime.now(),
      onCredit: kind == EntryKind.purchase && onCredit,
      supplier: supplier.trim(),
    );
    final batch = _db.batch()..set(ref, entry.toMap());
    if (editing != null) _moveStock(batch, editing, -1);
    _moveStock(batch, entry, 1);
    await batch.commit();
  }

  Future<void> deleteEntry(OwnerEntry entry) async {
    final batch =
        _db.batch()..delete(_books.collection('entries').doc(entry.id));
    _moveStock(batch, entry, -1);
    await batch.commit();
  }

  void _moveStock(WriteBatch batch, OwnerEntry e, int sign) {
    if (e.kind != EntryKind.purchase || e.qty <= 0) return;
    batch.set(_books.collection('stock').doc(e.category), {
      'qty': FieldValue.increment(sign * e.qty),
      'unit': e.unit,
      if (sign > 0) 'unitCost': e.amount / e.qty,
    }, SetOptions(merge: true));
  }

  /// The owner counted what is left of an item.
  Future<void> countStock(String item, double qty, String unit) =>
      _books.collection('stock').doc(item).set({
        'qty': qty,
        'unit': unit,
        'countedOn': algeriaDayKey(DateTime.now()),
      }, SetOptions(merge: true));

  /// Pays a supplier (all or part of what is owed), on the chosen day.
  Future<void> payDebt(String supplier, double amount) => saveEntry(
    kind: EntryKind.debtPayment,
    category: 'Supplier payment',
    amount: amount,
    supplier: supplier,
  );

  Future<void> setCashCounted(double? amount) =>
      _books.collection('days').doc(_dayKey).set({
        'cashCounted': amount ?? FieldValue.delete(),
      }, SetOptions(merge: true));

  /// Pay handed to a worker who is paid weekly or monthly.
  Future<void> setWorkerPayment(String workerId, double amount) =>
      _books.collection('days').doc(_dayKey).set({
        'payments': {workerId: amount},
      }, SetOptions(merge: true));

  /// Each worker's pay for the month of the chosen day, up to that day.
  Future<Map<String, WorkerBalance>> loadWorkerMonth() async {
    final p = _dayKey.split('-').map(int.parse).toList();
    final keys = dayKeysBetween(
      DateTime(p[0], p[1], 1),
      DateTime(p[0], p[1], p[2]),
    );
    final snap =
        await _books
            .collection('days')
            .where(FieldPath.documentId, isGreaterThanOrEqualTo: keys.first)
            .where(FieldPath.documentId, isLessThanOrEqualTo: keys.last)
            .get();
    final books = {
      for (final d in snap.docs) d.id: DayBook.fromMap(d.id, d.data()),
    };
    books[_dayKey] = dayBook; // the live one, with the latest changes
    return {for (final w in workers) w.id: workerBalance(w, keys, books)};
  }

  Future<void> saveWorker({
    String? id,
    required String name,
    required double dailyPay,
    bool paidDaily = true,
  }) {
    final data = {
      'name': name.trim(),
      'dailyPay': dailyPay,
      'active': true,
      'paidDaily': paidDaily,
    };
    return id == null
        ? _books.collection('workers').add({
          ...data,
          'startedOn': algeriaDayKey(DateTime.now()),
        })
        : _books
            .collection('workers')
            .doc(id)
            .set(data, SetOptions(merge: true));
  }

  /// Removed workers stay in the books (past pay) but are no longer paid.
  Future<void> removeWorker(String id) => _books
      .collection('workers')
      .doc(id)
      .update({'active': false, 'removedOn': algeriaDayKey(DateTime.now())});

  Future<void> setAttendance(String workerId, Attendance attendance) =>
      _books.collection('days').doc(_dayKey).set({
        'attendance': {workerId: attendance.name},
      }, SetOptions(merge: true));

  Future<void> setAdvance(String workerId, double amount) =>
      _books.collection('days').doc(_dayKey).set({
        'advances': {workerId: amount},
      }, SetOptions(merge: true));

  Future<void> saveSettings({double? gold, int? zakatMonth, int? zakatDay}) =>
      _books.collection('settings').doc('main').set({
        if (gold != null) 'goldPrice': gold,
        if (zakatMonth != null) 'zakatMonth': zakatMonth,
        if (zakatDay != null) 'zakatDay': zakatDay,
      }, SetOptions(merge: true));

  Future<Map<String, dynamic>?> zakatRecord(int hijriYear) async =>
      (await _books.collection('zakat').doc('$hijriYear').get()).data();

  Future<void> saveZakat(int hijriYear, Map<String, dynamic> figures) => _books
      .collection('zakat')
      .doc('$hijriYear')
      .set({...figures, 'savedAt': FieldValue.serverTimestamp()});

  // ─── Reports ───

  /// Every day from [start] to [end] with its money, read once.
  Future<PeriodReport> loadPeriod(DateTime start, DateTime end) async {
    final keys = dayKeysBetween(start, end);
    final first = keys.first, last = keys.last;
    final results = await Future.wait([
      _books
          .collection('entries')
          .where('dayKey', isGreaterThanOrEqualTo: first)
          .where('dayKey', isLessThanOrEqualTo: last)
          .get(),
      _books
          .collection('days')
          .where(FieldPath.documentId, isGreaterThanOrEqualTo: first)
          .where(FieldPath.documentId, isLessThanOrEqualTo: last)
          .get(),
      _db
          .collection('posOrders')
          .where('restaurantId', isEqualTo: uid)
          .where('dayKey', isGreaterThanOrEqualTo: first)
          .where('dayKey', isLessThanOrEqualTo: last)
          .get(),
      _db
          .collection('orders')
          .where('restaurantId', isEqualTo: uid)
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(dayRange(first).start),
          )
          .where(
            'createdAt',
            isLessThan: Timestamp.fromDate(dayRange(last).end),
          )
          .orderBy('createdAt', descending: true)
          .get(),
    ]);
    final entries =
        results[0].docs.map((d) => OwnerEntry.fromMap(d.id, d.data())).toList();
    final books = {
      for (final d in results[1].docs) d.id: DayBook.fromMap(d.id, d.data()),
    };
    final counter = <String, List<Map<String, dynamic>>>{};
    for (final d in results[2].docs) {
      counter.putIfAbsent('${d.data()['dayKey']}', () => []).add(d.data());
    }
    final snako = <String, List<Map<String, dynamic>>>{};
    for (final d in results[3].docs) {
      final at = d.data()['createdAt'];
      if (at is! Timestamp) continue;
      snako.putIfAbsent(algeriaDayKey(at.toDate()), () => []).add(d.data());
    }
    return PeriodReport([
      for (final key in keys)
        summarizeDay(
          dayKey: key,
          counterSales: _counterCash(counter[key] ?? const []),
          snakoSales: _snakoFood(snako[key] ?? const []),
          entries: entries,
          workers: workers,
          book: books[key],
        ),
    ]);
  }

  /// Leaving owner mode locks it on the server too, so the books cannot be
  /// read from this device (the cashier's too) until the PIN is typed again.
  @override
  void dispose() {
    _stop();
    _expiry?.cancel();
    if (unlocked) {
      unawaited(
        _functions
            .httpsCallable('closeOwnerSession')
            .call()
            .then((_) {}, onError: (_) {}),
      );
    }
    super.dispose();
  }
}
