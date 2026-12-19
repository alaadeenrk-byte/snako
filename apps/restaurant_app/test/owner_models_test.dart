import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_app/owner/owner_models.dart';

void main() {
  test('Hijri dates: known days and a round trip', () {
    // 1 Ramadan 1446 was 1 March 2025 (Umm al-Qura); the tabular calendar is
    // within a day of it.
    final ramadan = HijriDate(1446, 9, 1).toGregorian();
    expect(
      ramadan.difference(DateTime(2025, 3, 1)).inDays.abs(),
      lessThanOrEqualTo(1),
    );
    final today = HijriDate.fromGregorian(DateTime(2026, 11, 18));
    expect(today.year, 1448);
    expect(today.monthNameAr, isNotEmpty);
    for (final d in [
      DateTime(2024, 1, 1),
      DateTime(2026, 11, 18),
      DateTime(2030, 6, 15),
    ]) {
      expect(HijriDate.fromGregorian(d).toGregorian(), d);
    }
  });

  test('zakat year runs from the chosen Hijri day to the day before it', () {
    final range = zakatYearRange(1448, 9, 1);
    expect(range.start, HijriDate(1447, 9, 1).toGregorian());
    expect(
      range.end.add(const Duration(days: 1)),
      HijriDate(1448, 9, 1).toGregorian(),
    );
    final days = range.end.difference(range.start).inDays + 1;
    expect(days, inInclusiveRange(354, 355));
  });

  const ali = OwnerWorker(id: 'ali', name: 'Ali', dailyPay: 1500);
  const omar = OwnerWorker(id: 'omar', name: 'Omar', dailyPay: 1200);
  const gone = OwnerWorker(
    id: 'gone',
    name: 'Gone',
    dailyPay: 999,
    active: false,
  );
  OwnerEntry entry(
    EntryKind kind,
    String cat,
    double amount, [
    String day = '2026-11-18',
  ]) => OwnerEntry(
    id: '$cat$amount',
    dayKey: day,
    kind: kind,
    category: cat,
    amount: amount,
    createdAt: DateTime(2026, 11, 18),
  );

  test('a day: cash in, purchases, wages by attendance, net profit', () {
    final day = summarizeDay(
      dayKey: '2026-11-18',
      counterSales: 25000,
      snakoSales: 4000,
      entries: [
        entry(EntryKind.purchase, 'Meat', 6000),
        entry(EntryKind.purchase, 'Bread', 1200),
        entry(EntryKind.expense, 'Electricity', 800),
        entry(EntryKind.income, 'Other', 500),
        entry(EntryKind.purchase, 'Meat', 9999, '2026-11-17'), // another day
      ],
      workers: [ali, omar, gone],
      book: const DayBook(
        dayKey: '2026-11-18',
        attendance: {'omar': Attendance.half},
        advances: {'ali': 1000},
      ),
    );
    expect(day.cashIn, 29500);
    expect(day.purchases, 7200);
    expect(day.expenses, 800);
    expect(day.wages, 1500 + 600); // Ali present, Omar half, Gone inactive
    expect(day.netProfit, 29500 - 7200 - 800 - 2100);
    expect(day.cashLeft, day.netProfit - 1000);
    expect(day.spendByCategory['Workers'], 2100);
    expect(day.spendByCategory['Meat'], 6000);
  });

  test('workers are paid only while on the payroll', () {
    const left = OwnerWorker(
      id: 'l',
      name: 'Left',
      dailyPay: 1000,
      active: false,
      removedOn: '2026-11-10',
    );
    const newcomer = OwnerWorker(
      id: 'n',
      name: 'New',
      dailyPay: 800,
      startedOn: '2026-11-15',
    );
    double wages(String day) =>
        summarizeDay(dayKey: day, workers: [left, newcomer]).wages;
    expect(wages('2026-11-09'), 1000); // before leaving, before the newcomer
    expect(wages('2026-11-12'), 0); // gone, newcomer not there yet
    expect(wages('2026-11-15'), 800);
  });

  test('absent worker is not paid', () {
    final day = summarizeDay(
      dayKey: 'd',
      workers: [ali],
      book: const DayBook(dayKey: 'd', attendance: {'ali': Attendance.absent}),
    );
    expect(day.wages, 0);
  });

  test('month and year reports: totals, best day, categories, months', () {
    const report = PeriodReport([
      DaySummary(dayKey: '2026-10-30', counterSales: 10000, purchases: 4000),
      DaySummary(
        dayKey: '2026-11-01',
        counterSales: 20000,
        purchases: 5000,
        spendByCategory: {'Meat': 5000},
      ),
      DaySummary(dayKey: '2026-11-02'),
    ]);
    expect(report.cashIn, 30000);
    expect(report.netProfit, 21000);
    expect(report.activeDays.length, 2);
    expect(report.bestDay!.dayKey, '2026-11-01');
    expect(report.worstDay!.dayKey, '2026-10-30');
    expect(report.spendByCategory, {'Meat': 5000});
    expect(report.byMonth().keys, ['2026-10', '2026-11']);
    expect(report.byMonth()['2026-11']!.netProfit, 15000);
    expect(dayKeysBetween(DateTime(2026, 2, 27), DateTime(2026, 3, 2)), [
      '2026-02-27',
      '2026-02-28',
      '2026-03-01',
      '2026-03-02',
    ]);
  });

  test('zakat: 2.5% above the nisab of 85 g of gold, nothing below', () {
    final above = computeZakat(
      cash: 1500000,
      stock: 300000,
      receivables: 100000,
      debts: 400000,
      goldPricePerGram: 15000,
    );
    expect(above.nisab, 1275000);
    expect(above.base, 1500000);
    expect(above.aboveNisab, true);
    expect(above.due, 37500);
    final below = computeZakat(
      cash: 500000,
      stock: 0,
      receivables: 0,
      debts: 0,
      goldPricePerGram: 15000,
    );
    expect(below.due, 0);
    expect(below.aboveNisab, false);
  });

  test('credit purchases, supplier payments and the drawer count', () {
    final day = summarizeDay(
      dayKey: '2026-11-18',
      counterSales: 20000,
      entries: [
        entry(EntryKind.purchase, 'Meat', 6000),
        OwnerEntry(
          id: 'c',
          dayKey: '2026-11-18',
          kind: EntryKind.purchase,
          category: 'Chicken',
          amount: 4000,
          onCredit: true,
          supplier: 'Karim',
          createdAt: DateTime(2026, 11, 18),
        ),
        OwnerEntry(
          id: 'p',
          dayKey: '2026-11-18',
          kind: EntryKind.debtPayment,
          category: 'Supplier payment',
          amount: 1500,
          supplier: 'Rachid',
          createdAt: DateTime(2026, 11, 18),
        ),
      ],
      book: const DayBook(dayKey: '2026-11-18', cashCounted: 9000),
    );
    // Profit counts the credit purchase, not the debt payment.
    expect(day.purchases, 10000);
    expect(day.netProfit, 10000);
    expect(day.spendByCategory.containsKey('Supplier payment'), false);
    // The drawer: 20000 in, 6000 meat paid now, 1500 to Rachid.
    expect(day.cashLeft, 12500);
    expect(day.drawerDifference, -3500);
  });

  test('supplier balances: credit minus payments, paid-off suppliers hidden', () {
    OwnerEntry e(EntryKind k, String who, double a) => OwnerEntry(
      id: '$who$a',
      dayKey: 'd',
      kind: k,
      category: 'x',
      amount: a,
      onCredit: k == EntryKind.purchase,
      supplier: who,
      createdAt: DateTime(2026),
    );
    final b = supplierBalances([
      e(EntryKind.purchase, 'Karim', 4000),
      e(EntryKind.purchase, 'Karim', 2000),
      e(EntryKind.debtPayment, 'Karim', 1500),
      e(EntryKind.purchase, 'Rachid', 1000),
      e(EntryKind.debtPayment, 'Rachid', 1000),
      entry(EntryKind.purchase, 'Bread', 500), // paid cash: not a debt
    ]);
    expect(b, {'Karim': 4500});
  });

  test('workers paid later: pay adds up, advances and payments settle it', () {
    const later = OwnerWorker(
      id: 'm',
      name: 'Monthly',
      dailyPay: 1000,
      paidDaily: false,
    );
    final keys = dayKeysBetween(DateTime(2026, 11, 1), DateTime(2026, 11, 5));
    final books = {
      '2026-11-02': const DayBook(
        dayKey: '2026-11-02',
        attendance: {'m': Attendance.absent},
      ),
      '2026-11-03': const DayBook(
        dayKey: '2026-11-03',
        attendance: {'m': Attendance.half},
        advances: {'m': 800},
      ),
      '2026-11-05': const DayBook(dayKey: '2026-11-05', payments: {'m': 2000}),
    };
    final b = workerBalance(later, keys, books);
    expect(b.daysWorked, 3.5);
    expect(b.earned, 3500);
    expect(b.owed, 3500 - 800 - 2000);
    // Their pay is a cost of the day but does not leave the drawer.
    final day = summarizeDay(
      dayKey: '2026-11-04',
      counterSales: 5000,
      workers: [later],
    );
    expect(day.wages, 1000);
    expect(day.netProfit, 4000);
    expect(day.cashLeft, 5000);
    // A daily-paid worker owes back an advance.
    expect(workerBalance(ali, keys, books).owed, 0);
  });
}
