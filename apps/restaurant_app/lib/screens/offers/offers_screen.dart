import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// The store's offers (discounts for a time or open-ended) and its note to
/// customers ("it may take longer, we are very busy…").
class OffersScreen extends StatelessWidget {
  final String restaurantId;
  final String restaurantName;

  const OffersScreen({
    super.key,
    required this.restaurantId,
    required this.restaurantName,
  });

  static Future<void> open(
    BuildContext context, {
    required String restaurantId,
    required String restaurantName,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder:
          (_) => OffersScreen(
            restaurantId: restaurantId,
            restaurantName: restaurantName,
          ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Offers & store note'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed:
            () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder:
                  (_) => _NewOfferSheet(
                    restaurantId: restaurantId,
                    restaurantName: restaurantName,
                  ),
            ),
        icon: const Icon(Icons.local_offer),
        label: Text(tr('New offer')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _StoreNoteCard(restaurantId: restaurantId),
          const SizedBox(height: 20),
          Text(
            tr('Your offers'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            tr(
              'Customers see running offers on your store page, the discount is applied in their cart, and they get a notification when an offer starts.',
            ),
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<StoreOffer>>(
            stream: OfferService.forStore(restaurantId),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(tr('Could not load your offers.'));
              }
              final offers = snapshot.data;
              if (offers == null) return const LinearProgressIndicator();
              if (offers.isEmpty) {
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_offer_outlined),
                    title: Text(tr('No offers yet')),
                    subtitle: Text(
                      tr('Tap “New offer” to give customers a discount.'),
                    ),
                  ),
                );
              }
              return Column(
                children: [for (final offer in offers) _OfferTile(offer)],
              );
            },
          ),
        ],
      ),
    );
  }
}

String _when(DateTime? time) =>
    time == null ? '' : Formatters.formatDateTime(time);

class _OfferTile extends StatelessWidget {
  final StoreOffer offer;
  const _OfferTile(this.offer);

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final status =
        !offer.active
            ? tr('Paused')
            : offer.isRunning
            ? tr('Running')
            : offer.isScheduled
            ? tr('Scheduled')
            : tr('Ended');
    final period = [
      if (offer.startsAt != null) '${tr('From')} ${_when(offer.startsAt)}',
      offer.endsAt != null
          ? '${tr('Until')} ${_when(offer.endsAt)}'
          : tr('No end date'),
      if (offer.minOrder > 0)
        AppStrings.format(
          context,
          'From {amount}',
          values: {'amount': Formatters.formatPrice(offer.minOrder)},
        ),
    ].join(' · ');
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: SnakoColors.harissa,
          child: Icon(Icons.local_offer, color: Colors.white, size: 18),
        ),
        title: Text('${offer.title}  ${offer.badge}'),
        subtitle: Text('$status · $period'),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          onSelected: (value) async {
            if (value == 'toggle') {
              await OfferService.setActive(offer.id, !offer.active);
            }
            if (value == 'delete' && context.mounted) {
              final ok = await showDialog<bool>(
                context: context,
                builder:
                    (dialogContext) => AlertDialog(
                      title: Text(tr('Delete this offer?')),
                      actions: [
                        TextButton(
                          onPressed:
                              () => Navigator.of(dialogContext).pop(false),
                          child: Text(tr('Back')),
                        ),
                        FilledButton(
                          onPressed:
                              () => Navigator.of(dialogContext).pop(true),
                          child: Text(tr('Delete')),
                        ),
                      ],
                    ),
              );
              if (ok == true) await OfferService.delete(offer.id);
            }
          },
          itemBuilder:
              (_) => [
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(tr(offer.active ? 'Pause' : 'Resume')),
                ),
                PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
              ],
        ),
      ),
    );
  }
}

class _NewOfferSheet extends StatefulWidget {
  final String restaurantId;
  final String restaurantName;
  const _NewOfferSheet({
    required this.restaurantId,
    required this.restaurantName,
  });

  @override
  State<_NewOfferSheet> createState() => _NewOfferSheetState();
}

class _NewOfferSheetState extends State<_NewOfferSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _value = TextEditingController();
  final _minOrder = TextEditingController();
  String _type = 'percent';
  DateTime? _startsAt;
  DateTime? _endsAt;
  bool _saving = false;
  String? _error;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _value.dispose();
    _minOrder.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial ?? now),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    final value = double.tryParse(_value.text.trim()) ?? 0;
    if (_title.text.trim().length < 2) {
      setState(() => _error = _tr('Give the offer a short title.'));
      return;
    }
    if (value <= 0 || (_type == 'percent' && value > 90)) {
      setState(
        () =>
            _error = _tr(
              _type == 'percent'
                  ? 'Choose a discount between 1 and 90%.'
                  : 'Enter the amount to take off.',
            ),
      );
      return;
    }
    if (_endsAt != null && !_endsAt!.isAfter(_startsAt ?? DateTime.now())) {
      setState(() => _error = _tr('The end must be after the start.'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await OfferService.create(
        restaurantId: widget.restaurantId,
        restaurantName: widget.restaurantName,
        title: _title.text.trim(),
        description: _description.text.trim(),
        discountType: _type,
        value: value,
        minOrder: double.tryParse(_minOrder.text.trim()) ?? 0,
        startsAt: _startsAt,
        endsAt: _endsAt,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      setState(() {
        _saving = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tr('New offer'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: _tr('Title (e.g. Friday discount)'),
                border: const OutlineInputBorder(),
              ),
            ),
            TextField(
              controller: _description,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: _tr('Details (optional)'),
                border: const OutlineInputBorder(),
              ),
            ),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'percent', label: Text(_tr('% off'))),
                ButtonSegment(value: 'amount', label: Text(_tr('DZD off'))),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _value,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: _tr(
                        _type == 'percent' ? 'Discount %' : 'Amount off (DZD)',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _minOrder,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: _tr('Minimum order (optional)'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.play_circle_outline),
              title: Text(_tr('Starts')),
              subtitle: Text(_startsAt == null ? _tr('Now') : _when(_startsAt)),
              trailing: TextButton(
                onPressed: () async {
                  final picked = await _pick(_startsAt);
                  if (picked != null) setState(() => _startsAt = picked);
                },
                child: Text(_tr('Change')),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.stop_circle_outlined),
              title: Text(_tr('Ends')),
              subtitle: Text(
                _endsAt == null
                    ? _tr('No end date (until you pause or delete it)')
                    : _when(_endsAt),
              ),
              trailing: Wrap(
                children: [
                  if (_endsAt != null)
                    IconButton(
                      tooltip: _tr('No end date'),
                      onPressed: () => setState(() => _endsAt = null),
                      icon: const Icon(Icons.clear),
                    ),
                  TextButton(
                    onPressed: () async {
                      final picked = await _pick(_endsAt);
                      if (picked != null) setState(() => _endsAt = picked);
                    },
                    child: Text(_tr('Change')),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: SnakoColors.harissa)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_tr(_saving ? 'Saving…' : 'Create offer')),
            ),
          ],
        ),
      ),
    );
  }
}

/// A short note customers see on the store page, removable at any time.
class _StoreNoteCard extends StatefulWidget {
  final String restaurantId;
  const _StoreNoteCard({required this.restaurantId});

  @override
  State<_StoreNoteCard> createState() => _StoreNoteCardState();
}

class _StoreNoteCardState extends State<_StoreNoteCard> {
  static const _quick = [
    'It may take longer than usual, we are very busy.',
    'We are overloaded right now, thank you for your patience.',
    'Some dishes are not available today.',
    'We close early today.',
  ];
  final _text = TextEditingController();
  int? _hours;
  bool _saving = false;

  String _tr(String text) => AppStrings.translate(context, text);

  DocumentReference<Map<String, dynamic>> get _ref => FirebaseFirestore.instance
      .collection('restaurants')
      .doc(widget.restaurantId);

  Future<void> _save() async {
    if (_text.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      await _ref.update({
        'storeNote': {
          'text': _text.text.trim(),
          'until':
              _hours == null
                  ? null
                  : Timestamp.fromDate(
                    DateTime.now().add(Duration(hours: _hours!)),
                  ),
          'at': FieldValue.serverTimestamp(),
        },
      });
      _text.clear();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _ref.snapshots(),
          builder: (context, snapshot) {
            final note = StoreNote.from(snapshot.data?.data());
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _tr('Note to customers'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  _tr(
                    'Shown on your store page, for example when you are very busy.',
                  ),
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 12),
                if (note != null) ...[
                  StoreNoteBanner(note: note),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed:
                          () => _ref.update({'storeNote': FieldValue.delete()}),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(_tr('Delete note')),
                    ),
                  ),
                ],
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final text in _quick)
                      ActionChip(
                        label: Text(_tr(text)),
                        onPressed: () => setState(() => _text.text = _tr(text)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _text,
                  maxLength: 200,
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: _tr('Your note'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                DropdownButtonFormField<int?>(
                  value: _hours,
                  decoration: InputDecoration(
                    labelText: _tr('Show it for'),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(_tr('Until I delete it')),
                    ),
                    DropdownMenuItem(value: 1, child: Text(_tr('1 hour'))),
                    DropdownMenuItem(value: 3, child: Text(_tr('3 hours'))),
                    DropdownMenuItem(
                      value: 24,
                      child: Text(_tr('Today (24 hours)')),
                    ),
                  ],
                  onChanged: (v) => setState(() => _hours = v),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_tr(note == null ? 'Show note' : 'Replace note')),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
