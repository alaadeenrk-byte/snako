import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import '../pos/pos_models.dart' show algeriaDayKey;
import '../providers/auth_provider.dart';
import 'owner_controller.dart';
import 'owner_models.dart';

String _t(BuildContext context, String text) =>
    AppStrings.translate(context, text);
String _money(num v) => Formatters.formatPrice(v.toDouble());
double? _number(String text) =>
    double.tryParse(text.replaceAll(',', '.').replaceAll(' ', '').trim());

const _gap = 12.0;

/// Owner mode: the store's books (purchases and stock, daily money, workers,
/// supplier debts, reports, zakat), behind the owner PIN.
///
/// Layout by screen size: phones get one column and a bottom navigation
/// bar; tablets and computers get a side rail, two columns and grids.
class OwnerScreen extends StatelessWidget {
  const OwnerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<AuthProvider, String?>((a) => a.user?.id);
    if (uid == null) return const Scaffold();
    return ChangeNotifierProvider(
      create: (_) => OwnerController(uid),
      child: const _OwnerShell(),
    );
  }
}

class _OwnerShell extends StatefulWidget {
  const _OwnerShell();

  @override
  State<_OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<_OwnerShell> {
  int _tab = 0;

  static const _pages = <Widget>[
    _TodayTab(),
    _PurchasesTab(),
    _WorkersTab(),
    _ReportsTab(),
    _ZakatTab(),
  ];

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    if (!owner.unlocked) return const _PinGate();
    final size = context.screenSize;
    final destinations = [
      (Icons.today_outlined, Icons.today, 'Today'),
      (Icons.inventory_2_outlined, Icons.inventory_2, 'Purchases & stock'),
      (Icons.groups_outlined, Icons.groups, 'Workers'),
      (Icons.bar_chart_outlined, Icons.bar_chart, 'Reports'),
      (Icons.volunteer_activism_outlined, Icons.volunteer_activism, 'Zakat'),
    ];
    final body = Column(
      children: [
        if (owner.wrongTriesWarning > 0)
          MaterialBanner(
            backgroundColor: SnakoColors.harissa.withValues(alpha: .12),
            leading: const Icon(
              Icons.warning_amber_rounded,
              color: SnakoColors.harissa,
            ),
            content: Text(
              '${owner.wrongTriesWarning} ${_t(context, 'wrong PIN tries since you last opened owner mode. If it was not you, change your PIN.')}',
            ),
            actions: [
              TextButton(
                onPressed: () => _changePin(context),
                child: Text(_t(context, 'Change PIN')),
              ),
              TextButton(
                onPressed: owner.dismissWarning,
                child: Text(_t(context, 'OK')),
              ),
            ],
          ),
        if (owner.error != null)
          MaterialBanner(
            content: Text(
              owner.error!.contains('permission-denied')
                  ? _t(context, 'Owner mode was locked. Enter your PIN again.')
                  : owner.error!,
            ),
            actions: [
              TextButton(
                onPressed: owner.lock,
                child: Text(_t(context, 'Lock')),
              ),
            ],
          ),
        Expanded(child: IndexedStack(index: _tab, children: _pages)),
      ],
    );
    final appBar = AppBar(
      title: Text(_t(context, 'Owner mode')),
      actions: [
        IconButton(
          tooltip: _t(context, 'Change PIN'),
          icon: const Icon(Icons.password),
          onPressed: () => _changePin(context),
        ),
        IconButton(
          tooltip: _t(context, 'Lock'),
          icon: const Icon(Icons.lock_outline),
          onPressed: () async {
            await owner.lock();
            if (context.mounted) Navigator.of(context).maybePop();
          },
        ),
      ],
    );
    if (size == ScreenSize.compact) {
      return Scaffold(
        appBar: appBar,
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            for (final d in destinations)
              NavigationDestination(
                icon: Icon(d.$1),
                selectedIcon: Icon(d.$2),
                label: _t(
                  context,
                  d.$3 == 'Purchases & stock' ? 'Purchases' : d.$3,
                ),
              ),
          ],
        ),
      );
    }
    final extended = size.index >= ScreenSize.expanded.index;
    return Scaffold(
      appBar: appBar,
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            extended: extended,
            minExtendedWidth: 200,
            labelType:
                extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
            destinations: [
              for (final d in destinations)
                NavigationRailDestination(
                  icon: Icon(d.$1),
                  selectedIcon: Icon(d.$2),
                  label: Text(
                    _t(
                      context,
                      !extended && d.$3 == 'Purchases & stock'
                          ? 'Purchases'
                          : d.$3,
                    ),
                  ),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ],
      ),
    );
  }
}

// ─── Layout helpers ───

/// A scrolling page whose content stays readable on very wide screens.
class _Page extends StatelessWidget {
  const _Page({required this.children, this.bottom = 24});
  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final side = math.max(12.0, (box.maxWidth - 1400) / 2);
        return ListView(
          padding: EdgeInsets.fromLTRB(side, 12, side, bottom),
          children: children,
        );
      },
    );
  }
}

/// Two columns side by side when there is room, else one under the other.
class _Split extends StatelessWidget {
  const _Split({
    required this.start,
    required this.end,
    this.startFlex = 1,
    this.endFlex = 1,
  });
  final List<Widget> start;
  final List<Widget> end;
  final int startFlex;
  final int endFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 840) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...start, ...end],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: startFlex,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: start,
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(
              flex: endFlex,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: end,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Tiles of at least [minTileWidth], as many per row as fit.
class _Grid extends StatelessWidget {
  const _Grid({required this.children, this.minTileWidth = 340});
  final List<Widget> children;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cols = math.max(
          1,
          ((box.maxWidth + _gap) / (minTileWidth + _gap)).floor(),
        );
        final width = (box.maxWidth - _gap * (cols - 1)) / cols;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final c in children) SizedBox(width: width, child: c),
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.trailing});
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: _gap),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _t(context, title),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.bold = false, this.color});
  final String label;
  final double value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      fontSize: bold ? 17 : 15,
      color: color,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(_t(context, label), style: style)),
          Text(_money(value), style: style),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(
      _t(context, text),
      textAlign: TextAlign.center,
      style: TextStyle(color: Theme.of(context).hintColor),
    ),
  );
}

/// A bottom sheet that does not stretch across a wide screen.
Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: builder,
    );

Future<bool> _confirm(BuildContext context, String title, String body) async {
  final yes = await showDialog<bool>(
    context: context,
    builder:
        (dialog) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(_t(context, 'Cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SnakoColors.harissa,
              ),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(_t(context, 'Yes')),
            ),
          ],
        ),
  );
  return yes == true;
}

/// Asks for an amount in DA; null when cancelled.
Future<double?> _askAmount(
  BuildContext context, {
  required String title,
  String label = 'Amount (DA)',
  double? initial,
  String? help,
}) {
  final c = TextEditingController(
    text: initial == null || initial == 0 ? '' : initial.toStringAsFixed(0),
  );
  return showDialog<double>(
    context: context,
    builder:
        (dialog) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (help != null) ...[Text(help), const SizedBox(height: 8)],
              TextField(
                controller: c,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onSubmitted: (v) => Navigator.pop(dialog, _number(v) ?? 0),
                decoration: InputDecoration(
                  labelText: _t(context, label),
                  suffixText: 'DA',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(_t(context, 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, _number(c.text) ?? 0),
              child: Text(_t(context, 'Save')),
            ),
          ],
        ),
  );
}

void _snack(BuildContext context, String text) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(_t(context, text))));

// ─── PIN ───

Future<String?> _askPin(BuildContext context, String title) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder:
        (dialog) => AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, letterSpacing: 8),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(hintText: _t(context, '4 to 6 digits')),
            onSubmitted: (v) => Navigator.pop(dialog, v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(_t(context, 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, controller.text),
              child: Text(_t(context, 'OK')),
            ),
          ],
        ),
  );
}

Future<void> _changePin(BuildContext context) async {
  final owner = context.read<OwnerController>();
  final messenger = ScaffoldMessenger.of(context);
  final current = await _askPin(context, _t(context, 'Current PIN'));
  if (current == null || !context.mounted) return;
  final pin = await _askPin(context, _t(context, 'New PIN'));
  if (pin == null || !context.mounted) return;
  final again = await _askPin(context, _t(context, 'Repeat the new PIN'));
  if (again == null || !context.mounted) return;
  if (pin.length < 4 || pin != again) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          _t(
            context,
            pin.length < 4
                ? 'The PIN must be 4 to 6 digits.'
                : 'The two PINs are different.',
          ),
        ),
      ),
    );
    return;
  }
  String text(String s) => _t(context, s);
  try {
    await owner.createPin(pin, currentPin: current);
    owner.dismissWarning();
    messenger.showSnackBar(SnackBar(content: Text(text('Owner PIN saved.'))));
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(text('${(e as dynamic).message ?? e}'))),
    );
  }
}

class _PinGate extends StatefulWidget {
  const _PinGate();

  @override
  State<_PinGate> createState() => _PinGateState();
}

class _PinGateState extends State<_PinGate> {
  final _pin = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _open(OwnerController owner, bool hasPin) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!hasPin) {
        if (_pin.text.length < 4 || _pin.text != _again.text) {
          setState(
            () =>
                _error =
                    _pin.text.length < 4
                        ? _t(context, 'The PIN must be 4 to 6 digits.')
                        : _t(context, 'The two PINs are different.'),
          );
          return;
        }
        await owner.createPin(_pin.text);
      }
      final error = await owner.unlock(_pin.text);
      if (mounted && error != null) {
        _pin.clear();
        setState(() => _error = _t(context, error));
      }
    } catch (e) {
      if (mounted) setState(() => _error = '${(e as dynamic).message ?? e}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The cashier may know the store password, so only the Snako team can
  /// remove a forgotten PIN (the books are kept).
  void _forgot() => showDialog<void>(
    context: context,
    builder:
        (dialog) => AlertDialog(
          title: Text(_t(context, 'Forgot your owner PIN?')),
          content: Text(
            _t(
              context,
              'Contact the Snako team: after checking it is you, they remove the old PIN. Your books are kept, and you create a new PIN here.',
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(_t(context, 'OK')),
            ),
          ],
        ),
  );

  @override
  Widget build(BuildContext context) {
    final owner = context.read<OwnerController>();
    return Scaffold(
      appBar: AppBar(title: Text(_t(context, 'Owner mode'))),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream:
            FirebaseFirestore.instance
                .collection('restaurants')
                .doc(owner.uid)
                .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final hasPin = snapshot.data!.data()?['ownerPinSet'] == true;
          InputDecoration deco(String label) => InputDecoration(
            labelText: _t(context, label),
            border: const OutlineInputBorder(),
            counterText: '',
          );
          const pinStyle = TextStyle(fontSize: 26, letterSpacing: 10);
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.lock,
                          size: 56,
                          color: SnakoColors.semoule,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _t(
                            context,
                            hasPin
                                ? 'Enter your owner PIN'
                                : 'Create your owner PIN. Only you should know it: the cashier cannot open owner mode.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _pin,
                          autofocus: true,
                          obscureText: true,
                          maxLength: 6,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: pinStyle,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: deco(hasPin ? 'PIN' : 'New PIN'),
                          onSubmitted:
                              (_) => hasPin ? _open(owner, hasPin) : null,
                        ),
                        if (!hasPin) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _again,
                            obscureText: true,
                            maxLength: 6,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: pinStyle,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: deco('Repeat the new PIN'),
                            onSubmitted: (_) => _open(owner, hasPin),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: SnakoColors.harissa),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed: _busy ? null : () => _open(owner, hasPin),
                          icon:
                              _busy
                                  ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : const Icon(Icons.lock_open),
                          label: Text(
                            _t(context, hasPin ? 'Open' : 'Save PIN and open'),
                          ),
                        ),
                        if (hasPin)
                          TextButton(
                            onPressed: _forgot,
                            child: Text(_t(context, 'Forgot PIN?')),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─── Day picker ───

class _DayBar extends StatelessWidget {
  const _DayBar({this.trailing});
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final p = owner.dayKey.split('-').map(int.parse).toList();
    final day = DateTime(p[0], p[1], p[2]);
    final isToday = owner.dayKey == algeriaDayKey(DateTime.now());
    void go(int delta) => owner.setDay(
      algeriaDayKey(DateTime(day.year, day.month, day.day + delta, 12)),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: _gap),
      child: Row(
        children: [
          IconButton(
            tooltip: _t(context, 'Previous day'),
            icon: const Icon(Icons.chevron_left),
            onPressed: () => go(-1),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: day,
                  firstDate: DateTime(2024),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  owner.setDay(
                    algeriaDayKey(
                      DateTime(picked.year, picked.month, picked.day, 12),
                    ),
                  );
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Text(
                      isToday ? _t(context, 'Today') : owner.dayKey,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${HijriDate.fromGregorian(day)} · ${owner.dayKey}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isToday)
            TextButton(
              onPressed: () => owner.setDay(algeriaDayKey(DateTime.now())),
              child: Text(_t(context, 'Today')),
            ),
          IconButton(
            tooltip: _t(context, 'Next day'),
            icon: const Icon(Icons.chevron_right),
            onPressed: isToday ? null : () => go(1),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ─── Entries ───

/// Adds or edits one entry (purchase, expense, income or supplier payment).
Future<void> _editEntry(
  BuildContext context, {
  required EntryKind kind,
  required String category,
  String unit = '',
  OwnerEntry? editing,
}) async {
  final owner = context.read<OwnerController>();
  final amount = TextEditingController(
    text: editing == null ? '' : editing.amount.toStringAsFixed(0),
  );
  final qty = TextEditingController(
    text: editing == null || editing.qty == 0 ? '' : _formatQty(editing.qty),
  );
  final note = TextEditingController(text: editing?.label ?? '');
  final supplier = TextEditingController(text: editing?.supplier ?? '');
  var onCredit = editing?.onCredit ?? false;
  String? error;
  String? supplierError;
  final suppliers = {
    for (final e in owner.debtEntries)
      if (e.supplier.isNotEmpty) e.supplier,
  }.take(8);
  final result = await _sheet<String>(
    context,
    (sheet) => StatefulBuilder(
      builder:
          (sheet, setSheet) => Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              16 + MediaQuery.of(sheet).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _t(context, category),
                    style: Theme.of(sheet).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (kind == EntryKind.purchase) ...[
                    TextField(
                      controller: qty,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: _t(context, 'Quantity'),
                        suffixText: _t(context, unit),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: amount,
                    autofocus: editing == null,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _t(
                        context,
                        kind == EntryKind.purchase
                            ? 'Total price (DA)'
                            : 'Amount (DA)',
                      ),
                      errorText: error == null ? null : _t(context, error!),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (kind == EntryKind.purchase) ...[
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: onCredit,
                      onChanged: (v) => setSheet(() => onCredit = v),
                      title: Text(_t(context, 'Not paid yet (credit)')),
                      subtitle: Text(
                        _t(
                          context,
                          'The supplier is paid later; the money stays in the drawer until then.',
                        ),
                      ),
                    ),
                  ],
                  if (onCredit || kind == EntryKind.debtPayment) ...[
                    TextField(
                      controller: supplier,
                      decoration: InputDecoration(
                        labelText: _t(context, 'Supplier'),
                        errorText:
                            supplierError == null
                                ? null
                                : _t(context, supplierError!),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    if (suppliers.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final s in suppliers)
                            ActionChip(
                              label: Text(s),
                              onPressed:
                                  () => setSheet(() => supplier.text = s),
                            ),
                        ],
                      ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: note,
                    decoration: InputDecoration(
                      labelText: _t(context, 'Note (optional)'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (editing != null) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: SnakoColors.harissa,
                              minimumSize: const Size.fromHeight(50),
                            ),
                            icon: const Icon(Icons.delete_outline),
                            label: Text(_t(context, 'Delete')),
                            onPressed: () => Navigator.pop(sheet, 'delete'),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                          onPressed: () {
                            final value = _number(amount.text);
                            final noSupplier =
                                onCredit && supplier.text.trim().isEmpty;
                            setSheet(() {
                              error =
                                  value == null || value <= 0
                                      ? 'Enter the price.'
                                      : null;
                              supplierError =
                                  noSupplier
                                      ? 'Write the supplier name.'
                                      : null;
                            });
                            if (error != null || noSupplier) return;
                            Navigator.pop(sheet, 'save');
                          },
                          child: Text(_t(context, 'Save')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    ),
  );
  if (!context.mounted || result == null) return;
  if (result == 'delete' && editing != null) {
    await _deleteEntry(context, editing);
    return;
  }
  await owner.saveEntry(
    editing: editing,
    kind: kind,
    category: category,
    amount: _number(amount.text) ?? 0,
    label: note.text.trim(),
    qty: _number(qty.text) ?? 0,
    unit: unit,
    onCredit: onCredit,
    supplier: supplier.text,
  );
  if (context.mounted) _snack(context, 'Saved');
}

Future<void> _deleteEntry(BuildContext context, OwnerEntry e) async {
  final owner = context.read<OwnerController>();
  final ok = await _confirm(
    context,
    '${_t(context, 'Delete')} ${_t(context, e.category)} · ${_money(e.amount)}?',
    _t(context, 'This record will be removed from the books.'),
  );
  if (ok) await owner.deleteEntry(e);
}

Future<void> _pickCategory(BuildContext context, EntryKind kind) async {
  final cats =
      kind == EntryKind.income
          ? const ['Catering', 'Other']
          : expenseCategories;
  final cat = await _sheet<String>(
    context,
    (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in cats)
              ActionChip(
                padding: const EdgeInsets.all(10),
                label: Text(_t(context, c)),
                onPressed: () => Navigator.pop(sheet, c),
              ),
          ],
        ),
      ),
    ),
  );
  if (cat != null && context.mounted) {
    await _editEntry(context, kind: kind, category: cat);
  }
}

String _unitOf(String category) =>
    purchaseCategories
        .firstWhere(
          (c) => c.name == category,
          orElse: () => (name: category, unit: ''),
        )
        .unit;

void _openEntry(BuildContext context, OwnerEntry e) => _editEntry(
  context,
  kind: e.kind,
  category: e.category,
  unit: e.unit.isEmpty ? _unitOf(e.category) : e.unit,
  editing: e,
);

class _EntryTile extends StatelessWidget {
  const _EntryTile(this.entry);
  final OwnerEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final incoming = e.kind == EntryKind.income;
    final details = [
      if (e.qty > 0) '${_formatQty(e.qty)} ${_t(context, e.unit)}',
      if (e.onCredit) '${_t(context, 'Credit')}: ${e.supplier}',
      if (e.kind == EntryKind.debtPayment) e.supplier,
      if (e.label.isNotEmpty) e.label,
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => _openEntry(context, e),
      leading: CircleAvatar(
        backgroundColor: (incoming ? SnakoColors.mintTea : SnakoColors.harissa)
            .withValues(alpha: .15),
        child: Icon(
          switch (e.kind) {
            EntryKind.income => Icons.arrow_downward,
            EntryKind.purchase => Icons.shopping_basket_outlined,
            EntryKind.debtPayment => Icons.handshake_outlined,
            EntryKind.expense => Icons.arrow_upward,
          },
          color: incoming ? SnakoColors.mintTea : SnakoColors.harissa,
          size: 20,
        ),
      ),
      title: Text(_t(context, e.category)),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _money(e.amount),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          IconButton(
            tooltip: _t(context, 'Delete'),
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: () => _deleteEntry(context, e),
          ),
        ],
      ),
    );
  }
}

// ─── Today ───

String _dayReport(BuildContext context, OwnerController owner) {
  final d = owner.today;
  String line(String label, num v) => '${_t(context, label)}: ${_money(v)}';
  return [
    '${_t(context, 'Day report')} ${owner.dayKey}',
    line('Counter sales', d.counterSales),
    line('Snako orders', d.snakoSales),
    if (d.otherIncome > 0) line('Other income', d.otherIncome),
    line('Purchases', d.purchases),
    line('Expenses', d.expenses),
    line("Workers' pay", d.wages),
    line('Net profit of the day', d.netProfit),
    line('Cash expected in the drawer', d.cashLeft),
    if (d.cashCounted != null) line('Counted', d.cashCounted!),
  ].join('\n');
}

class _TodayTab extends StatelessWidget {
  const _TodayTab();

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final day = owner.today;
    final profit = day.netProfit;
    final working = owner.workers.where((w) => w.worksOn(owner.dayKey));
    final records =
        owner.dayEntries.where((e) => e.kind != EntryKind.purchase).toList();
    final unpaidWages = day.wages - day.cashWages;
    final diff = day.drawerDifference;
    return _Page(
      children: [
        _DayBar(
          trailing: IconButton(
            tooltip: _t(context, 'Copy the day report'),
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: _dayReport(context, owner)),
              );
              if (context.mounted) {
                _snack(context, 'Report copied: paste it in WhatsApp or SMS.');
              }
            },
          ),
        ),
        _Split(
          startFlex: 3,
          endFlex: 2,
          start: [
            Card(
              margin: const EdgeInsets.only(bottom: _gap),
              color: (profit >= 0 ? SnakoColors.mintTea : SnakoColors.harissa)
                  .withValues(alpha: .18),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(_t(context, 'Net profit of the day')),
                    const SizedBox(height: 4),
                    FittedBox(
                      child: Text(
                        _money(profit),
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          color:
                              profit >= 0
                                  ? SnakoColors.mintTea
                                  : SnakoColors.harissa,
                        ),
                      ),
                    ),
                    Text(
                      '${_t(context, 'Cash expected in the drawer')}: ${_money(day.cashLeft)}',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            _Grid(
              minTileWidth: 270,
              children: [
                _Section(
                  title: 'Cash in',
                  trailing: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(_t(context, 'Add income')),
                    onPressed: () => _pickCategory(context, EntryKind.income),
                  ),
                  children: [
                    _Row('Counter sales', day.counterSales),
                    _Row('Snako orders', day.snakoSales),
                    _Row('Other income', day.otherIncome),
                    const Divider(),
                    _Row(
                      'Total in',
                      day.cashIn,
                      bold: true,
                      color: SnakoColors.mintTea,
                    ),
                  ],
                ),
                _Section(
                  title: 'Costs',
                  trailing: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(_t(context, 'Add expense')),
                    onPressed: () => _pickCategory(context, EntryKind.expense),
                  ),
                  children: [
                    _Row('Purchases', day.purchases),
                    _Row('Expenses', day.expenses),
                    _Row("Workers' pay", day.wages),
                    const Divider(),
                    _Row(
                      'Total out',
                      day.costs,
                      bold: true,
                      color: SnakoColors.harissa,
                    ),
                  ],
                ),
              ],
            ),
            _Section(
              title: 'The drawer',
              children: [
                _Row('Total in', day.cashIn),
                _Row('Paid in cash', -day.cashOut),
                if (day.creditPurchases > 0)
                  _Hint(
                    '${_t(context, 'Bought on credit (not paid yet)')}: ${_money(day.creditPurchases)}',
                  ),
                if (unpaidWages > 0)
                  _Hint(
                    '${_t(context, 'Pay of workers paid later')}: ${_money(unpaidWages)}',
                  ),
                if (day.advances > 0)
                  _Hint(
                    '${_t(context, 'Advances to workers')}: ${_money(day.advances)}',
                  ),
                if (day.workerPaid > 0)
                  _Hint(
                    '${_t(context, 'Pay handed to workers')}: ${_money(day.workerPaid)}',
                  ),
                if (day.debtPaid > 0)
                  _Hint(
                    '${_t(context, 'Paid to suppliers')}: ${_money(day.debtPaid)}',
                  ),
                const Divider(),
                _Row('Cash expected in the drawer', day.cashLeft, bold: true),
                if (diff != null) ...[
                  _Row('Counted', day.cashCounted!),
                  _Row(
                    diff < 0
                        ? 'Missing'
                        : diff > 0
                        ? 'Extra'
                        : 'Matches',
                    diff.abs(),
                    bold: true,
                    color: diff < 0 ? SnakoColors.harissa : SnakoColors.mintTea,
                  ),
                ],
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.calculate_outlined),
                  label: Text(
                    _t(
                      context,
                      diff == null ? 'Count the drawer' : 'Count again',
                    ),
                  ),
                  onPressed: () async {
                    final v = await _askAmount(
                      context,
                      title: _t(context, 'Count the drawer'),
                      label: 'Cash counted in the drawer',
                      initial: day.cashCounted,
                      help: _t(
                        context,
                        'Count the money in the drawer at closing. Leave empty to remove the count.',
                      ),
                    );
                    if (v != null) await owner.setCashCounted(v > 0 ? v : null);
                  },
                ),
              ],
            ),
            _Section(
              title: "This day's records",
              children: [
                if (records.isEmpty)
                  const _Empty(
                    'No income or expense yet. Purchases are in the Purchases tab.',
                  ),
                for (final e in records) _EntryTile(e),
              ],
            ),
          ],
          end: [
            _Section(
              title: 'Workers today',
              children: [
                if (working.isEmpty)
                  const _Empty('Add your workers in the Workers tab.'),
                for (final w in working) _AttendanceRow(worker: w),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 12, bottom: 2),
    child: Text('• $text', style: Theme.of(context).textTheme.bodySmall),
  );
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({required this.worker});
  final OwnerWorker worker;

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final now = owner.dayBook.of(worker.id);
    final advance = owner.dayBook.advances[worker.id] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  worker.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(_money(wageFor(worker, now))),
            ],
          ),
          const SizedBox(height: 4),
          SegmentedButton<Attendance>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: Attendance.present,
                label: Text(_t(context, 'Present')),
              ),
              ButtonSegment(
                value: Attendance.half,
                label: Text(_t(context, 'Half day')),
              ),
              ButtonSegment(
                value: Attendance.absent,
                label: Text(_t(context, 'Absent')),
              ),
            ],
            selected: {now},
            onSelectionChanged: (s) => owner.setAttendance(worker.id, s.first),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: Text(
                advance > 0
                    ? '${_t(context, 'Advance')}: ${_money(advance)}'
                    : _t(context, 'Give an advance'),
              ),
              onPressed: () async {
                final value = await _askAmount(
                  context,
                  title: '${_t(context, 'Advance')} · ${worker.name}',
                  label: 'Amount (DA), 0 to remove',
                  initial: advance,
                );
                if (value != null) await owner.setAdvance(worker.id, value);
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Purchases and stock ───

class _PurchasesTab extends StatelessWidget {
  const _PurchasesTab();

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final purchases =
        owner.dayEntries.where((e) => e.kind == EntryKind.purchase).toList();
    final total = purchases.fold(0.0, (t, e) => t + e.amount);
    final stockOf = {for (final s in owner.stock) s.name: s};
    return _Page(
      children: [
        const _DayBar(),
        _Split(
          startFlex: 3,
          endFlex: 2,
          start: [
            _Section(
              title: 'What did you buy? Tap an item.',
              children: [
                _Grid(
                  minTileWidth: 104,
                  children: [
                    for (final c in purchaseCategories)
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(64),
                          padding: const EdgeInsets.all(6),
                        ),
                        onPressed:
                            () => _editEntry(
                              context,
                              kind: EntryKind.purchase,
                              category: c.name,
                              unit: c.unit,
                            ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _t(context, c.name),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if ((stockOf[c.name]?.qty ?? 0) > 0)
                              Text(
                                '${_formatQty(stockOf[c.name]!.qty)} ${_t(context, c.unit)}',
                                style: const TextStyle(fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
            _Section(
              title: "This day's purchases",
              trailing: Text(
                _money(total),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
              children: [
                if (purchases.isEmpty) const _Empty('Nothing bought yet.'),
                for (final e in purchases) _EntryTile(e),
              ],
            ),
          ],
          end: const [_DebtsCard(), _StockCard()],
        ),
      ],
    );
  }
}

String _formatQty(double q) =>
    q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toStringAsFixed(2);

class _StockCard extends StatelessWidget {
  const _StockCard();

  Future<void> _count(BuildContext context, StockItem item) async {
    final owner = context.read<OwnerController>();
    final c = TextEditingController(
      text: item.qty > 0 ? _formatQty(item.qty) : '',
    );
    final qty = await showDialog<double>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            title: Text('${_t(context, 'Count')} · ${_t(context, item.name)}'),
            content: TextField(
              controller: c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _t(context, 'How much is left now?'),
                suffixText: _t(context, item.unit),
                border: const OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(_t(context, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, _number(c.text) ?? 0),
                child: Text(_t(context, 'Save')),
              ),
            ],
          ),
    );
    if (qty != null) await owner.countStock(item.name, qty, item.unit);
  }

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    return _Section(
      title: 'Stock',
      trailing: Text(
        _money(owner.stockValue),
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      children: [
        Text(
          _t(
            context,
            'Last count plus what you bought since. Tap an item to count what is left.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (owner.stock.isEmpty)
          const _Empty(
            'Stock appears here when you record purchases with a quantity.',
          ),
        for (final s in owner.stock)
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => _count(context, s),
            title: Text(_t(context, s.name)),
            subtitle: Text(
              s.countedOn == null
                  ? _t(context, 'Not counted yet')
                  : '${_t(context, 'Counted on')} ${s.countedOn}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_formatQty(math.max(0, s.qty))} ${_t(context, s.unit)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.edit_note),
              ],
            ),
          ),
      ],
    );
  }
}

class _DebtsCard extends StatelessWidget {
  const _DebtsCard();

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final debts = owner.supplierDebts;
    return _Section(
      title: 'Debts to suppliers',
      trailing: Text(
        _money(owner.totalDebts),
        style: TextStyle(
          fontWeight: FontWeight.w900,
          color: owner.totalDebts > 0 ? SnakoColors.harissa : null,
        ),
      ),
      children: [
        if (debts.isEmpty)
          const _Empty(
            'No debts. When you buy on credit, the supplier appears here.',
          ),
        for (final d in debts.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(child: Icon(Icons.storefront)),
            title: Text(d.key),
            subtitle: Text(
              d.value < 0
                  ? _t(context, 'You paid more than you owe')
                  : _t(context, 'Still to pay'),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _money(d.value),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 6),
                if (d.value > 0)
                  FilledButton.tonal(
                    onPressed: () async {
                      final v = await _askAmount(
                        context,
                        title: '${_t(context, 'Pay')} · ${d.key}',
                        initial: d.value,
                        help:
                            '${_t(context, 'Still to pay')}: ${_money(d.value)}',
                      );
                      if (v != null && v > 0) {
                        await owner.payDebt(d.key, v);
                        if (context.mounted) _snack(context, 'Saved');
                      }
                    },
                    child: Text(_t(context, 'Pay')),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// ─── Workers ───

class _WorkersTab extends StatefulWidget {
  const _WorkersTab();

  @override
  State<_WorkersTab> createState() => _WorkersTabState();
}

class _WorkersTabState extends State<_WorkersTab> {
  Future<Map<String, WorkerBalance>>? _month;
  String? _key;

  void _load(OwnerController owner) {
    final b = owner.dayBook;
    final key = [
      owner.dayKey,
      for (final w in owner.workers)
        '${w.id}${w.dailyPay}${w.paidDaily}${w.active}',
      b.attendance,
      b.advances,
      b.payments,
    ].join('|');
    if (key == _key) return;
    _key = key;
    _month = owner.loadWorkerMonth();
  }

  Future<void> _edit(BuildContext context, [OwnerWorker? worker]) async {
    final owner = context.read<OwnerController>();
    final name = TextEditingController(text: worker?.name ?? '');
    final pay = TextEditingController(
      text: worker == null ? '' : worker.dailyPay.toStringAsFixed(0),
    );
    var paidDaily = worker?.paidDaily ?? true;
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dialog) => StatefulBuilder(
            builder:
                (dialog, setDialog) => AlertDialog(
                  title: Text(
                    _t(
                      context,
                      worker == null ? 'Add a worker' : 'Edit worker',
                    ),
                  ),
                  content: SizedBox(
                    width: 380,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: name,
                          autofocus: true,
                          decoration: InputDecoration(
                            labelText: _t(context, 'Name'),
                          ),
                        ),
                        TextField(
                          controller: pay,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: _t(context, 'Daily pay (DA)'),
                            errorText:
                                error == null ? null : _t(context, error!),
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: paidDaily,
                          onChanged: (v) => setDialog(() => paidDaily = v),
                          title: Text(_t(context, 'Paid every day in cash')),
                          subtitle: Text(
                            _t(
                              context,
                              paidDaily
                                  ? 'The pay leaves the drawer each day.'
                                  : 'The pay adds up; you pay it later (week or month).',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: Text(_t(context, 'Cancel')),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (name.text.trim().isEmpty ||
                            _number(pay.text) == null) {
                          setDialog(
                            () => error = 'Write the name and the daily pay.',
                          );
                          return;
                        }
                        Navigator.pop(dialog, true);
                      },
                      child: Text(_t(context, 'Save')),
                    ),
                  ],
                ),
          ),
    );
    if (ok == true) {
      await owner.saveWorker(
        id: worker?.id,
        name: name.text,
        dailyPay: _number(pay.text)!,
        paidDaily: paidDaily,
      );
    }
  }

  Future<void> _pay(
    BuildContext context,
    OwnerWorker w,
    WorkerBalance? balance,
  ) async {
    final owner = context.read<OwnerController>();
    final already = owner.dayBook.payments[w.id] ?? 0;
    final owed = math.max(0.0, balance?.owed ?? 0);
    final v = await _askAmount(
      context,
      title: '${_t(context, 'Pay')} · ${w.name}',
      label: 'Paid on this day (total)',
      initial: already + owed,
      help: '${_t(context, 'Owed to the worker')}: ${_money(owed)}',
    );
    if (v != null) await owner.setWorkerPayment(w.id, v);
  }

  Widget _card(BuildContext context, OwnerWorker w, WorkerBalance? b) {
    final owner = context.read<OwnerController>();
    final owed = b?.owed ?? 0;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(child: Icon(Icons.person)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '${_t(context, 'Daily pay')}: ${_money(w.dailyPay)} · ${_t(context, w.paidDaily ? 'paid every day' : 'paid later')}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _t(context, 'Edit worker'),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(context, w),
                ),
                IconButton(
                  tooltip: _t(context, 'Remove'),
                  icon: const Icon(Icons.person_remove_outlined),
                  onPressed: () async {
                    final yes = await _confirm(
                      context,
                      '${_t(context, 'Remove')} ${w.name}?',
                      _t(
                        context,
                        'Past days keep their pay in the reports. From today this worker is not paid.',
                      ),
                    );
                    if (yes) await owner.removeWorker(w.id);
                  },
                ),
              ],
            ),
            const Divider(),
            Text(
              _t(context, 'This month'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            if (b == null)
              const LinearProgressIndicator()
            else ...[
              _TextRow(
                'Days worked',
                b.daysWorked == b.daysWorked.roundToDouble()
                    ? b.daysWorked.toStringAsFixed(0)
                    : b.daysWorked.toStringAsFixed(1),
              ),
              _Row('Earned', b.earned),
              if (b.advances > 0) _Row('Advances', b.advances),
              if (b.paid > 0) _Row('Pay handed over', b.paid),
              _Row(
                owed >= 0 ? 'Owed to the worker' : 'The worker owes you',
                owed.abs(),
                bold: true,
                color: owed > 0 ? SnakoColors.harissa : SnakoColors.mintTea,
              ),
            ],
            if (!w.paidDaily || owed > 0) ...[
              const SizedBox(height: 6),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.payments_outlined),
                label: Text(_t(context, 'Pay')),
                onPressed: () => _pay(context, w, b),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    _load(owner);
    final active = owner.workers.where((w) => w.active).toList();
    final removed = owner.workers.where((w) => !w.active).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.person_add),
        label: Text(_t(context, 'Add a worker')),
      ),
      body: _Page(
        bottom: 96,
        children: [
          const _DayBar(),
          if (active.isEmpty)
            const _Empty(
              'Add your workers with their daily pay. Each day, mark who came in the Today tab.',
            ),
          FutureBuilder<Map<String, WorkerBalance>>(
            future: _month,
            builder:
                (context, snapshot) => _Grid(
                  minTileWidth: 330,
                  children: [
                    for (final w in active)
                      _card(context, w, snapshot.data?[w.id]),
                  ],
                ),
          ),
          if (removed.isNotEmpty)
            _Section(
              title: 'Former workers',
              children: [
                for (final w in removed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    enabled: false,
                    title: Text(w.name),
                    subtitle: Text(
                      '${_t(context, 'Left on')} ${w.removedOn ?? ''}',
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A label and a plain value (not money).
class _TextRow extends StatelessWidget {
  const _TextRow(this.label, this.text);
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [Expanded(child: Text(_t(context, label))), Text(text)],
    ),
  );
}

// ─── Reports ───

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  bool _year = false;
  DateTime _anchor = DateTime.now();
  Future<PeriodReport>? _report;
  String? _key;

  ({DateTime start, DateTime end}) get _range {
    final today = DateTime.now();
    final start =
        _year
            ? DateTime(_anchor.year, 1, 1)
            : DateTime(_anchor.year, _anchor.month, 1);
    final end =
        _year
            ? DateTime(_anchor.year, 12, 31)
            : DateTime(_anchor.year, _anchor.month + 1, 0);
    return (start: start, end: end.isAfter(today) ? today : end);
  }

  void _load(OwnerController owner, {bool force = false}) {
    final key =
        '$_year ${_anchor.year}-${_anchor.month} ${owner.workers.length}';
    if (key == _key && !force) return;
    _key = key;
    final r = _range;
    _report = owner.loadPeriod(r.start, r.end);
  }

  void _move(int delta) => setState(() {
    _anchor =
        _year
            ? DateTime(_anchor.year + delta, 1, 1)
            : DateTime(_anchor.year, _anchor.month + delta, 1);
  });

  Color _sign(double v) => v >= 0 ? SnakoColors.mintTea : SnakoColors.harissa;

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    _load(owner);
    final now = DateTime.now();
    final isCurrent =
        _year
            ? _anchor.year == now.year
            : _anchor.year == now.year && _anchor.month == now.month;
    return RefreshIndicator(
      onRefresh: () async {
        setState(() => _load(owner, force: true));
        await _report;
      },
      child: _Page(
        children: [
          Card(
            margin: const EdgeInsets.only(bottom: _gap),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(_t(context, 'Month')),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(_t(context, 'Year')),
                      ),
                    ],
                    selected: {_year},
                    onSelectionChanged: (s) => setState(() => _year = s.first),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => _move(-1),
                      ),
                      Text(
                        _year
                            ? '${_anchor.year}'
                            : '${_anchor.year}-${_anchor.month.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: isCurrent ? null : () => _move(1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          FutureBuilder<PeriodReport>(
            future: _report,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _Empty('${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final r = snapshot.data!;
              final spend = r.spendByCategory;
              final maxSpend = spend.values.fold(0.0, (a, b) => a > b ? a : b);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Split(
                    start: [
                      _Section(
                        title: 'Summary',
                        children: [
                          _Row('Counter sales', r.counterSales),
                          _Row('Snako orders', r.snakoSales),
                          _Row('Other income', r.otherIncome),
                          _Row(
                            'Total in',
                            r.cashIn,
                            bold: true,
                            color: SnakoColors.mintTea,
                          ),
                          const Divider(),
                          _Row('Purchases', r.purchases),
                          _Row('Expenses', r.expenses),
                          _Row("Workers' pay", r.wages),
                          const Divider(),
                          _Row(
                            'Net profit',
                            r.netProfit,
                            bold: true,
                            color: _sign(r.netProfit),
                          ),
                        ],
                      ),
                    ],
                    end: [
                      if (r.bestDay != null)
                        _Section(
                          title: 'Highlights',
                          children: [
                            Text(
                              '${_t(context, 'Best day')}: ${r.bestDay!.dayKey} · ${_money(r.bestDay!.netProfit)}',
                            ),
                            Text(
                              '${_t(context, 'Weakest day')}: ${r.worstDay!.dayKey} · ${_money(r.worstDay!.netProfit)}',
                            ),
                            Text(
                              '${_t(context, 'Days with activity')}: ${r.activeDays.length}',
                            ),
                          ],
                        ),
                      if (spend.isNotEmpty)
                        _Section(
                          title: 'Where the money went',
                          children: [
                            for (final e in spend.entries)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(_t(context, e.key)),
                                        ),
                                        Text(_money(e.value)),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    LinearProgressIndicator(
                                      value:
                                          maxSpend == 0
                                              ? 0
                                              : e.value / maxSpend,
                                      minHeight: 6,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      if (r.activeDays.isEmpty)
                        const _Empty('Nothing recorded in this period.'),
                    ],
                  ),
                  _Section(
                    title: _year ? 'By month' : 'By day',
                    children: [
                      if (_year)
                        for (final e in r.byMonth().entries)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(e.key),
                            subtitle: Text(
                              '${_t(context, 'Total in')}: ${_money(e.value.cashIn)}',
                            ),
                            trailing: Text(
                              _money(e.value.netProfit),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _sign(e.value.netProfit),
                              ),
                            ),
                          )
                      else
                        for (final d in r.activeDays.reversed)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(d.dayKey),
                            subtitle: Text(
                              '${_t(context, 'In')} ${_money(d.cashIn)} · ${_t(context, 'Out')} ${_money(d.costs)}',
                            ),
                            trailing: Text(
                              _money(d.netProfit),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _sign(d.netProfit),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─── Zakat ───

class _ZakatTab extends StatefulWidget {
  const _ZakatTab();

  @override
  State<_ZakatTab> createState() => _ZakatTabState();
}

class _ZakatTabState extends State<_ZakatTab> {
  final _cash = TextEditingController();
  final _stock = TextEditingController();
  final _owedToYou = TextEditingController();
  final _debts = TextEditingController();
  final _gold = TextEditingController();
  int? _loadedYear;
  Future<PeriodReport>? _yearProfit;

  double _n(TextEditingController c) => _number(c.text) ?? 0;

  /// The zakat year that is running now (it ends on the chosen Hijri day).
  int _currentZakatYear(OwnerController owner) {
    final today = HijriDate.fromGregorian(DateTime.now());
    final s = owner.settings;
    final dueThisYear = HijriDate(today.year, s.zakatMonth, s.zakatDay);
    return DateTime.now().isBefore(dueThisYear.toGregorian())
        ? today.year
        : today.year + 1;
  }

  Future<void> _load(OwnerController owner, int year) async {
    _loadedYear = year;
    if (_gold.text.isEmpty && owner.settings.gold > 0) {
      _gold.text = owner.settings.gold.toStringAsFixed(0);
    }
    final s = owner.settings;
    final range = zakatYearRange(year, s.zakatMonth, s.zakatDay);
    final end = range.end.isAfter(DateTime.now()) ? DateTime.now() : range.end;
    _yearProfit = owner.loadPeriod(range.start, end);
    final saved = await owner.zakatRecord(year);
    if (!mounted) return;
    setState(() {
      if (saved != null) {
        _cash.text = '${saved['cash'] ?? ''}';
        _stock.text = '${saved['stock'] ?? ''}';
        _owedToYou.text = '${saved['receivables'] ?? ''}';
        _debts.text = '${saved['debts'] ?? ''}';
        if (saved['goldPrice'] != null) _gold.text = '${saved['goldPrice']}';
      } else {
        // Not saved yet: start from what the books already know.
        if (_stock.text.isEmpty && owner.stockValue > 0) {
          _stock.text = owner.stockValue.toStringAsFixed(0);
        }
        if (_debts.text.isEmpty && owner.totalDebts > 0) {
          _debts.text = owner.totalDebts.toStringAsFixed(0);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final year = _currentZakatYear(owner);
    if (_loadedYear != year) _load(owner, year);
    final s = owner.settings;
    final range = zakatYearRange(year, s.zakatMonth, s.zakatDay);
    final result = computeZakat(
      cash: _n(_cash),
      stock: _n(_stock),
      receivables: _n(_owedToYou),
      debts: _n(_debts),
      goldPricePerGram: _n(_gold),
    );
    Widget money(TextEditingController c, String label, {double? books}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _t(context, label),
              suffixText: 'DA',
              helperText:
                  books == null || books <= 0
                      ? null
                      : '${_t(context, 'From your books')}: ${_money(books)}',
              border: const OutlineInputBorder(),
            ),
          ),
        );
    return _Page(
      children: [
        _Split(
          start: [
            _Section(
              title: 'Your zakat day (Hijri)',
              children: [
                Text(
                  '${_t(context, 'Today')}: ${HijriDate.fromGregorian(DateTime.now())}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Row(
                  children: [
                    SizedBox(
                      width: 80,
                      child: DropdownButton<int>(
                        value: s.zakatDay,
                        isExpanded: true,
                        items: [
                          for (var d = 1; d <= 30; d++)
                            DropdownMenuItem(value: d, child: Text('$d')),
                        ],
                        onChanged: (d) {
                          owner.saveSettings(zakatDay: d);
                          _loadedYear = null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButton<int>(
                        value: s.zakatMonth,
                        isExpanded: true,
                        items: [
                          for (var m = 1; m <= 12; m++)
                            DropdownMenuItem(
                              value: m,
                              child: Text(hijriMonthsAr[m - 1]),
                            ),
                        ],
                        onChanged: (m) {
                          owner.saveSettings(zakatMonth: m);
                          _loadedYear = null;
                        },
                      ),
                    ),
                  ],
                ),
                Text(
                  '${_t(context, 'Zakat year')} $year: ${HijriDate.fromGregorian(range.start)} → ${HijriDate.fromGregorian(range.end)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  '(${algeriaDayKey(range.start.add(const Duration(hours: 12)))} → ${algeriaDayKey(range.end.add(const Duration(hours: 12)))})',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                FutureBuilder<PeriodReport>(
                  future: _yearProfit,
                  builder:
                      (context, snapshot) =>
                          snapshot.hasData
                              ? _Row(
                                'Net profit in this zakat year so far',
                                snapshot.data!.netProfit,
                                bold: true,
                              )
                              : const SizedBox.shrink(),
                ),
              ],
            ),
            _Section(
              title: 'On your zakat day, enter what the store owns:',
              children: [
                const SizedBox(height: 6),
                money(_cash, 'Cash (drawer, bank, CCP)'),
                money(
                  _stock,
                  'Value of the stock (at cost)',
                  books: owner.stockValue,
                ),
                money(_owedToYou, 'Money owed to you'),
                money(_debts, 'Your debts to pay', books: owner.totalDebts),
                money(_gold, 'Gold price per gram today'),
              ],
            ),
          ],
          end: [
            Card(
              margin: const EdgeInsets.only(bottom: _gap),
              color: (result.aboveNisab ? SnakoColors.mintTea : Colors.grey)
                  .withValues(alpha: .18),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _Row('Zakat base', result.base),
                    _Row('Nisab (85 g of gold)', result.nisab),
                    const Divider(),
                    Text(
                      result.nisab <= 0
                          ? _t(
                            context,
                            'Enter the gold price to know the nisab.',
                          )
                          : result.aboveNisab
                          ? _t(context, 'Zakat to pay (2.5%)')
                          : _t(context, 'Below the nisab: no zakat due.'),
                      textAlign: TextAlign.center,
                    ),
                    FittedBox(
                      child: Text(
                        _money(result.due),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const Icon(Icons.save),
              label: Text(_t(context, 'Save this year')),
              onPressed: () async {
                await owner.saveSettings(gold: _n(_gold));
                await owner.saveZakat(year, {
                  'cash': _n(_cash),
                  'stock': _n(_stock),
                  'receivables': _n(_owedToYou),
                  'debts': _n(_debts),
                  'goldPrice': _n(_gold),
                  'base': result.base,
                  'nisab': result.nisab,
                  'due': result.due,
                });
                if (context.mounted) _snack(context, 'Saved');
              },
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                context,
                'This is an estimate to help you. For your own case, ask a scholar.',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }
}

/// "Owner" button on the dashboard, only for stores the Snako team switched
/// owner mode on for (`ownerModeEnabled`, set from the admin panel).
class OwnerEntryButton extends StatelessWidget {
  const OwnerEntryButton({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<AuthProvider, String?>((a) => a.user?.id);
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream:
          FirebaseFirestore.instance
              .collection('restaurants')
              .doc(uid)
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.data?.data()?['ownerModeEnabled'] != true) {
          return const SizedBox.shrink();
        }
        return IconButton(
          tooltip: _t(context, 'Owner mode'),
          icon: const Icon(Icons.admin_panel_settings),
          onPressed: () => Navigator.of(context).pushNamed('/owner'),
        );
      },
    );
  }
}
