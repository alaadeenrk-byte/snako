// Cashier mode (Mode Caisse): orders taken at the counter.
//
// Counter orders live in their own `posOrders` collection, never in `orders`,
// so none of the delivery logic (driver dispatch, customer notifications,
// commission, statistics) ever runs on them. The till and the kitchen board
// read both lists and show them together.

import 'package:cloud_firestore/cloud_firestore.dart';

enum PosOrderType { dineIn, takeaway }

/// preparing → ready → done (handed to the customer). cancelled is final.
enum PosOrderStatus { preparing, ready, done, cancelled }

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

/// Quick notes the cashier taps instead of typing (no keyboard in a rush).
const posQuickNotes = <String>[
  'بلا بصل',
  'بلا مايونيز',
  'بلا هريسة',
  'بلا خضرة',
  'حار',
  'زيادة فرماج',
];

/// One dish on a counter order.
class PosLine {
  final String itemId;
  final String name;
  final double price;
  final int qty;
  final List<String> notes;

  /// 0 for the first ticket; 1, 2… for what was added afterwards ("AJOUT"),
  /// so the kitchen only prepares the new part.
  final int round;

  const PosLine({
    required this.itemId,
    required this.name,
    required this.price,
    required this.qty,
    this.notes = const [],
    this.round = 0,
  });

  double get amount => price * qty;

  /// Lines with the same dish, notes and round are one line with a quantity.
  bool sameAs(PosLine other) =>
      other.itemId == itemId &&
      other.round == round &&
      _sameNotes(other.notes, notes);

  static bool _sameNotes(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    final theirs = [...b]..sort();
    final mine = [...a]..sort();
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  PosLine copyWith({int? qty, List<String>? notes}) => PosLine(
    itemId: itemId,
    name: name,
    price: price,
    qty: qty ?? this.qty,
    notes: notes ?? this.notes,
    round: round,
  );

  Map<String, dynamic> toMap() => {
    'itemId': itemId,
    'name': name,
    'price': price,
    'qty': qty,
    if (notes.isNotEmpty) 'notes': notes,
    if (round > 0) 'round': round,
  };

  factory PosLine.fromMap(Map<String, dynamic> map) => PosLine(
    itemId: map['itemId'] as String? ?? '',
    name: map['name'] as String? ?? '',
    price: (map['price'] as num?)?.toDouble() ?? 0,
    qty: (map['qty'] as num?)?.toInt() ?? 1,
    notes: (map['notes'] as List?)?.whereType<String>().toList() ?? const [],
    round: (map['round'] as num?)?.toInt() ?? 0,
  );
}

/// A counter order (eat in or takeaway).
class PosOrder {
  final String id;
  final String restaurantId;

  /// Short number for the day (#1, #2…), easy to call out.
  final int number;

  /// Algeria date of the order, `yyyy-MM-dd`; numbers restart each day.
  final String dayKey;
  final PosOrderType type;
  final PosOrderStatus status;
  final List<PosLine> lines;

  /// Last round sent to the kitchen (0 = only the first ticket).
  final int rounds;

  /// Money already taken for this order.
  final double paid;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PosOrder({
    required this.id,
    required this.restaurantId,
    required this.number,
    required this.dayKey,
    required this.type,
    required this.status,
    required this.lines,
    required this.rounds,
    required this.paid,
    required this.createdAt,
    required this.updatedAt,
  });

  double get total => posTotal(lines);

  /// Still to pay; negative when the customer must get money back.
  double get due => total - paid;

  bool get isOpen =>
      status == PosOrderStatus.preparing || status == PosOrderStatus.ready;

  Map<String, dynamic> toMap() => {
    'restaurantId': restaurantId,
    'number': number,
    'dayKey': dayKey,
    'type': type.name,
    'status': status.name,
    'lines': lines.map((l) => l.toMap()).toList(),
    'rounds': rounds,
    'total': total,
    'paid': paid,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  factory PosOrder.fromMap(String id, Map<String, dynamic> map) {
    DateTime time(Object? value) =>
        value is Timestamp ? value.toDate() : DateTime.now();
    return PosOrder(
      id: id,
      restaurantId: map['restaurantId'] as String? ?? '',
      number: (map['number'] as num?)?.toInt() ?? 0,
      dayKey: map['dayKey'] as String? ?? '',
      type: _enumByName(
        PosOrderType.values,
        map['type'],
        PosOrderType.takeaway,
      ),
      status: _enumByName(
        PosOrderStatus.values,
        map['status'],
        PosOrderStatus.preparing,
      ),
      lines:
          (map['lines'] as List? ?? const [])
              .whereType<Map>()
              .map((m) => PosLine.fromMap(Map<String, dynamic>.from(m)))
              .toList(),
      rounds: (map['rounds'] as num?)?.toInt() ?? 0,
      paid: (map['paid'] as num?)?.toDouble() ?? 0,
      createdAt: time(map['createdAt']),
      updatedAt: time(map['updatedAt']),
    );
  }

  PosOrder copyWith({
    PosOrderType? type,
    PosOrderStatus? status,
    List<PosLine>? lines,
    int? rounds,
    double? paid,
    DateTime? updatedAt,
  }) => PosOrder(
    id: id,
    restaurantId: restaurantId,
    number: number,
    dayKey: dayKey,
    type: type ?? this.type,
    status: status ?? this.status,
    lines: lines ?? this.lines,
    rounds: rounds ?? this.rounds,
    paid: paid ?? this.paid,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

double posTotal(List<PosLine> lines) =>
    lines.fold(0, (total, line) => total + line.amount);

/// Algeria date (UTC+1, no daylight saving) as `yyyy-MM-dd`.
String algeriaDayKey(DateTime instant) {
  final local = instant.toUtc().add(const Duration(hours: 1));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

/// The next short number of the day, from the orders already seen today.
int nextOrderNumber(Iterable<PosOrder> todaysOrders) {
  var highest = 0;
  for (final order in todaysOrders) {
    if (order.number > highest) highest = order.number;
  }
  return highest + 1;
}

/// Adds a dish to a ticket: same dish, notes and round → quantity + its qty.
List<PosLine> addToLines(List<PosLine> lines, PosLine line) {
  final index = lines.indexWhere((l) => l.sameAs(line));
  if (index == -1) return [...lines, line];
  final updated = [...lines];
  updated[index] = lines[index].copyWith(qty: lines[index].qty + line.qty);
  return updated;
}

/// Changes a line's quantity; 0 or less removes it.
List<PosLine> setLineQty(List<PosLine> lines, int index, int qty) {
  if (index < 0 || index >= lines.length) return lines;
  final updated = [...lines];
  if (qty <= 0) {
    updated.removeAt(index);
  } else {
    updated[index] = lines[index].copyWith(qty: qty);
  }
  return updated;
}

/// Toggles a quick note on a line, merging it with an identical line.
List<PosLine> toggleLineNote(List<PosLine> lines, int index, String note) {
  if (index < 0 || index >= lines.length) return lines;
  final line = lines[index];
  final notes =
      line.notes.contains(note)
          ? line.notes.where((n) => n != note).toList()
          : [...line.notes, note];
  final rest = [...lines]..removeAt(index);
  final changed = line.copyWith(notes: notes);
  final same = rest.indexWhere((l) => l.sameAs(changed));
  if (same == -1) {
    rest.insert(index, changed);
    return rest;
  }
  rest[same] = rest[same].copyWith(qty: rest[same].qty + changed.qty);
  return rest;
}

/// Change to give back, never negative.
double changeFor(double due, double received) =>
    received > due ? received - due : 0;

/// The "ألف" amount Algerians say aloud: 1 550 DA → 155 (1 alf = 10 DA).
String alfOf(double dinars) {
  final alf = dinars / 10;
  return alf == alf.roundToDouble()
      ? alf.toStringAsFixed(0)
      : alf.toStringAsFixed(1);
}

/// Quick cash buttons: the next banknotes above the amount due.
List<double> quickCashFor(double due) {
  const notes = [200.0, 500.0, 1000.0, 2000.0, 5000.0];
  return notes.where((n) => n > due).take(3).toList();
}

/// One card on the kitchen board: a counter order or a Snako order.
class BoardEntry {
  final String id;
  final bool online;

  /// "#12" for the counter, "Snako #a1b2" for delivery orders.
  final String label;
  final PosOrderType? type;
  final List<PosLine> lines;

  /// Status name: preparing/ready for the counter, Snako statuses otherwise.
  final String status;
  final DateTime createdAt;

  /// When it should be ready; the board shows the most urgent first.
  final DateTime readyBy;

  const BoardEntry({
    required this.id,
    required this.online,
    required this.label,
    required this.lines,
    required this.status,
    required this.createdAt,
    required this.readyBy,
    this.type,
  });

  /// Still in the kitchen (counts in the dish totals).
  bool get toPrepare =>
      online
          ? const {'pending', 'confirmed', 'preparing'}.contains(status)
          : status == PosOrderStatus.preparing.name;
}

/// Counter orders are needed right away; Snako orders by their prep time.
const posCounterPrep = Duration(minutes: 5);
const posOnlinePrep = Duration(minutes: 15);

/// Counter and Snako orders mixed, in the order they came in (oldest first),
/// so the kitchen works through them one after the other. Late ones are
/// marked on the card, not moved.
List<BoardEntry> sortBoard(Iterable<BoardEntry> entries) {
  final list = [...entries];
  list.sort((a, b) {
    final byTime = a.createdAt.compareTo(b.createdAt);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });
  return list;
}

/// "Tacos poulet ×14": the same dish across every order still to prepare, so
/// the cook makes them in one go. Most needed first.
List<MapEntry<String, int>> dishTotals(Iterable<BoardEntry> entries) {
  final totals = <String, int>{};
  for (final entry in entries.where((e) => e.toPrepare)) {
    for (final line in entry.lines) {
      totals[line.name] = (totals[line.name] ?? 0) + line.qty;
    }
  }
  final list = totals.entries.toList();
  list.sort((a, b) => b.value.compareTo(a.value));
  return list;
}
