import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';

// Ratings after a delivered order (see functions/src/ratings.ts): the
// customer rates the store and the driver, the store rates the driver and
// the customer, the driver rates the store and the customer.

enum RatingRole { customer, store, driver }

const _star = Color(0xFFFFB400);

String _t(BuildContext c, String s) => AppStrings.translate(c, s);

/// Quick tags per rated role: key → English label (translated in the apps).
const ratingTags = <RatingRole, Map<String, String>>{
  RatingRole.store: {
    'food_hot': 'Food hot',
    'tasty': 'Tasty',
    'good_portion': 'Good portion',
    'well_packed': 'Well packed',
    'fast_prep': 'Ready fast',
    'polite': 'Polite',
    'cold_food': 'Food cold',
    'wrong_order': 'Wrong order',
    'missing_item': 'Missing item',
    'slow_prep': 'Slow',
    'rude': 'Rude',
  },
  RatingRole.driver: {
    'fast': 'Fast',
    'on_time': 'On time',
    'polite': 'Polite',
    'careful': 'Careful with the food',
    'late': 'Late',
    'food_damaged': 'Food damaged',
    'hard_to_reach': 'Hard to reach',
    'rude': 'Rude',
  },
  RatingRole.customer: {
    'on_time': 'Ready on time',
    'polite': 'Polite',
    'easy_to_find': 'Easy to find',
    'not_there': 'Customer not there',
    'wrong_address': 'Wrong address',
    'refused_order': 'Refused the order',
    'rude': 'Rude',
  },
};

class RatingSummary {
  final double score;
  final int count;
  final bool isNew;
  final Map<String, int> tags;
  const RatingSummary({
    this.score = 0,
    this.count = 0,
    this.isNew = true,
    this.tags = const {},
  });

  factory RatingSummary.fromMap(Map<String, dynamic>? m) => RatingSummary(
    score: (m?['score'] as num?)?.toDouble() ?? 0,
    count: (m?['count'] as num?)?.toInt() ?? 0,
    isNew: m?['isNew'] as bool? ?? true,
    tags: {
      for (final e in ((m?['tags'] as Map?) ?? {}).entries)
        '${e.key}': (e.value as num).toInt(),
    },
  );

  /// Most common tags first.
  List<String> get topTags =>
      (tags.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .map((e) => e.key)
          .toList();
}

class PublicReview {
  final String id;
  final int stars;
  final List<String> tags;
  final String comment;
  final String? raterName;
  final String raterRole;
  final String? reply;
  final DateTime? createdAt;
  const PublicReview({
    required this.id,
    required this.stars,
    this.tags = const [],
    this.comment = '',
    this.raterName,
    this.raterRole = 'customer',
    this.reply,
    this.createdAt,
  });

  factory PublicReview.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return PublicReview(
      id: d.id,
      stars: (m['stars'] as num?)?.toInt() ?? 0,
      tags: [for (final t in (m['tags'] as List? ?? const [])) '$t'],
      comment: m['comment'] as String? ?? '',
      raterName: m['raterName'] as String?,
      raterRole: m['raterRole'] as String? ?? 'customer',
      reply: m['reply'] is Map ? (m['reply'] as Map)['text'] as String? : null,
      createdAt:
          m['createdAt'] is Timestamp
              ? (m['createdAt'] as Timestamp).toDate()
              : null,
    );
  }
}

class RatingService {
  RatingService({FirebaseFunctions? functions, FirebaseFirestore? firestore})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1'),
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;

  static String id(String orderId, RatingRole from, RatingRole to) =>
      '${orderId}_${from.name}_${to.name}';

  Future<void> submit({
    required String orderId,
    required RatingRole target,
    required int stars,
    List<String> tags = const [],
    String comment = '',
  }) => _functions.httpsCallable('submitRating').call({
    'orderId': orderId,
    'targetRole': target.name,
    'stars': stars,
    'tags': tags,
    'comment': comment,
  });

  Future<void> reply(String ratingId, String text) => _functions
      .httpsCallable('replyToRating')
      .call({'ratingId': ratingId, 'text': text});

  Future<void> report(String ratingId, String reason) => _functions
      .httpsCallable('reportRating')
      .call({'ratingId': ratingId, 'reason': reason});

  Stream<RatingSummary> summary(RatingRole role, String targetId) => _db
      .collection('ratingSummaries')
      .doc('${role.name}_$targetId')
      .snapshots()
      .map((d) => RatingSummary.fromMap(d.data()));

  Stream<List<PublicReview>> reviews(
    RatingRole role,
    String targetId, {
    int limit = 30,
  }) => _db
      .collection('publicReviews')
      .where('targetId', isEqualTo: targetId)
      .where('targetRole', isEqualTo: role.name)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(PublicReview.fromDoc).toList());

  /// A driver's public first name (null when unknown).
  Future<String?> driverName(String driverId) async {
    try {
      final d =
          await _db.collection('publicDriverProfiles').doc(driverId).get();
      final name = (d.data()?['name'] as String?)?.trim();
      return name == null || name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  /// My own rating for one direction of an order (null when not rated).
  Future<Map<String, dynamic>?> mine(
    String orderId,
    RatingRole from,
    RatingRole to,
  ) async {
    try {
      final d =
          await _db.collection('ratings').doc(id(orderId, from, to)).get();
      return d.data();
    } catch (_) {
      return null;
    }
  }
}

// ─── Widgets ───

class _Stars extends StatelessWidget {
  const _Stars(this.value, {this.size = 16, this.onTap});
  final num value;
  final double size;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        GestureDetector(
          onTap: onTap == null ? null : () => onTap!(i),
          child: Padding(
            padding: EdgeInsets.all(onTap == null ? 0 : 4),
            child: Icon(
              value >= i
                  ? Icons.star_rounded
                  : value >= i - .5
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
              color: _star,
              size: size,
            ),
          ),
        ),
    ],
  );
}

/// "★ 4.6 (23)" for a store, driver or customer; "New" until 5 ratings.
class RatingBadge extends StatelessWidget {
  const RatingBadge({
    super.key,
    required this.role,
    required this.targetId,
    this.showTags = false,
  });
  final RatingRole role;
  final String targetId;
  final bool showTags;

  @override
  Widget build(BuildContext context) => StreamBuilder<RatingSummary>(
    stream: RatingService().summary(role, targetId),
    builder: (context, snap) {
      final s = snap.data ?? const RatingSummary();
      final style = Theme.of(context).textTheme.bodySmall;
      final head = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, color: _star, size: 18),
          const SizedBox(width: 3),
          Text(
            s.count == 0
                ? _t(context, 'New')
                : '${s.score.toStringAsFixed(1)} (${s.count})${s.isNew ? ' · ${_t(context, 'New')}' : ''}',
            style: style?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      );
      if (!showTags || s.tags.isEmpty) return head;
      final labels = ratingTags[role] ?? const {};
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final t in s.topTags.take(4))
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${_t(context, labels[t] ?? t)} · ${s.tags[t]}',
                    style: style,
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

/// Reviews shown on a store or driver profile, newest first. The store can
/// answer each review once; the person reviewed can report an abusive one.
class ReviewsList extends StatelessWidget {
  const ReviewsList({
    super.key,
    required this.role,
    required this.targetId,
    this.canReply = false,
    this.canReport = false,
    this.limit = 30,
  });
  final RatingRole role;
  final String targetId;
  final bool canReply;
  final bool canReport;
  final int limit;

  Future<void> _ask(
    BuildContext context,
    String title,
    Future<void> Function(String) send,
  ) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder:
          (d) => AlertDialog(
            title: Text(title),
            content: TextField(
              controller: c,
              autofocus: true,
              maxLines: 3,
              maxLength: 300,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d),
                child: Text(_t(context, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, c.text.trim()),
                child: Text(_t(context, 'Send')),
              ),
            ],
          ),
    );
    if (text == null || text.isEmpty) return;
    try {
      await send(text);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_t(context, 'Sent'))));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${(e as dynamic).message ?? e}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = RatingService();
    final labels = ratingTags[role] ?? const {};
    return StreamBuilder<List<PublicReview>>(
      stream: service.reviews(role, targetId, limit: limit),
      builder: (context, snap) {
        final list = snap.data ?? const [];
        if (snap.connectionState == ConnectionState.waiting && list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _t(context, 'No reviews yet.'),
              textAlign: TextAlign.center,
            ),
          );
        }
        final theme = Theme.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _Stars(r.stars),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            [
                              r.raterName ??
                                  _t(
                                    context,
                                    r.raterRole == 'store'
                                        ? 'A store'
                                        : r.raterRole == 'driver'
                                        ? 'A driver'
                                        : 'A customer',
                                  ),
                              if (r.createdAt != null)
                                Formatters.formatDate(r.createdAt!),
                            ].join(' · '),
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        if (canReport)
                          IconButton(
                            tooltip: _t(context, 'Report'),
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.flag_outlined, size: 18),
                            onPressed:
                                () => _ask(
                                  context,
                                  _t(context, 'Why is this review abusive?'),
                                  (t) => service.report(r.id, t),
                                ),
                          ),
                      ],
                    ),
                    if (r.tags.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final t in r.tags)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  _t(context, labels[t] ?? t),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (r.comment.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(r.comment),
                      ),
                    if (r.reply != null)
                      Container(
                        margin: const EdgeInsetsDirectional.only(
                          top: 6,
                          start: 16,
                        ),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${_t(context, 'Store answer')}: ${r.reply}',
                          style: theme.textTheme.bodySmall,
                        ),
                      )
                    else if (canReply)
                      TextButton.icon(
                        icon: const Icon(Icons.reply, size: 18),
                        label: Text(_t(context, 'Answer')),
                        onPressed:
                            () => _ask(
                              context,
                              _t(context, 'Your answer'),
                              (t) => service.reply(r.id, t),
                            ),
                      ),
                    const Divider(height: 16),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One person to rate in an order.
class RatingTarget {
  final RatingRole role;
  final String name;
  const RatingTarget(this.role, this.name);
}

/// Whether [order] can still be rated (delivered less than 48 hours ago).
bool canRateOrder(Order order) {
  if (order.status != OrderStatus.delivered) return false;
  final at = order.actualDeliveryTime ?? order.updatedAt;
  return DateTime.now().difference(at) < const Duration(hours: 48);
}

/// "Rate" button for a delivered order: opens the rating sheet for the
/// others in the order, and shows "Rated ✓" once done.
class RateOrderButton extends StatefulWidget {
  const RateOrderButton({
    super.key,
    required this.order,
    required this.from,
    required this.targets,
  });
  final Order order;
  final RatingRole from;
  final List<RatingTarget> targets;

  @override
  State<RateOrderButton> createState() => _RateOrderButtonState();
}

class _RateOrderButtonState extends State<RateOrderButton> {
  Map<RatingRole, Map<String, dynamic>> _done = {};
  List<RatingTarget> _targets = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = RatingService();
    final done = <RatingRole, Map<String, dynamic>>{};
    for (final t in widget.targets) {
      final m = await service.mine(widget.order.id, widget.from, t.role);
      if (m != null) done[t.role] = m;
    }
    // Show the driver's real name in the sheet instead of "The driver".
    final driverId = widget.order.driverId;
    final hasDriver = widget.targets.any((t) => t.role == RatingRole.driver);
    final name =
        hasDriver && driverId != null && driverId.isNotEmpty
            ? await service.driverName(driverId)
            : null;
    final targets = [
      for (final t in widget.targets)
        t.role == RatingRole.driver && name != null
            ? RatingTarget(t.role, name)
            : t,
    ];
    if (mounted) {
      setState(() {
        _done = done;
        _targets = targets;
        _loaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || widget.targets.isEmpty) return const SizedBox.shrink();
    final all = widget.targets.every((t) => _done.containsKey(t.role));
    final open = canRateOrder(widget.order);
    if (!open && _done.isEmpty) return const SizedBox.shrink();
    return all
        ? Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 18),
            const SizedBox(width: 4),
            Text(_t(context, 'Rated')),
            if (open &&
                _done.values.any((m) => ((m['editCount'] as num?) ?? 0) < 1))
              TextButton(
                onPressed: () => _open(),
                child: Text(_t(context, 'Change')),
              ),
          ],
        )
        : FilledButton.icon(
          icon: const Icon(Icons.star_rounded),
          label: Text(_t(context, 'Rate this order')),
          onPressed: open ? _open : null,
        );
  }

  Future<void> _open() async {
    final sent = await showRatingSheet(
      context,
      orderId: widget.order.id,
      targets: _targets.isEmpty ? widget.targets : _targets,
      existing: _done,
    );
    if (sent) _load();
  }
}

/// Stars, quick tags and an optional comment for each person to rate.
Future<bool> showRatingSheet(
  BuildContext context, {
  required String orderId,
  required List<RatingTarget> targets,
  Map<RatingRole, Map<String, dynamic>> existing = const {},
}) async {
  final stars = <RatingRole, int>{
    for (final t in targets)
      t.role: (existing[t.role]?['stars'] as num?)?.toInt() ?? 0,
  };
  final tags = <RatingRole, Set<String>>{
    for (final t in targets)
      t.role: {
        for (final x in (existing[t.role]?['tags'] as List? ?? const [])) '$x',
      },
  };
  final comments = <RatingRole, TextEditingController>{
    for (final t in targets)
      t.role: TextEditingController(
        text: existing[t.role]?['comment'] as String? ?? '',
      ),
  };
  var sending = false;
  String? error;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder:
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _t(context, 'How was it?'),
                        style: Theme.of(sheet).textTheme.titleLarge,
                      ),
                      for (final t in targets) ...[
                        const SizedBox(height: 14),
                        Text(
                          '${_t(context, t.role == RatingRole.store
                              ? 'The store'
                              : t.role == RatingRole.driver
                              ? 'The driver'
                              : 'The customer')} · ${t.name}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        _Stars(
                          stars[t.role]!,
                          size: 34,
                          onTap: (v) => setSheet(() => stars[t.role] = v),
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final e
                                in (ratingTags[t.role] ?? const {}).entries)
                              FilterChip(
                                label: Text(_t(context, e.value)),
                                selected: tags[t.role]!.contains(e.key),
                                onSelected:
                                    (v) => setSheet(
                                      () =>
                                          v
                                              ? tags[t.role]!.add(e.key)
                                              : tags[t.role]!.remove(e.key),
                                    ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: comments[t.role],
                          maxLines: 2,
                          maxLength: 500,
                          decoration: InputDecoration(
                            labelText: _t(context, 'Comment (optional)'),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                      if (error != null)
                        Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(sheet).colorScheme.error,
                          ),
                        ),
                      const SizedBox(height: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                        ),
                        onPressed:
                            sending || stars.values.every((v) => v == 0)
                                ? null
                                : () async {
                                  setSheet(() {
                                    sending = true;
                                    error = null;
                                  });
                                  try {
                                    final service = RatingService();
                                    for (final t in targets) {
                                      final s = stars[t.role]!;
                                      if (s == 0) continue;
                                      final before = existing[t.role];
                                      final changed =
                                          before == null ||
                                          before['stars'] != s ||
                                          before['comment'] !=
                                              comments[t.role]!.text.trim() ||
                                          '${before['tags']}' !=
                                              '${tags[t.role]!.toList()}';
                                      if (!changed) continue;
                                      await service.submit(
                                        orderId: orderId,
                                        target: t.role,
                                        stars: s,
                                        tags: tags[t.role]!.toList(),
                                        comment: comments[t.role]!.text.trim(),
                                      );
                                    }
                                    if (sheet.mounted) {
                                      Navigator.pop(sheet, true);
                                    }
                                  } catch (e) {
                                    setSheet(() {
                                      sending = false;
                                      error = '${(e as dynamic).message ?? e}';
                                    });
                                  }
                                },
                        child: Text(_t(context, 'Send rating')),
                      ),
                    ],
                  ),
                ),
              ),
        ),
  );
  if (ok == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_t(context, 'Thank you for your rating!'))),
    );
  }
  return ok == true;
}

// ─── Finished orders ───

/// A delivered or cancelled order: no live map, calls or codes any more,
/// only its history.
bool isOrderFinished(Order o) =>
    o.status == OrderStatus.delivered || o.status == OrderStatus.cancelled;

/// History of a finished order for any app: when each step happened, the
/// ratings the viewer gave (with Rate / Change while still open) and, for
/// the store, what the customer said about it (with Answer).
class OrderHistorySection extends StatelessWidget {
  const OrderHistorySection({
    super.key,
    required this.order,
    required this.viewer,
    required this.targets,
  });
  final Order order;
  final RatingRole viewer;
  final List<RatingTarget> targets;

  @override
  Widget build(BuildContext context) {
    final delivered = order.status == OrderStatus.delivered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OrderTimeline(order: order),
        if (delivered && targets.isNotEmpty) ...[
          const SizedBox(height: 12),
          _OrderRatings(order: order, viewer: viewer, targets: targets),
        ],
      ],
    );
  }
}

class _OrderTimeline extends StatelessWidget {
  const _OrderTimeline({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = order.statusAt;
    final delivered = order.status == OrderStatus.delivered;
    final end =
        delivered
            ? (at['delivered'] ?? order.actualDeliveryTime ?? order.updatedAt)
            : (at['cancelled'] ?? order.updatedAt);
    final steps =
        <(String, DateTime?)>[
          ('Order placed', order.createdAt),
          ('Accepted by the store', at['confirmed']),
          ('Ready for pickup', at['ready']),
          ('Picked up by the driver', at['pickedup']),
          (delivered ? 'Delivered' : 'Cancelled', end),
        ].where((s) => s.$2 != null).toList();
    final minutes = end.difference(order.createdAt).inMinutes;
    final color = delivered ? Colors.green : theme.colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  delivered ? Icons.check_circle : Icons.cancel,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _t(
                      context,
                      delivered ? 'Order completed' : 'Order cancelled',
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  Formatters.formatDate(end),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            if (delivered && minutes > 0) ...[
              const SizedBox(height: 4),
              Text(
                AppStrings.format(
                  context,
                  'Delivered in {minutes} min',
                  values: {'minutes': '$minutes'},
                ),
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            for (final s in steps)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Icon(Icons.circle, size: 8, color: color),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_t(context, s.$1))),
                    Text(
                      Formatters.formatTime(s.$2!),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OrderRatings extends StatelessWidget {
  const _OrderRatings({
    required this.order,
    required this.viewer,
    required this.targets,
  });
  final Order order;
  final RatingRole viewer;
  final List<RatingTarget> targets;

  String _who(BuildContext context, RatingRole role) => _t(
    context,
    role == RatingRole.store
        ? 'the store'
        : role == RatingRole.driver
        ? 'the driver'
        : 'the customer',
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final db = FirebaseFirestore.instance;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  _t(context, 'Ratings'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                RateOrderButton(order: order, from: viewer, targets: targets),
              ],
            ),
            // What I gave (live, so it shows right after rating).
            for (final t in targets)
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream:
                    db
                        .collection('ratings')
                        .doc(RatingService.id(order.id, viewer, t.role))
                        .snapshots(),
                builder: (context, snap) {
                  final m = snap.data?.data();
                  if (m == null) return const SizedBox.shrink();
                  return _RatingLine(
                    title: AppStrings.format(
                      context,
                      'You rated {who}',
                      values: {'who': _who(context, t.role)},
                    ),
                    role: t.role,
                    data: m,
                  );
                },
              ),
            // The store sees what the customer said about this order.
            if (viewer == RatingRole.store)
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream:
                    db
                        .collection('publicReviews')
                        .doc(
                          RatingService.id(
                            order.id,
                            RatingRole.customer,
                            RatingRole.store,
                          ),
                        )
                        .snapshots(),
                builder: (context, snap) {
                  final d = snap.data;
                  if (d == null || !d.exists) return const SizedBox.shrink();
                  final m = d.data()!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _RatingLine(
                        title: _t(context, 'The customer rated your store'),
                        role: RatingRole.store,
                        data: m,
                      ),
                      if (m['reply'] is! Map)
                        TextButton.icon(
                          icon: const Icon(Icons.reply, size: 18),
                          label: Text(_t(context, 'Answer')),
                          onPressed: () => _answer(context, d.id),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _answer(BuildContext context, String ratingId) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder:
          (d) => AlertDialog(
            title: Text(_t(context, 'Your answer')),
            content: TextField(
              controller: c,
              autofocus: true,
              maxLines: 3,
              maxLength: 300,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d),
                child: Text(_t(context, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, c.text.trim()),
                child: Text(_t(context, 'Send')),
              ),
            ],
          ),
    );
    if (text == null || text.isEmpty) return;
    try {
      await RatingService().reply(ratingId, text);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_t(context, 'Sent'))));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${(e as dynamic).message ?? e}')),
        );
      }
    }
  }
}

/// One rating inside an order: stars, tags, comment and the store's answer.
class _RatingLine extends StatelessWidget {
  const _RatingLine({
    required this.title,
    required this.role,
    required this.data,
  });
  final String title;
  final RatingRole role;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = ratingTags[role] ?? const {};
    final tags = [for (final t in (data['tags'] as List? ?? const [])) '$t'];
    final comment = (data['comment'] as String? ?? '').trim();
    final reply =
        data['reply'] is Map ? (data['reply'] as Map)['text'] as String? : null;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _Stars((data['stars'] as num?) ?? 0),
            ],
          ),
          if (tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tags.map((t) => _t(context, labels[t] ?? t)).join(' · '),
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (comment.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('"$comment"'),
            ),
          if (reply != null && reply.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${_t(context, 'Store answer')}: $reply',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
