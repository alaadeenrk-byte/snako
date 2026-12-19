import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// Full-screen alarm for new orders. While any order waits for the store,
/// the Snako sound rings now and every 30 seconds, and the store must accept
/// or decline. Snako cancels the order itself after five minutes and counts
/// a missed order (three in one day close the store for 24 hours).
/// True while the cashier mode is open: it shows new Snako orders in its own
/// bottom bar and rings for them, so this (hidden) panel stays quiet.
final orderAlarmMuted = ValueNotifier<bool>(false);

class OrderAlarmPanel extends StatefulWidget {
  final String restaurantId;

  const OrderAlarmPanel({super.key, required this.restaurantId});

  @override
  State<OrderAlarmPanel> createState() => _OrderAlarmPanelState();
}

class _OrderAlarmPanelState extends State<OrderAlarmPanel> {
  static const _ringEvery = Duration(seconds: 30);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _pending = const [];
  final Set<String> _ringedFor = {};
  final Set<String> _busy = {};
  Timer? _ringTimer;
  Timer? _clock;
  bool _soundBlocked = false;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(covariant OrderAlarmPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.restaurantId != widget.restaurantId) _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = FirebaseFirestore.instance
        .collection('orders')
        .where('restaurantId', isEqualTo: widget.restaurantId)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen(_onPending, onError: (_) {});
  }

  void _onPending(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final docs = [...snapshot.docs]
      ..sort((a, b) => _deadline(a).compareTo(_deadline(b)));
    final hasNew = docs.any((doc) => !_ringedFor.contains(doc.id));
    setState(() => _pending = docs);
    if (docs.isEmpty) {
      _stop();
      return;
    }
    setOrderAlarmActive(true);
    _clock ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => mounted ? setState(() {}) : null,
    );
    _ringTimer ??= Timer.periodic(_ringEvery, (_) => _ring());
    if (hasNew) _ring();
  }

  Future<void> _ring() async {
    if (_pending.isEmpty || orderAlarmMuted.value) return;
    _ringedFor.addAll(_pending.map((doc) => doc.id));
    final first = _pending.first;
    if (kIsWeb) {
      final played = await playAlertSound();
      if (mounted && played == _soundBlocked) {
        setState(() => _soundBlocked = !played);
      }
    } else {
      await DeviceNotificationService.showOrderAlert(
        first.id,
        'Snako: new order waiting',
        'Order #${first.id.substring(0, 8)}: accept or decline it now.',
      );
    }
  }

  void _stop() {
    _ringTimer?.cancel();
    _ringTimer = null;
    _clock?.cancel();
    _clock = null;
    _ringedFor.clear();
    setOrderAlarmActive(false);
  }

  DateTime _deadline(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final deadline = data['restaurantResponseDeadlineAt'];
    if (deadline is Timestamp) return deadline.toDate();
    final created = data['createdAt'];
    final start = created is Timestamp ? created.toDate() : DateTime.now();
    return start.add(const Duration(minutes: 5));
  }

  Future<void> _respond(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    required bool accept,
  }) async {
    String? declineReason;
    if (!accept) {
      declineReason = await ReasonDialog.ask(
        context,
        title: 'Why are you declining this order?',
        message: 'The customer will be told that you cannot take it.',
        options: ReasonOptions.storeCancel,
        submitLabel: 'Decline',
      );
      if (declineReason == null) return;
    }
    setState(() => _busy.add(doc.id));
    try {
      await doc.reference.update({
        'status': accept ? 'confirmed' : 'cancelled',
        if (!accept) ...{
          'cancelledBy': 'restaurant',
          'cancellationReason': declineReason,
        },
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': 'restaurant',
      });
      if (!accept) {
        await ReasonDialog.save(doc.id, 'store_cancel', declineReason!);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(_tr('Could not update the order. Try again.')),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(doc.id));
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_pending.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Positioned.fill(
      child: GestureDetector(
        // Any tap unlocks sound in the browser; ring again right away.
        onTap: _soundBlocked ? _ring : null,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.65),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.notifications_active,
                          color: SnakoColors.semoule,
                          size: 32,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _pending.length == 1
                              ? _tr('New order!')
                              : AppStrings.format(
                                context,
                                '{count} new orders!',
                                values: {'count': '${_pending.length}'},
                              ),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    if (_soundBlocked)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _tr('Tap anywhere to turn on the order sound.'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: SnakoColors.semoule),
                        ),
                      ),
                    const SizedBox(height: 12),
                    for (final doc in _pending) _orderCard(doc, theme),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _orderCard(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    ThemeData theme,
  ) {
    final data = doc.data();
    final items = (data['items'] as List?) ?? const [];
    final total = (data['total'] as num?)?.toDouble() ?? 0;
    final left = _deadline(doc).difference(DateTime.now());
    final seconds = left.inSeconds < 0 ? 0 : left.inSeconds;
    final countdown =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final busy = _busy.contains(doc.id);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.format(
                      context,
                      'Order #{id}',
                      values: {'id': doc.id.substring(0, 8)},
                    ),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Chip(
                  avatar: const Icon(Icons.timer, size: 18),
                  label: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(countdown),
                  ),
                  backgroundColor:
                      seconds < 60
                          ? SnakoColors.harissa.withValues(alpha: 0.2)
                          : null,
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final item in items.take(6))
              if (item is Map)
                Text(
                  '${item['quantity'] ?? 1} × ${item['name'] ?? ''}'
                  // Drinks the customer ticked.
                  '${item['customizations'] is List && (item['customizations'] as List).isNotEmpty ? '  🥤 ${(item['customizations'] as List).join(', ')}' : ''}',
                ),
            if (items.length > 6) const Text('…'),
            const SizedBox(height: 6),
            Text(
              Formatters.formatCurrency(total),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _tr(
                'Answer before the timer ends, or Snako cancels the order and counts a missed order.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => _respond(doc, accept: false),
                    icon: const Icon(Icons.close),
                    label: Text(_tr('Decline')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SnakoColors.harissa,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: busy ? null : () => _respond(doc, accept: true),
                    icon: const Icon(Icons.check),
                    label: Text(_tr('Accept order')),
                    style: FilledButton.styleFrom(
                      backgroundColor: SnakoColors.mintTea,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
