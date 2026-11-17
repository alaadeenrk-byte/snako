import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_app/pos/pos_models.dart';

PosLine _inRound(PosLine line, int round) => PosLine(
  itemId: line.itemId,
  name: line.name,
  price: line.price,
  qty: line.qty,
  notes: line.notes,
  round: round,
);

void main() {
  const tacos = PosLine(itemId: 't', name: 'Tacos', price: 400, qty: 1);
  const coca = PosLine(itemId: 'c', name: 'Coca', price: 100, qty: 1);

  PosOrder order({
    int number = 1,
    List<PosLine> lines = const [tacos],
    int rounds = 0,
    double paid = 400,
  }) => PosOrder(
    id: 'id$number',
    restaurantId: 'r',
    number: number,
    dayKey: '2026-11-17',
    type: PosOrderType.takeaway,
    status: PosOrderStatus.preparing,
    lines: lines,
    rounds: rounds,
    paid: paid,
    createdAt: DateTime.utc(2026, 11, 17, 19),
    updatedAt: DateTime.utc(2026, 11, 17, 19),
  );

  test('tapping the same dish twice makes one line of 2', () {
    final lines = addToLines(addToLines(const [], tacos), tacos);
    expect(lines, hasLength(1));
    expect(lines.single.qty, 2);
    expect(posTotal(lines), 800);
  });

  test('a dish added to a sent order is a new line for the kitchen', () {
    final added = addToLines(const [tacos], _inRound(tacos, 1));
    expect(added, hasLength(2));
    expect(added.last.round, 1);
  });

  test('a note splits a line, removing it merges it back', () {
    var lines = addToLines(const [], tacos.copyWith(qty: 2));
    lines = toggleLineNote(lines, 0, 'بلا بصل');
    expect(lines.single.notes, ['بلا بصل']);
    lines = addToLines(lines, tacos);
    expect(lines, hasLength(2));
    lines = toggleLineNote(lines, 0, 'بلا بصل');
    expect(lines, hasLength(1));
    expect(lines.single.qty, 3);
  });

  test('quantity 0 removes the line', () {
    final lines = setLineQty(const [tacos, coca], 0, 0);
    expect(lines.single.itemId, 'c');
  });

  test('money: due on a change, change to give, alf and quick notes', () {
    final paid = order(lines: const [tacos], paid: 400);
    final more = paid.copyWith(lines: const [tacos, coca]);
    expect(more.due, 100);
    expect(changeFor(450, 2000), 1550);
    expect(changeFor(450, 400), 0);
    expect(alfOf(1550), '155');
    expect(alfOf(1555), '155.5');
    expect(quickCashFor(450), [500, 1000, 2000]);
  });

  test('order numbers restart each day; the day is Algeria time', () {
    expect(nextOrderNumber(const []), 1);
    expect(nextOrderNumber([order(number: 3), order(number: 7)]), 8);
    // 23:30 UTC is already the next day in Algeria (UTC+1).
    expect(algeriaDayKey(DateTime.utc(2026, 11, 17, 23, 30)), '2026-11-18');
    expect(algeriaDayKey(DateTime.utc(2026, 11, 17, 22, 30)), '2026-11-17');
  });

  test('round trip through a Firestore map', () {
    final original = order(
      lines: [
        tacos.copyWith(notes: const ['حار']),
        _inRound(coca, 1),
      ],
      rounds: 1,
    );
    final copy = PosOrder.fromMap('x', original.toMap());
    expect(copy.lines, hasLength(2));
    expect(copy.lines.first.notes, ['حار']);
    expect(copy.lines.last.round, 1);
    expect(copy.total, 500);
    expect(copy.rounds, 1);
    expect(copy.number, 1);
  });

  test('board: counter and Snako mixed by arrival time; dish totals only '
      'for what is cooking', () {
    BoardEntry entry(
      String id,
      int minute,
      String status, {
      int qty = 1,
      bool online = false,
    }) => BoardEntry(
      id: id,
      online: online,
      label: id,
      lines: [tacos.copyWith(qty: qty)],
      status: status,
      createdAt: DateTime.utc(2026, 11, 17, 19, minute),
      // Snako orders get more time, but must not jump the queue.
      readyBy: DateTime.utc(2026, 11, 17, 19, minute + (online ? 15 : 5)),
    );
    final sorted = sortBoard([
      entry('late', 10, 'preparing', qty: 2),
      entry('snako', 2, 'confirmed', qty: 3, online: true),
      entry('done', 0, 'ready', qty: 9),
    ]);
    expect(sorted.map((e) => e.id), ['done', 'snako', 'late']);
    final totals = dishTotals(sorted);
    expect(totals.single.key, 'Tacos');
    expect(totals.single.value, 5);
  });
}
