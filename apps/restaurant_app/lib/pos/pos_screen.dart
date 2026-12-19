import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart'
    show
        DeviceNotificationService,
        HandoverCodeSheet,
        HandoverStage,
        playAlertSound;
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import '../providers/auth_provider.dart';
import '../screens/orders/assign_driver_screen.dart';
import '../widgets/nearby_drivers_button.dart';
import '../widgets/order_alarm_panel.dart' show orderAlarmMuted;
import 'pos_controller.dart';
import '../widgets/delivery_info.dart';
import 'pos_models.dart';

// Mode Caisse: the till (left: menu tiles, right: ticket) and the kitchen
// board (counter + Snako orders mixed, in arrival order). Built for the rush:
// no typing, no "are you sure?", an Undo bar instead.

String _t(BuildContext context, String text) =>
    AppStrings.translate(context, text);

String _money(BuildContext context, double amount) =>
    '${amount.round()} ${_t(context, 'DA')}';

class PosScreen extends StatelessWidget {
  const PosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<AuthProvider, String?>((a) => a.user?.id);
    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Theme(
      data: SnakoTheme.dark(),
      child: ChangeNotifierProvider(
        create: (_) => PosController(uid),
        child: const _PosShell(),
      ),
    );
  }
}

class _PosShell extends StatefulWidget {
  const _PosShell();

  @override
  State<_PosShell> createState() => _PosShellState();
}

class _PosShellState extends State<_PosShell> {
  static const _ringEvery = Duration(seconds: 30);

  int _tab = 0;
  late final PosController _pos;
  final Set<String> _rangFor = {};
  Timer? _ringTimer;

  /// The browser blocked the sound until the page is tapped once.
  bool _soundBlocked = false;

  @override
  void initState() {
    super.initState();
    // The till rings for new Snako orders itself; the dashboard alarm,
    // hidden under it, stays quiet meanwhile.
    orderAlarmMuted.value = true;
    _pos = context.read<PosController>()..addListener(_onChange);
    _ringTimer = Timer.periodic(_ringEvery, (_) {
      if (_pos.pendingOrders.isNotEmpty) _ring();
    });
  }

  @override
  void dispose() {
    _pos.removeListener(_onChange);
    _ringTimer?.cancel();
    orderAlarmMuted.value = false;
    super.dispose();
  }

  /// A Snako order not rung for yet: ring now, like the dashboard alarm
  /// (then again every 30 seconds while any order waits).
  void _onChange() {
    final pending = _pos.pendingOrders;
    _rangFor.retainWhere((id) => pending.any((o) => o.id == id));
    if (pending.any((o) => !_rangFor.contains(o.id))) _ring();
  }

  Future<void> _ring() async {
    final pending = _pos.pendingOrders;
    if (pending.isEmpty) return;
    _rangFor.addAll(pending.map((o) => o.id));
    HapticFeedback.heavyImpact();
    if (kIsWeb) {
      final played = await playAlertSound();
      if (mounted && played == _soundBlocked) {
        setState(() => _soundBlocked = !played);
      }
    } else {
      final first = pending.first;
      await DeviceNotificationService.showOrderAlert(
        first.id,
        'Snako: new order waiting',
        'Order #${first.id.substring(0, 8)}: accept or decline it now.',
      );
    }
  }

  void showTill() => setState(() => _tab = 0);

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosController>();
    final waiting = pos.board.where((e) => e.toPrepare).length;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              tab: _tab,
              waiting: waiting,
              newOnline: pos.pendingOnline,
              offline: pos.offline,
              onTab: (tab) => setState(() => _tab = tab),
            ),
            if (pos.error != null)
              MaterialBanner(
                content: Text(pos.error!, maxLines: 2),
                backgroundColor: SnakoColors.harissa.withValues(alpha: .25),
                actions: [
                  TextButton(
                    onPressed: pos.clearError,
                    child: Text(_t(context, 'OK')),
                  ),
                ],
              ),
            Expanded(
              // Both stay alive: switching keeps the ticket exactly as it was.
              child: IndexedStack(
                index: _tab,
                children: [
                  const _TillView(),
                  _BoardView(
                    onEdit: (order) {
                      pos.edit(order);
                      showTill();
                    },
                  ),
                ],
              ),
            ),
            // New Snako orders: always at the bottom, on both tabs, until
            // accepted. It pushes the screen up, it never covers "Pay".
            if (pos.pendingOrders.isNotEmpty)
              _NewOrdersBar(
                orders: pos.pendingOrders,
                soundBlocked: _soundBlocked,
                onTurnOnSound: _ring,
                onAccept:
                    () => _chooseDriver(context, pos.pendingOrders.first.id),
              ),
          ],
        ),
      ),
    );
  }
}

/// Orange bar at the bottom: the oldest waiting Snako order, how much time
/// is left to accept it (Snako cancels after 5 minutes) and one button.
class _NewOrdersBar extends StatefulWidget {
  const _NewOrdersBar({
    required this.orders,
    required this.soundBlocked,
    required this.onTurnOnSound,
    required this.onAccept,
  });

  final List<Order> orders;
  final bool soundBlocked;
  final VoidCallback onTurnOnSound;
  final VoidCallback onAccept;

  @override
  State<_NewOrdersBar> createState() => _NewOrdersBarState();
}

class _NewOrdersBarState extends State<_NewOrdersBar> {
  static const _answerWithin = Duration(minutes: 5);
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 1),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final first = widget.orders.first;
    final left = first.createdAt.add(_answerWithin).difference(DateTime.now());
    final seconds = left.isNegative ? 0 : left.inSeconds;
    final countdown =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final urgent = seconds < 60;
    final more = widget.orders.length - 1;
    const dark = SnakoColors.cafeNoir;

    return Material(
      color: urgent ? SnakoColors.harissa : const Color(0xFFF08A24),
      child: InkWell(
        // Any tap unlocks the sound in a browser.
        onTap: widget.soundBlocked ? widget.onTurnOnSound : widget.onAccept,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          child: Row(
            children: [
              const Icon(Icons.delivery_dining, size: 34, color: dark),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_t(context, 'New Snako order')}'
                      '${more > 0 ? '  +$more' : ''}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: dark,
                      ),
                    ),
                    Text(
                      widget.soundBlocked
                          ? _t(context, 'Tap here to turn on the order sound.')
                          : '${first.items.fold<int>(0, (n, i) => n + i.quantity)} '
                              '${_t(context, 'items')} · ${_money(context, first.total)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: dark,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '⏱ $countdown',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: dark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: dark,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: widget.onAccept,
                  child: Text(
                    _t(context, 'Accept'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.tab,
    required this.waiting,
    required this.newOnline,
    required this.offline,
    required this.onTab,
  });

  final int tab;
  final int waiting;
  final int newOnline;
  final bool offline;
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    Widget tabButton(
      int index,
      String label, {
      int? badge,
      bool alert = false,
    }) {
      final selected = tab == index;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Material(
            color:
                selected
                    ? SnakoColors.semoule
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onTab(index),
              child: SizedBox(
                height: 52,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: selected ? SnakoColors.cafeNoir : null,
                      ),
                    ),
                    if (badge != null && badge > 0) ...[
                      const SizedBox(width: 8),
                      CircleAvatar(
                        radius: 13,
                        backgroundColor:
                            alert ? SnakoColors.harissa : SnakoColors.mintTea,
                        child: Text(
                          '$badge',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: _t(context, 'Leave cashier mode'),
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          tabButton(0, '🧾 ${_t(context, 'Till')}'),
          tabButton(
            1,
            '🛵 ${_t(context, 'Orders')}',
            badge: newOnline > 0 ? newOnline : waiting,
            alert: newOnline > 0,
          ),
          if (offline)
            Tooltip(
              message: _t(
                context,
                'No internet: orders are kept on this device and sent when it is back.',
              ),
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.cloud_off, color: SnakoColors.semoule),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── Till ───────────────────────────────

class _TillView extends StatelessWidget {
  const _TillView();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return const Row(
            children: [
              Expanded(child: _MenuPane()),
              VerticalDivider(width: 1),
              SizedBox(width: 380, child: _TicketPanel()),
            ],
          );
        }
        return const Column(
          children: [Expanded(child: _MenuPane()), _TicketBar()],
        );
      },
    );
  }
}

const _top = '__top__';

class _MenuPane extends StatefulWidget {
  const _MenuPane();

  @override
  State<_MenuPane> createState() => _MenuPaneState();
}

class _MenuPaneState extends State<_MenuPane> {
  String _category = _top;

  /// "×3" then a tile adds 3; it goes back to 1 after.
  int _times = 1;

  static const _palette = [
    Color(0xFF8E3B2E),
    Color(0xFF2E6E5E),
    Color(0xFF6A4C93),
    Color(0xFF8A6D1D),
    Color(0xFF1F5F8B),
    Color(0xFF7A3E5B),
    Color(0xFF3F6B2A),
  ];

  Color _colorOf(String category) =>
      category.isEmpty
          ? const Color(0xFF4A4245)
          : _palette[category.hashCode.abs() % _palette.length];

  void _tap(PosController pos, MenuItem item) {
    if (!item.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            _t(context, 'Sold out. Press and hold to put it back on sale.'),
          ),
        ),
      );
      return;
    }
    HapticFeedback.selectionClick();
    pos.add(item, qty: _times);
    if (_times != 1) setState(() => _times = 1);
  }

  Future<void> _hold(PosController pos, MenuItem item) async {
    HapticFeedback.mediumImpact();
    final soldOut = !item.isAvailable;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder:
          (sheetContext) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    item.name,
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 64,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            soldOut ? SnakoColors.mintTea : SnakoColors.harissa,
                      ),
                      icon: Icon(soldOut ? Icons.check_circle : Icons.block),
                      label: Text(
                        _t(
                          context,
                          soldOut
                              ? 'Back on sale'
                              : 'Sold out (نفذ): hide it from Snako too',
                        ),
                        style: const TextStyle(fontSize: 18),
                      ),
                      onPressed: () => Navigator.pop(sheetContext, true),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
    if (confirmed == true) pos.toggleSoldOut(item);
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosController>();
    if (!pos.menuLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (pos.menu.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _t(
              context,
              'Add your dishes in Menu first: the till uses the same menu as Snako.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final categories = pos.categories;
    if (_category != _top && !categories.contains(_category)) _category = _top;
    final items = _category == _top ? pos.topItems : pos.itemsIn(_category);

    Widget chip(String key, String label) {
      final selected = _category == key;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          selected: selected,
          selectedColor: SnakoColors.semoule,
          labelStyle: TextStyle(color: selected ? SnakoColors.cafeNoir : null),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          onSelected: (_) => setState(() => _category = key),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 64,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            children: [
              chip(_top, '🔥 ${_t(context, 'Most ordered')}'),
              for (final category in categories) chip(category, category),
              const SizedBox(width: 8),
              for (final n in const [2, 3, 5])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      '×$n',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    selected: _times == n,
                    selectedColor: SnakoColors.mintTea,
                    onSelected: (on) => setState(() => _times = on ? n : 1),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisExtent: 112,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final count = pos.countOnTicket(item.id);
              return _Tile(
                item: item,
                color: _colorOf(item.category.trim()),
                count: count,
                onTap: () => _tap(pos, item),
                onHold: () => _hold(pos, item),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.item,
    required this.color,
    required this.count,
    required this.onTap,
    required this.onHold,
  });

  final MenuItem item;
  final Color color;
  final int count;
  final VoidCallback onTap;
  final VoidCallback onHold;

  @override
  Widget build(BuildContext context) {
    final soldOut = !item.isAvailable;
    // The dish photo fills the tile; a dark fade keeps the name readable.
    final photo = soldOut || item.images.isEmpty ? null : item.images.first;
    return Material(
      color: soldOut ? const Color(0xFF3A3436) : color,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onHold,
        child: Stack(
          children: [
            if (photo != null) ...[
              Positioned.fill(
                child: Image.network(
                  photo,
                  fit: BoxFit.cover,
                  cacheWidth: 400,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x99000000),
                        Color(0x22000000),
                        Color(0xCC000000),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      // Room for the count badge in the top corner.
                      padding: EdgeInsetsDirectional.only(
                        end: count > 0 ? 30 : 0,
                      ),
                      child: Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withValues(
                            alpha: soldOut ? .45 : 1,
                          ),
                          decoration:
                              soldOut ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    soldOut
                        ? '⛔ ${_t(context, 'Sold out')}'
                        : _money(context, item.price),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: soldOut ? SnakoColors.semoule : Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            if (count > 0)
              PositionedDirectional(
                top: 6,
                end: 6,
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: SnakoColors.semoule,
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      color: SnakoColors.cafeNoir,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Phones: the ticket sits in a bar at the bottom and opens on tap.
class _TicketBar extends StatelessWidget {
  const _TicketBar();

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosController>();
    final count = pos.lines.fold<int>(0, (total, l) => total + l.qty);
    return Material(
      color: SnakoColors.semoule,
      child: InkWell(
        onTap:
            () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder:
                  (_) => ChangeNotifierProvider.value(
                    value: pos,
                    child: Theme(
                      data: SnakoTheme.dark(),
                      child: FractionallySizedBox(
                        heightFactor: .9,
                        child: _TicketPanel(
                          onDone: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                  ),
            ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                const SizedBox(width: 16),
                Text(
                  pos.editing != null
                      ? '✏️ #${pos.editing!.number}'
                      : '🧾 $count',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: SnakoColors.cafeNoir,
                  ),
                ),
                const Spacer(),
                Text(
                  _money(context, pos.due),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: SnakoColors.cafeNoir,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.expand_less, color: SnakoColors.cafeNoir),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TicketPanel extends StatefulWidget {
  const _TicketPanel({this.onDone});

  /// Called after paying (closes the phone sheet).
  final VoidCallback? onDone;

  @override
  State<_TicketPanel> createState() => _TicketPanelState();
}

class _TicketPanelState extends State<_TicketPanel> {
  int? _open;

  void _undoBar(PosController pos, List<PosLine> previous, String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: Text(message),
        action: SnackBarAction(
          label: _t(context, 'Undo'),
          onPressed: () => pos.restore(previous),
        ),
      ),
    );
  }

  void _openOrder(PosController pos, PosOrder order) {
    if (pos.editing == null && pos.lines.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(_t(context, 'Finish or clear this ticket first.')),
        ),
      );
      return;
    }
    setState(() => _open = null);
    pos.edit(order);
  }

  Future<void> _pay(PosController pos, {bool later = false}) async {
    final due = pos.due;
    double? received;
    if (!later && due > 0) {
      final picked = await showModalBottomSheet<double>(
        context: context,
        builder: (_) => _PaySheet(due: due),
      );
      if (picked == null) return; // went back: the ticket is untouched
      received = picked;
    }
    final result = pos.checkout(received: received, payLater: later);
    if (result == null || !mounted) return;
    setState(() => _open = null);
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    widget.onDone?.call();
    if (result.change > 0) {
      unawaited(_showChange(result));
      return;
    }
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: SnakoColors.mintTea,
        content: Text(
          due < 0
              ? '#${result.number} ✓ · ${_t(context, 'Give back')} ${_money(context, -due)}'
              : later
              ? '#${result.number} ✓ · ${_t(context, 'To pay later')}'
              : '#${result.number} ✓',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  /// The change, huge, for 3 seconds (or until tapped).
  Future<void> _showChange(CheckoutResult result) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    var open = true;
    Timer(const Duration(seconds: 3), () {
      if (open) navigator.maybePop();
    });
    await showDialog<void>(
      context: context,
      builder:
          (dialogContext) => GestureDetector(
            onTap: () => Navigator.pop(dialogContext),
            child: AlertDialog(
              backgroundColor: SnakoColors.semoule,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '#${result.number}  ·  ${_t(context, 'Change to give')}',
                    style: const TextStyle(
                      fontSize: 20,
                      color: SnakoColors.cafeNoir,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _money(context, result.change),
                    style: const TextStyle(
                      fontSize: 56,
                      color: SnakoColors.cafeNoir,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${alfOf(result.change)} ${_t(context, 'alf')}',
                    style: const TextStyle(
                      fontSize: 22,
                      color: SnakoColors.cafeNoir,
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
    open = false;
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosController>();
    final editing = pos.editing;
    final due = pos.due;
    final recent = pos.recent;

    String payLabel() {
      if (editing == null) {
        return '${_t(context, 'Pay')}  ${_money(context, due)}';
      }
      if (due > 0) {
        return '${_t(context, 'Collect the difference')}: ${_money(context, due)}';
      }
      if (due < 0) {
        return '${_t(context, 'Give back')} ${_money(context, -due)}';
      }
      return _t(context, 'Save changes');
    }

    final canPay = editing == null ? pos.lines.isNotEmpty : pos.hasChanges;

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          // Today's last orders: tap one to add or change dishes.
          if (recent.isNotEmpty)
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                children: [
                  for (final order in recent)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: editing?.id == order.id,
                        selectedColor: SnakoColors.semoule,
                        side: BorderSide(
                          color:
                              order.due > 0
                                  ? SnakoColors.harissa
                                  : Colors.transparent,
                          width: 2,
                        ),
                        label: Text(
                          '#${order.number}${order.status == PosOrderStatus.ready ? ' ✓' : ''}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color:
                                editing?.id == order.id
                                    ? SnakoColors.cafeNoir
                                    : null,
                          ),
                        ),
                        onSelected: (_) => _openOrder(pos, order),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    editing != null
                        ? '✏️ ${_t(context, 'Changing')} #${editing.number}'
                        : _t(context, 'New order'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (editing != null || pos.lines.isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(Icons.close),
                    label: Text(
                      _t(context, editing != null ? 'Stop' : 'Clear'),
                    ),
                    onPressed: () {
                      final previous = pos.lines;
                      final wasEditing = editing;
                      pos.clear();
                      setState(() => _open = null);
                      if (wasEditing == null && previous.isNotEmpty) {
                        _undoBar(pos, previous, _t(context, 'Ticket cleared'));
                      }
                    },
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                for (final (type, label) in [
                  (PosOrderType.takeaway, '🥡 ${_t(context, 'Takeaway')}'),
                  (PosOrderType.dineIn, '🍽 ${_t(context, 'Eat in')}'),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: SizedBox(
                        height: 46,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            backgroundColor:
                                pos.type == type
                                    ? SnakoColors.semoule
                                    : Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHighest,
                            foregroundColor:
                                pos.type == type
                                    ? SnakoColors.cafeNoir
                                    : Theme.of(context).colorScheme.onSurface,
                          ),
                          onPressed: () => pos.setType(type),
                          child: FittedBox(
                            child: Text(
                              label,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child:
                pos.lines.isEmpty
                    ? Center(
                      child: Text(
                        _t(context, 'Tap the dishes to add them.'),
                        style: TextStyle(color: Theme.of(context).hintColor),
                      ),
                    )
                    : ListView.builder(
                      itemCount: pos.lines.length,
                      itemBuilder: (context, index) {
                        final line = pos.lines[index];
                        final isNew =
                            editing != null && line.round > editing.rounds;
                        return Dismissible(
                          key: ValueKey(
                            '${line.itemId}-${line.round}-${line.notes.join(',')}',
                          ),
                          onDismissed: (_) {
                            final previous = pos.lines;
                            pos.setQty(index, 0);
                            setState(() => _open = null);
                            _undoBar(
                              pos,
                              previous,
                              '${_t(context, 'Removed')}: ${line.name}',
                            );
                          },
                          background: Container(
                            color: SnakoColors.harissa,
                            alignment: AlignmentDirectional.centerEnd,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: const Icon(
                              Icons.delete,
                              color: Colors.white,
                            ),
                          ),
                          child: _LineTile(
                            line: line,
                            isNew: isNew,
                            open: _open == index,
                            onTap:
                                () => setState(
                                  () => _open = _open == index ? null : index,
                                ),
                            onQty: (qty) {
                              final previous = pos.lines;
                              pos.setQty(index, qty);
                              if (qty <= 0) {
                                setState(() => _open = null);
                                _undoBar(
                                  pos,
                                  previous,
                                  '${_t(context, 'Removed')}: ${line.name}',
                                );
                              }
                            },
                            onNote: (note) {
                              pos.toggleNote(index, note);
                              setState(() => _open = null);
                            },
                          ),
                        );
                      },
                    ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      _t(context, 'Total'),
                      style: const TextStyle(fontSize: 18),
                    ),
                    const Spacer(),
                    Text(
                      _money(context, pos.total),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                if (editing != null && editing.paid > 0)
                  Text(
                    '${_t(context, 'Already paid')}: ${_money(context, editing.paid)}',
                    style: TextStyle(color: Theme.of(context).hintColor),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 68,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          due < 0 ? SnakoColors.harissa : SnakoColors.mintTea,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: canPay ? () => _pay(pos) : null,
                    child: FittedBox(
                      child: Text(
                        payLabel(),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
                if (canPay && due > 0)
                  TextButton(
                    onPressed: () => _pay(pos, later: true),
                    child: Text(_t(context, 'Pay later (table)')),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({
    required this.line,
    required this.isNew,
    required this.open,
    required this.onTap,
    required this.onQty,
    required this.onNote,
  });

  final PosLine line;
  final bool isNew;
  final bool open;
  final VoidCallback onTap;
  final ValueChanged<int> onQty;
  final ValueChanged<String> onNote;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '${line.qty} ×',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    line.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (isNew)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: SnakoColors.mintTea,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '➕ ${_t(context, 'New')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                Text(
                  _money(context, line.amount),
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
            if (line.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  line.notes.join(' · '),
                  style: const TextStyle(
                    color: SnakoColors.semoule,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (open) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  _RoundButton(
                    icon: Icons.remove,
                    onTap: () => onQty(line.qty - 1),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      '${line.qty}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  _RoundButton(
                    icon: Icons.add,
                    onTap: () => onQty(line.qty + 1),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final note in posQuickNotes)
                    FilterChip(
                      label: Text(note),
                      selected: line.notes.contains(note),
                      selectedColor: SnakoColors.semoule,
                      onSelected: (_) => onNote(note),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: IconButton.filledTonal(
        icon: Icon(icon, size: 28),
        onPressed: onTap,
      ),
    );
  }
}

/// Cash: one tap on the exact amount or on the note the customer gives.
class _PaySheet extends StatelessWidget {
  const _PaySheet({required this.due});

  final double due;

  @override
  Widget build(BuildContext context) {
    Widget cash(String label, double value, {Color? color}) {
      return SizedBox(
        width: 150,
        height: 72,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color ?? Theme.of(context).colorScheme.secondary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: () => Navigator.pop(context, value),
          child: Text(
            label,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _money(context, due),
              style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900),
            ),
            Text(
              '${alfOf(due)} ${_t(context, 'alf')}',
              style: TextStyle(
                fontSize: 18,
                color: Theme.of(context).hintColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(_t(context, 'The customer gives:')),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                cash(_t(context, 'Exact'), due, color: SnakoColors.mintTea),
                for (final note in quickCashFor(due))
                  cash('${note.round()}', note),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────── Board ──────────────────────────────

enum _Filter { all, dineIn, takeaway, online }

class _BoardView extends StatefulWidget {
  const _BoardView({required this.onEdit});

  final ValueChanged<PosOrder> onEdit;

  @override
  State<_BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<_BoardView> {
  _Filter _filter = _Filter.all;

  bool _matches(BoardEntry entry) => switch (_filter) {
    _Filter.all => true,
    _Filter.online => entry.online,
    _Filter.dineIn => entry.type == PosOrderType.dineIn,
    _Filter.takeaway => entry.type == PosOrderType.takeaway,
  };

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosController>();
    final board = pos.board;
    final shown = board.where(_matches).toList();
    final totals = dishTotals(board);

    Widget filterChip(_Filter value, String label, int count) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text('$label ($count)'),
        selected: _filter == value,
        selectedColor: SnakoColors.semoule,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: _filter == value ? SnakoColors.cafeNoir : null,
        ),
        onSelected: (_) => setState(() => _filter = value),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The same dish across all waiting orders: cook them in one go.
        if (totals.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _t(context, 'To prepare:'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                for (final dish in totals)
                  Text(
                    '${dish.key} ×${dish.value}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: SnakoColors.semoule,
                    ),
                  ),
              ],
            ),
          ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            children: [
              filterChip(_Filter.all, _t(context, 'All'), board.length),
              filterChip(
                _Filter.dineIn,
                '🟢 ${_t(context, 'Eat in')}',
                board.where((e) => e.type == PosOrderType.dineIn).length,
              ),
              filterChip(
                _Filter.takeaway,
                '🔵 ${_t(context, 'Takeaway')}',
                board.where((e) => e.type == PosOrderType.takeaway).length,
              ),
              filterChip(
                _Filter.online,
                '🟠 Snako',
                board.where((e) => e.online).length,
              ),
            ],
          ),
        ),
        Expanded(
          child:
              shown.isEmpty
                  ? Center(child: Text(_t(context, 'No orders waiting.')))
                  : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 380,
                          mainAxisExtent: 250,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: shown.length,
                    itemBuilder:
                        (context, index) => _BoardCard(
                          entry: shown[index],
                          onEdit: widget.onEdit,
                        ),
                  ),
        ),
      ],
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.entry, required this.onEdit});

  final BoardEntry entry;
  final ValueChanged<PosOrder> onEdit;

  Color get _typeColor =>
      entry.online
          ? const Color(0xFFF08A24)
          : entry.type == PosOrderType.dineIn
          ? SnakoColors.mintTea
          : const Color(0xFF3D8BFD);

  @override
  Widget build(BuildContext context) {
    final pos = context.read<PosController>();
    final now = DateTime.now();
    final minutes = now.difference(entry.createdAt).inMinutes;
    final late = now.isAfter(entry.readyBy) && entry.toPrepare;
    final counter = entry.online ? null : pos.counterOrder(entry.id);

    ({String label, VoidCallback? onTap, Color color}) action() {
      if (counter != null) {
        return counter.status == PosOrderStatus.preparing
            ? (
              label: '✓ ${_t(context, 'Ready')}',
              onTap: () => pos.setStatus(counter, PosOrderStatus.ready),
              color: SnakoColors.mintTea,
            )
            : (
              label: '🤝 ${_t(context, 'Handed over')}',
              onTap: () => pos.setStatus(counter, PosOrderStatus.done),
              color: SnakoColors.semoule,
            );
      }
      final order = pos.onlineOrder(entry.id);
      if (order == null) {
        return (label: '…', onTap: null, color: Colors.grey);
      }
      Future<void> set(OrderStatus status) async {
        try {
          await pos.setOnlineStatus(order, status);
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('$e')));
          }
        }
      }

      return switch (order.status) {
        // Accepting means choosing a driver, or sending it to all nearby.
        OrderStatus.pending => (
          label: '🛵 ${_t(context, 'Accept')}',
          onTap: () => _chooseDriver(context, order.id),
          color: SnakoColors.harissa,
        ),
        OrderStatus.confirmed => (
          label: '▶ ${_t(context, 'Start preparing')}',
          onTap: () => set(OrderStatus.preparing),
          color: SnakoColors.mintTea,
        ),
        OrderStatus.preparing => (
          label: '✓ ${_t(context, 'Ready for pickup')}',
          onTap: () => set(OrderStatus.ready),
          color: SnakoColors.mintTea,
        ),
        _ => (
          label: _t(context, 'Waiting for the driver'),
          onTap: null,
          color: Colors.grey,
        ),
      };
    }

    final button = action();
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: late ? SnakoColors.harissa : _typeColor,
          width: late ? 3 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  entry.label,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _typeColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    entry.online
                        ? _t(context, 'Delivery')
                        : entry.type == PosOrderType.dineIn
                        ? _t(context, 'Eat in')
                        : _t(context, 'Takeaway'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '⏱ $minutes ${_t(context, 'min')}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: late ? SnakoColors.harissa : null,
                  ),
                ),
                if (counter != null)
                  IconButton(
                    tooltip: _t(context, 'Change this order'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit),
                    onPressed: () => onEdit(counter),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView(
                children: [
                  for (final line in entry.lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            if (line.round > 0)
                              const TextSpan(
                                text: '➕ ',
                                style: TextStyle(color: SnakoColors.mintTea),
                              ),
                            TextSpan(
                              text: '${line.qty} × ${line.name}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (line.notes.isNotEmpty)
                              TextSpan(
                                text: '  ⚠ ${line.notes.join(' · ')}',
                                style: const TextStyle(
                                  color: SnakoColors.semoule,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (entry.online) _DriverLine(order: pos.onlineOrder(entry.id)),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: button.color,
                  foregroundColor: Colors.white,
                ),
                onPressed: button.onTap,
                child: Text(
                  button.label,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Accepting a Snako order: one driver the store picks, or every driver
/// nearby (the first to accept takes it). Both accept the order.
Future<void> _chooseDriver(BuildContext context, String orderId) async {
  // Multi-store cart, not the first store: accept only, no driver to pick.
  if (await acceptGroupFollower(context, orderId)) return;
  if (!context.mounted) return;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder:
        (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _t(context, 'Choose a driver'),
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.person_add),
                    label: Text(_t(context, 'Assign Driver')),
                    onPressed: () {
                      Navigator.pop(sheet);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AssignDriverScreen(orderId: orderId),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                NearbyDriversButton(
                  orderId: orderId,
                  filled: true,
                  onSent: (_) {
                    if (Navigator.of(sheet).canPop()) Navigator.pop(sheet);
                  },
                ),
              ],
            ),
          ),
        ),
  );
}

/// Under a Snako order on the board: who delivers it, or how to find a
/// driver, and the pickup code once a driver has it.
class _DriverLine extends StatelessWidget {
  const _DriverLine({required this.order});

  final Order? order;

  @override
  Widget build(BuildContext context) {
    final order = this.order;
    if (order == null || order.status == OrderStatus.pending) {
      return const SizedBox.shrink();
    }
    Widget line(Widget child) =>
        Padding(padding: const EdgeInsets.only(bottom: 6), child: child);
    if (order.driverId != null) {
      return line(
        OutlinedButton.icon(
          icon: const Icon(Icons.qr_code_2),
          label: Text(_t(context, 'Pickup code')),
          onPressed:
              () => HandoverCodeSheet.show(
                context,
                orderId: order.id,
                stage: HandoverStage.pickup,
              ),
        ),
      );
    }
    if (order.pendingDriverId != null || order.driverBroadcastAt != null) {
      return line(
        Text(
          _t(
            context,
            order.pendingDriverId != null
                ? 'Waiting for the driver to accept'
                : 'Sent to nearby drivers: the first to accept takes it.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: SnakoColors.semoule,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    return line(
      OutlinedButton.icon(
        icon: const Icon(Icons.delivery_dining),
        label: Text(_t(context, 'Choose a driver')),
        onPressed: () => _chooseDriver(context, order.id),
      ),
    );
  }
}
