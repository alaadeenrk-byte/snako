import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:flutter/foundation.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';

import 'pos_models.dart';

/// What happened when the cashier took the money.
class CheckoutResult {
  final int number;
  final double change;
  final bool edited;
  const CheckoutResult({
    required this.number,
    required this.change,
    required this.edited,
  });
}

/// State of the cashier mode: the menu, today's counter orders, the Snako
/// orders still in the kitchen and the ticket being built.
///
/// Writes are not awaited: Firestore keeps them on the device and sends them
/// when the connection is back, so the till never waits for the network.
class PosController extends ChangeNotifier {
  PosController(this.restaurantId) {
    _listen();
    // Numbers restart at midnight (Algeria time).
    _dayTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (algeriaDayKey(DateTime.now()) != _dayKey) _listenToday();
      notifyListeners(); // refresh the kitchen timers
    });
  }

  final String restaurantId;
  final _db = FirebaseFirestore.instance;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _menuSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _posSub;
  StreamSubscription<List<Order>>? _onlineSub;
  Timer? _dayTimer;
  String _dayKey = algeriaDayKey(DateTime.now());

  List<MenuItem> menu = const [];
  List<PosOrder> today = const [];
  List<Order> online = const [];
  bool menuLoaded = false;

  /// True while the counter orders come from the device cache (no internet).
  bool offline = false;
  String? error;

  // ── The ticket being built ──
  List<PosLine> lines = const [];
  PosOrderType type = PosOrderType.takeaway;

  /// The order being changed, or null for a new one.
  PosOrder? editing;

  /// Online orders seen so far, to announce new ones.
  final Set<String> _seenOnline = {};
  final _newOnline = StreamController<Order>.broadcast();
  Stream<Order> get newOnlineOrders => _newOnline.stream;
  bool _onlineReady = false;

  void _listen() {
    _menuSub = _db
        .collection('menuItems')
        .where('restaurantId', isEqualTo: restaurantId)
        .snapshots()
        .listen(
          (snap) {
            menu = [
              for (final doc in snap.docs)
                if (_safeItem(doc) case final item?) item,
            ]..sort((a, b) => a.name.compareTo(b.name));
            menuLoaded = true;
            notifyListeners();
          },
          onError: (Object e) {
            error = e.toString();
            menuLoaded = true;
            notifyListeners();
          },
        );
    _listenToday();
    _onlineSub = FirestoreService().getRestaurantOrders(restaurantId).listen((
      orders,
    ) {
      online = orders.where(_inKitchen).toList();
      for (final order in online) {
        if (_seenOnline.add(order.id) &&
            _onlineReady &&
            order.status == OrderStatus.pending) {
          _newOnline.add(order);
        }
      }
      _onlineReady = true;
      notifyListeners();
    }, onError: (Object e) => debugPrint('Cashier: online orders: $e'));
  }

  MenuItem? _safeItem(DocumentSnapshot doc) {
    try {
      return MenuItem.fromFirestore(doc);
    } catch (_) {
      return null; // a half-written dish must not break the till
    }
  }

  void _listenToday() {
    _dayKey = algeriaDayKey(DateTime.now());
    _posSub?.cancel();
    _posSub = _db
        .collection('posOrders')
        .where('restaurantId', isEqualTo: restaurantId)
        .where('dayKey', isEqualTo: _dayKey)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snap) {
            offline = snap.metadata.isFromCache;
            today = [
              for (final doc in snap.docs) PosOrder.fromMap(doc.id, doc.data()),
            ]..sort((a, b) => b.number.compareTo(a.number));
            error = null;
            notifyListeners();
          },
          onError: (Object e) {
            error = e.toString();
            notifyListeners();
          },
        );
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  static bool _inKitchen(Order order) => const {
    OrderStatus.pending,
    OrderStatus.confirmed,
    OrderStatus.preparing,
    OrderStatus.ready,
  }.contains(order.status);

  @override
  void dispose() {
    _menuSub?.cancel();
    _posSub?.cancel();
    _onlineSub?.cancel();
    _dayTimer?.cancel();
    _newOnline.close();
    super.dispose();
  }

  // ── Menu ──

  /// Categories in menu order, "most ordered" first.
  List<String> get categories {
    final seen = <String>[];
    for (final item in menu) {
      final category = item.category.trim();
      if (category.isNotEmpty && !seen.contains(category)) seen.add(category);
    }
    return seen;
  }

  /// Most ordered first: today's counter sales, then all-time Snako orders.
  List<MenuItem> get topItems {
    final sold = <String, int>{};
    for (final order in today) {
      if (order.status == PosOrderStatus.cancelled) continue;
      for (final line in order.lines) {
        sold[line.itemId] = (sold[line.itemId] ?? 0) + line.qty;
      }
    }
    final items = [...menu];
    items.sort((a, b) {
      final byToday = (sold[b.id] ?? 0).compareTo(sold[a.id] ?? 0);
      if (byToday != 0) return byToday;
      final byAll = b.orderCount.compareTo(a.orderCount);
      return byAll != 0 ? byAll : a.name.compareTo(b.name);
    });
    return items.take(16).toList();
  }

  List<MenuItem> itemsIn(String category) =>
      menu.where((item) => item.category.trim() == category).toList();

  /// "نفذ": sold out here and in the Snako app at once (or back on sale).
  void toggleSoldOut(MenuItem item) {
    _db
        .collection('menuItems')
        .doc(item.id)
        .update({
          'isAvailable': !item.isAvailable,
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .catchError((Object e) {
          error = e.toString();
          notifyListeners();
        });
  }

  // ── Ticket ──

  /// The round new dishes go in: 0 for a new order, the next one when adding
  /// to an order already sent to the kitchen.
  int get _round => editing == null ? 0 : editing!.rounds + 1;

  /// How many of this dish were added to the ticket now (shown on the tile).
  int countOnTicket(String itemId) => lines
      .where((l) => l.itemId == itemId && l.round == _round)
      .fold(0, (total, l) => total + l.qty);

  void add(MenuItem item, {int qty = 1}) {
    lines = addToLines(
      lines,
      PosLine(
        itemId: item.id,
        name: item.name,
        price: item.price,
        qty: qty,
        round: _round,
      ),
    );
    notifyListeners();
  }

  void setQty(int index, int qty) {
    lines = setLineQty(lines, index, qty);
    notifyListeners();
  }

  void toggleNote(int index, String note) {
    lines = toggleLineNote(lines, index, note);
    notifyListeners();
  }

  /// Puts back the ticket as it was (the "Undo" bar).
  void restore(List<PosLine> previous) {
    lines = previous;
    notifyListeners();
  }

  void setType(PosOrderType value) {
    type = value;
    notifyListeners();
  }

  /// Opens an order of today to add or change dishes.
  void edit(PosOrder order) {
    editing = order;
    lines = order.lines;
    type = order.type;
    notifyListeners();
  }

  /// Empties the ticket, or stops changing an order without saving.
  void clear() {
    editing = null;
    lines = const [];
    notifyListeners();
  }

  double get total => posTotal(lines);

  /// To take now: the whole ticket, or for a change only the difference
  /// (negative = give money back).
  double get due => editing == null ? total : total - editing!.paid;

  bool get hasChanges {
    final order = editing;
    if (order == null) return lines.isNotEmpty;
    if (order.type != type || order.lines.length != lines.length) return true;
    for (var i = 0; i < lines.length; i++) {
      final a = lines[i], b = order.lines[i];
      if (!a.sameAs(b) || a.qty != b.qty) return true;
    }
    return false;
  }

  /// Saves the ticket. [received] is the cash given (null = exact amount);
  /// [payLater] keeps it unpaid (a table paying at the end).
  CheckoutResult? checkout({double? received, bool payLater = false}) {
    if (lines.isEmpty && editing == null) return null;
    final now = DateTime.now();
    final previous = editing;
    final rounds = lines.fold<int>(
      previous?.rounds ?? 0,
      (max, l) => l.round > max ? l.round : max,
    );
    final newTotal = posTotal(lines);
    final paid = payLater ? (previous?.paid ?? 0) : newTotal;
    final toTake = newTotal - (previous?.paid ?? 0);
    final change =
        payLater || received == null ? 0.0 : changeFor(toTake, received);

    final PosOrder order;
    if (previous == null) {
      order = PosOrder(
        id: _db.collection('posOrders').doc().id,
        restaurantId: restaurantId,
        number: nextOrderNumber(today),
        dayKey: _dayKey,
        type: type,
        status: PosOrderStatus.preparing,
        lines: lines,
        rounds: rounds,
        paid: paid,
        createdAt: now,
        updatedAt: now,
      );
    } else {
      final added = rounds > previous.rounds;
      order = previous.copyWith(
        type: type,
        lines: lines,
        rounds: rounds,
        paid: paid,
        // Something new for the kitchen: back to preparing.
        status:
            lines.isEmpty
                ? PosOrderStatus.cancelled
                : added
                ? PosOrderStatus.preparing
                : previous.status,
        updatedAt: now,
      );
    }
    _save(order);
    // Show it right away, before Firestore answers.
    today = [order, ...today.where((o) => o.id != order.id)]
      ..sort((a, b) => b.number.compareTo(a.number));
    editing = null;
    lines = const [];
    notifyListeners();
    return CheckoutResult(
      number: order.number,
      change: change,
      edited: previous != null,
    );
  }

  void _save(PosOrder order) {
    _db
        .collection('posOrders')
        .doc(order.id)
        .set(order.toMap())
        .catchError((Object e) {
          error = e.toString();
          notifyListeners();
        });
  }

  /// Ready / handed over / cancelled for a counter order.
  void setStatus(PosOrder order, PosOrderStatus status) {
    final updated = order.copyWith(status: status, updatedAt: DateTime.now());
    today = [for (final o in today) o.id == order.id ? updated : o];
    notifyListeners();
    _db
        .collection('posOrders')
        .doc(order.id)
        .update({
          'status': status.name,
          'updatedAt': Timestamp.fromDate(updated.updatedAt),
        })
        .catchError((Object e) {
          error = e.toString();
          notifyListeners();
        });
  }

  /// Kitchen progress of a Snako order, as on the Orders screen.
  Future<void> setOnlineStatus(Order order, OrderStatus status) =>
      FirestoreService().updateOrderStatus(order.id, status.name);

  // ── Kitchen board ──

  List<BoardEntry> get board {
    final entries = <BoardEntry>[
      for (final order in today)
        if (order.isOpen)
          BoardEntry(
            id: order.id,
            online: false,
            label: '#${order.number}',
            type: order.type,
            lines: order.lines,
            status: order.status.name,
            createdAt: order.createdAt,
            readyBy: order.updatedAt.add(posCounterPrep),
          ),
      for (final order in online)
        BoardEntry(
          id: order.id,
          online: true,
          label: 'Snako #${order.id.substring(0, 4).toUpperCase()}',
          lines: [
            for (final item in order.items)
              PosLine(
                itemId: item.menuItemId,
                name: item.name,
                price: item.price,
                qty: item.quantity,
                notes: [
                  ...item.customizations,
                  if ((item.specialInstructions ?? '').trim().isNotEmpty)
                    item.specialInstructions!.trim(),
                ],
              ),
          ],
          status: order.status.name,
          createdAt: order.createdAt,
          readyBy: order.createdAt.add(posOnlinePrep),
        ),
    ];
    return sortBoard(entries);
  }

  PosOrder? counterOrder(String id) {
    for (final order in today) {
      if (order.id == id) return order;
    }
    return null;
  }

  Order? onlineOrder(String id) {
    for (final order in online) {
      if (order.id == id) return order;
    }
    return null;
  }

  /// Today's last orders for the strip above the ticket (newest first).
  List<PosOrder> get recent =>
      today
          .where((o) => o.status != PosOrderStatus.cancelled)
          .take(6)
          .toList();

  int get pendingOnline => pendingOrders.length;

  /// Snako orders waiting for the store to accept, oldest first.
  List<Order> get pendingOrders =>
      online.where((o) => o.status == OrderStatus.pending).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
}
