// Owner mode: the store's books. Pure logic, tested on its own.
//
// Firestore (only readable while the owner session is open):
//   ownerBooks/{uid}/workers/{id}   name, dailyPay, active, paidDaily,
//                                   startedOn, removedOn
//   ownerBooks/{uid}/entries/{id}   dayKey, kind, category, label, qty, unit,
//                                   amount, createdAt, onCredit, supplier,
//                                   debt (credit purchases and debt payments)
//   ownerBooks/{uid}/days/{dayKey}  attendance {workerId: present|half|absent},
//                                   advances {workerId: amount},
//                                   payments {workerId: amount}, cashCounted
//   ownerBooks/{uid}/stock/{item}   qty, unit, unitCost, countedOn
//   ownerBooks/{uid}/settings/main  zakatMonth, zakatDay, goldPrice
//   ownerBooks/{uid}/zakat/{year}   the figures of one Hijri year

import 'package:cloud_firestore/cloud_firestore.dart';

// ─── Hijri calendar (tabular, civil epoch: within a day of Umm al-Qura) ───

const hijriMonthsAr = [
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الثاني',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

const _islamicEpoch = 1948440;

int _gregorianToJdn(int y, int m, int d) {
  final a = (14 - m) ~/ 12;
  final yy = y + 4800 - a;
  final mm = m + 12 * a - 3;
  return d +
      (153 * mm + 2) ~/ 5 +
      365 * yy +
      yy ~/ 4 -
      yy ~/ 100 +
      yy ~/ 400 -
      32045;
}

DateTime _jdnToGregorian(int jdn) {
  final a = jdn + 32044;
  final b = (4 * a + 3) ~/ 146097;
  final c = a - 146097 * b ~/ 4;
  final d = (4 * c + 3) ~/ 1461;
  final e = c - 1461 * d ~/ 4;
  final m = (5 * e + 2) ~/ 153;
  return DateTime(
    100 * b + d - 4800 + m ~/ 10,
    m + 3 - 12 * (m ~/ 10),
    e - (153 * m + 2) ~/ 5 + 1,
  );
}

int _hijriToJdn(int y, int m, int d) =>
    d +
    (29.5 * (m - 1)).ceil() +
    (y - 1) * 354 +
    (3 + 11 * y) ~/ 30 +
    _islamicEpoch -
    1;

class HijriDate {
  final int year;
  final int month;
  final int day;
  const HijriDate(this.year, this.month, this.day);

  factory HijriDate.fromGregorian(DateTime date) {
    final jdn = _gregorianToJdn(date.year, date.month, date.day);
    final year = (30 * (jdn - _islamicEpoch) + 10646) ~/ 10631;
    final month = ((jdn - (29 + _hijriToJdn(year, 1, 1))) / 29.5).ceil() + 1;
    final m = month.clamp(1, 12);
    return HijriDate(year, m, jdn - _hijriToJdn(year, m, 1) + 1);
  }

  DateTime toGregorian() => _jdnToGregorian(_hijriToJdn(year, month, day));

  String get monthNameAr => hijriMonthsAr[month - 1];

  @override
  String toString() => '$day $monthNameAr $year';

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}

/// The Gregorian dates of the zakat year that ends in Hijri [year]: from
/// [month]/[day] of the year before to the day before [month]/[day] of [year].
({DateTime start, DateTime end}) zakatYearRange(int year, int month, int day) {
  final start = HijriDate(year - 1, month, day).toGregorian();
  final end = HijriDate(
    year,
    month,
    day,
  ).toGregorian().subtract(const Duration(days: 1));
  return (start: start, end: end);
}

// ─── Records ───

enum Attendance { present, half, absent }

/// debtPayment: money paid to a supplier for things bought on credit
/// earlier (cash out, but not a new cost).
enum EntryKind { purchase, expense, income, debtPayment }

/// Everyday things a snack or restaurant buys, with their usual unit.
const purchaseCategories = <({String name, String unit})>[
  (name: 'Meat', unit: 'kg'),
  (name: 'Chicken', unit: 'kg'),
  (name: 'Bread', unit: 'piece'),
  (name: 'Oil', unit: 'L'),
  (name: 'Gas', unit: 'bottle'),
  (name: 'Cheese', unit: 'kg'),
  (name: 'Vegetables', unit: 'kg'),
  (name: 'Potatoes', unit: 'kg'),
  (name: 'Drinks', unit: 'piece'),
  (name: 'Sauces', unit: 'piece'),
  (name: 'Packaging', unit: 'piece'),
  (name: 'Other', unit: 'piece'),
];

const expenseCategories = [
  'Rent',
  'Electricity',
  'Water',
  'Repairs',
  'Transport',
  'Other',
];

class OwnerWorker {
  final String id;
  final String name;
  final double dailyPay;
  final bool active;

  /// First day paid ("yyyy-MM-dd") and the day removed: past days keep the
  /// pay of workers who left, and new workers are not paid before they came.
  final String? startedOn;
  final String? removedOn;

  /// Paid in cash at the end of each day; otherwise the pay adds up and the
  /// owner pays it later (end of the week or month).
  final bool paidDaily;
  const OwnerWorker({
    required this.id,
    required this.name,
    required this.dailyPay,
    this.active = true,
    this.startedOn,
    this.removedOn,
    this.paidDaily = true,
  });

  /// Whether this worker is on the payroll on [dayKey].
  bool worksOn(String dayKey) =>
      (startedOn == null || dayKey.compareTo(startedOn!) >= 0) &&
      (active || (removedOn != null && dayKey.compareTo(removedOn!) < 0));

  factory OwnerWorker.fromMap(String id, Map<String, dynamic> m) => OwnerWorker(
    id: id,
    name: m['name'] as String? ?? '',
    dailyPay: (m['dailyPay'] as num?)?.toDouble() ?? 0,
    active: m['active'] as bool? ?? true,
    startedOn: m['startedOn'] as String?,
    removedOn: m['removedOn'] as String?,
    paidDaily: m['paidDaily'] as bool? ?? true,
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'dailyPay': dailyPay,
    'active': active,
    'paidDaily': paidDaily,
  };
}

class OwnerEntry {
  final String id;
  final String dayKey;
  final EntryKind kind;
  final String category;
  final String label;
  final double qty;
  final String unit;
  final double amount;
  final DateTime createdAt;

  /// A purchase not paid yet: it is a cost today, but the cash leaves the
  /// drawer only when the supplier is paid ([EntryKind.debtPayment]).
  final bool onCredit;
  final String supplier;

  const OwnerEntry({
    required this.id,
    required this.dayKey,
    required this.kind,
    required this.category,
    this.label = '',
    this.qty = 0,
    this.unit = '',
    required this.amount,
    required this.createdAt,
    this.onCredit = false,
    this.supplier = '',
  });

  /// Part of what the store owes its suppliers.
  bool get isDebt => onCredit || kind == EntryKind.debtPayment;

  factory OwnerEntry.fromMap(String id, Map<String, dynamic> m) => OwnerEntry(
    id: id,
    dayKey: m['dayKey'] as String? ?? '',
    kind: EntryKind.values.firstWhere(
      (k) => k.name == m['kind'],
      orElse: () => EntryKind.expense,
    ),
    category: m['category'] as String? ?? 'Other',
    label: m['label'] as String? ?? '',
    qty: (m['qty'] as num?)?.toDouble() ?? 0,
    unit: m['unit'] as String? ?? '',
    amount: (m['amount'] as num?)?.toDouble() ?? 0,
    createdAt:
        m['createdAt'] is Timestamp
            ? (m['createdAt'] as Timestamp).toDate()
            : DateTime.now(),
    onCredit: m['onCredit'] as bool? ?? false,
    supplier: m['supplier'] as String? ?? '',
  );

  Map<String, dynamic> toMap() => {
    'dayKey': dayKey,
    'kind': kind.name,
    'category': category,
    'label': label,
    'qty': qty,
    'unit': unit,
    'amount': amount,
    'createdAt': Timestamp.fromDate(createdAt),
    'onCredit': onCredit,
    'supplier': supplier,
    'debt': isDebt,
  };
}

class DayBook {
  final String dayKey;
  final Map<String, Attendance> attendance;
  final Map<String, double> advances;

  /// Pay handed to workers who are not paid daily (it settles what they
  /// earned before: cash out, not a new cost).
  final Map<String, double> payments;

  /// The cash the owner counted in the drawer at the end of the day.
  final double? cashCounted;
  const DayBook({
    required this.dayKey,
    this.attendance = const {},
    this.advances = const {},
    this.payments = const {},
    this.cashCounted,
  });

  factory DayBook.fromMap(String dayKey, Map<String, dynamic>? m) => DayBook(
    dayKey: dayKey,
    attendance: {
      for (final e in ((m?['attendance'] as Map?) ?? {}).entries)
        '${e.key}': Attendance.values.firstWhere(
          (a) => a.name == e.value,
          orElse: () => Attendance.present,
        ),
    },
    advances: _amounts(m?['advances']),
    payments: _amounts(m?['payments']),
    cashCounted: (m?['cashCounted'] as num?)?.toDouble(),
  );

  static Map<String, double> _amounts(Object? raw) => {
    for (final e in ((raw as Map?) ?? {}).entries)
      if (e.value is num && (e.value as num) != 0)
        '${e.key}': (e.value as num).toDouble(),
  };

  /// A worker not marked yet counts as present (the usual day).
  Attendance of(String workerId) => attendance[workerId] ?? Attendance.present;
}

// ─── Money of one day ───

double wageFor(OwnerWorker worker, Attendance attendance) =>
    switch (attendance) {
      Attendance.present => worker.dailyPay,
      Attendance.half => worker.dailyPay / 2,
      Attendance.absent => 0,
    };

class DaySummary {
  final String dayKey;
  final double counterSales;
  final double snakoSales;
  final double otherIncome;
  final double purchases;
  final double expenses;
  final double wages;
  final double advances;
  final Map<String, double> spendByCategory;

  /// Purchases bought on credit (in [purchases], but no cash left).
  final double creditPurchases;

  /// Cash paid to suppliers for earlier credit purchases.
  final double debtPaid;

  /// The part of [wages] paid in cash that day (workers paid daily).
  final double cashWages;

  /// Pay handed to workers paid weekly or monthly.
  final double workerPaid;
  final double? cashCounted;

  const DaySummary({
    required this.dayKey,
    this.counterSales = 0,
    this.snakoSales = 0,
    this.otherIncome = 0,
    this.purchases = 0,
    this.expenses = 0,
    this.wages = 0,
    this.advances = 0,
    this.spendByCategory = const {},
    this.creditPurchases = 0,
    this.debtPaid = 0,
    double? cashWages,
    this.workerPaid = 0,
    this.cashCounted,
  }) : cashWages = cashWages ?? wages;

  double get cashIn => counterSales + snakoSales + otherIncome;
  double get costs => purchases + expenses + wages;
  double get netProfit => cashIn - costs;

  /// Money that really left the drawer that day.
  double get cashOut =>
      purchases -
      creditPurchases +
      expenses +
      cashWages +
      advances +
      workerPaid +
      debtPaid;

  /// What should be left in the drawer. Advances, worker pay and supplier
  /// payments are cash out but not a cost; credit purchases are a cost but
  /// no cash out yet.
  double get cashLeft => cashIn - cashOut;

  /// Counted minus expected: below zero, money is missing from the drawer.
  double? get drawerDifference =>
      cashCounted == null ? null : cashCounted! - cashLeft;
}

/// The day's figures from its records. Workers on the payroll that day are paid, and
/// they count as present unless marked otherwise.
DaySummary summarizeDay({
  required String dayKey,
  double counterSales = 0,
  double snakoSales = 0,
  List<OwnerEntry> entries = const [],
  List<OwnerWorker> workers = const [],
  DayBook? book,
}) {
  final day = book ?? DayBook(dayKey: dayKey);
  final mine = entries.where((e) => e.dayKey == dayKey);
  double sum(EntryKind kind) => mine
      .where((e) => e.kind == kind)
      .fold(0.0, (total, e) => total + e.amount);
  final byCategory = <String, double>{};
  for (final e in mine.where(
    (e) => e.kind == EntryKind.purchase || e.kind == EntryKind.expense,
  )) {
    byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
  }
  final onPayroll = workers.where((w) => w.worksOn(dayKey));
  final wages = onPayroll.fold(
    0.0,
    (total, w) => total + wageFor(w, day.of(w.id)),
  );
  final cashWages = onPayroll
      .where((w) => w.paidDaily)
      .fold(0.0, (total, w) => total + wageFor(w, day.of(w.id)));
  if (wages > 0) byCategory['Workers'] = wages;
  double sumOf(Iterable<double> v) => v.fold(0.0, (a, b) => a + b);
  return DaySummary(
    dayKey: dayKey,
    counterSales: counterSales,
    snakoSales: snakoSales,
    otherIncome: sum(EntryKind.income),
    purchases: sum(EntryKind.purchase),
    expenses: sum(EntryKind.expense),
    wages: wages,
    cashWages: cashWages,
    advances: sumOf(day.advances.values),
    workerPaid: sumOf(day.payments.values),
    creditPurchases: sumOf(
      mine
          .where((e) => e.kind == EntryKind.purchase && e.onCredit)
          .map((e) => e.amount),
    ),
    debtPaid: sum(EntryKind.debtPayment),
    cashCounted: day.cashCounted,
    spendByCategory: byCategory,
  );
}

// ─── Suppliers (credit) ───

/// What the store still owes each supplier: credit purchases minus payments.
/// Suppliers paid off are left out.
Map<String, double> supplierBalances(Iterable<OwnerEntry> entries) {
  final out = <String, double>{};
  for (final e in entries.where((e) => e.isDebt)) {
    final name = e.supplier.trim().isEmpty ? 'Other' : e.supplier.trim();
    final sign = e.kind == EntryKind.debtPayment ? -1 : 1;
    out[name] = (out[name] ?? 0) + sign * e.amount;
  }
  out.removeWhere((_, v) => v.abs() < 0.5);
  final sorted =
      out.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return {for (final e in sorted) e.key: e.value};
}

// ─── Stock ───

/// One item in stock: the last count plus what was bought since.
class StockItem {
  final String name;
  final double qty;
  final String unit;
  final double unitCost;
  final String? countedOn;
  const StockItem({
    required this.name,
    required this.qty,
    this.unit = '',
    this.unitCost = 0,
    this.countedOn,
  });

  double get value => qty > 0 ? qty * unitCost : 0;

  factory StockItem.fromMap(String name, Map<String, dynamic> m) => StockItem(
    name: name,
    qty: (m['qty'] as num?)?.toDouble() ?? 0,
    unit: m['unit'] as String? ?? '',
    unitCost: (m['unitCost'] as num?)?.toDouble() ?? 0,
    countedOn: m['countedOn'] as String?,
  );
}

// ─── Workers over a month ───

/// A worker's pay over some days: earned, advances, pay handed over, and
/// what is still owed to them (below zero: they owe the store).
class WorkerBalance {
  final double daysWorked;
  final double earned;
  final double advances;
  final double paid;
  final bool paidDaily;
  const WorkerBalance({
    this.daysWorked = 0,
    this.earned = 0,
    this.advances = 0,
    this.paid = 0,
    this.paidDaily = true,
  });

  /// Daily-paid workers already got their pay each evening.
  double get owed => (paidDaily ? 0 : earned) - advances - paid;
}

WorkerBalance workerBalance(
  OwnerWorker worker,
  List<String> dayKeys,
  Map<String, DayBook> books,
) {
  var days = 0.0, earned = 0.0, advances = 0.0, paid = 0.0;
  for (final key in dayKeys) {
    final book = books[key] ?? DayBook(dayKey: key);
    advances += book.advances[worker.id] ?? 0;
    paid += book.payments[worker.id] ?? 0;
    if (!worker.worksOn(key)) continue;
    final a = book.of(worker.id);
    earned += wageFor(worker, a);
    days += switch (a) {
      Attendance.present => 1,
      Attendance.half => .5,
      Attendance.absent => 0,
    };
  }
  return WorkerBalance(
    daysWorked: days,
    earned: earned,
    advances: advances,
    paid: paid,
    paidDaily: worker.paidDaily,
  );
}

// ─── Reports ───

class PeriodReport {
  final List<DaySummary> days;
  const PeriodReport(this.days);

  double _sum(double Function(DaySummary d) f) =>
      days.fold(0.0, (total, d) => total + f(d));

  double get cashIn => _sum((d) => d.cashIn);
  double get counterSales => _sum((d) => d.counterSales);
  double get snakoSales => _sum((d) => d.snakoSales);
  double get otherIncome => _sum((d) => d.otherIncome);
  double get purchases => _sum((d) => d.purchases);
  double get expenses => _sum((d) => d.expenses);
  double get wages => _sum((d) => d.wages);
  double get netProfit => _sum((d) => d.netProfit);

  /// Days with any activity.
  List<DaySummary> get activeDays =>
      days.where((d) => d.cashIn != 0 || d.costs != 0).toList();

  DaySummary? get bestDay =>
      activeDays.isEmpty
          ? null
          : activeDays.reduce((a, b) => a.netProfit >= b.netProfit ? a : b);
  DaySummary? get worstDay =>
      activeDays.isEmpty
          ? null
          : activeDays.reduce((a, b) => a.netProfit <= b.netProfit ? a : b);

  Map<String, double> get spendByCategory {
    final out = <String, double>{};
    for (final d in days) {
      d.spendByCategory.forEach((k, v) => out[k] = (out[k] ?? 0) + v);
    }
    final sorted =
        out.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in sorted) e.key: e.value};
  }

  /// Totals grouped by month key "yyyy-MM" (for the yearly report).
  Map<String, PeriodReport> byMonth() {
    final out = <String, List<DaySummary>>{};
    for (final d in days) {
      out.putIfAbsent(d.dayKey.substring(0, 7), () => []).add(d);
    }
    return {for (final e in out.entries) e.key: PeriodReport(e.value)};
  }
}

/// "yyyy-MM-dd" for every day from [start] to [end] (inclusive).
List<String> dayKeysBetween(DateTime start, DateTime end) {
  final out = <String>[];
  var d = DateTime(start.year, start.month, start.day);
  final last = DateTime(end.year, end.month, end.day);
  while (!d.isAfter(last)) {
    out.add(
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
    );
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return out;
}

// ─── Zakat (zakat on trade goods: 2.5% when above the nisab) ───

const nisabGoldGrams = 85.0;
const zakatRate = 0.025;

class ZakatResult {
  final double base;
  final double nisab;
  final double due;
  const ZakatResult({
    required this.base,
    required this.nisab,
    required this.due,
  });
  bool get aboveNisab => base >= nisab && nisab > 0;
}

/// What the store owns at the end of its zakat year: cash, the value of its
/// stock and the money owed to it, minus what it owes.
ZakatResult computeZakat({
  required double cash,
  required double stock,
  required double receivables,
  required double debts,
  required double goldPricePerGram,
}) {
  final base = cash + stock + receivables - debts;
  final nisab = nisabGoldGrams * goldPricePerGram;
  final due = base >= nisab && nisab > 0 ? base * zakatRate : 0.0;
  return ZakatResult(base: base, nisab: nisab, due: due);
}
