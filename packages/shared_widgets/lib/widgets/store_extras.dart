import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

/// A store's note to customers (restaurants/{id}.storeNote), e.g. "it may
/// take longer, we are very busy". Hidden once its end time has passed.
class StoreNote {
  final String text;
  final DateTime? until;
  const StoreNote(this.text, this.until);

  static StoreNote? from(Map<String, dynamic>? restaurant) {
    final raw = restaurant?['storeNote'];
    if (raw is! Map) return null;
    final text = (raw['text'] as String? ?? '').trim();
    final until = raw['until'] is Timestamp ? (raw['until'] as Timestamp).toDate() : null;
    if (text.isEmpty || (until != null && until.isBefore(DateTime.now()))) {
      return null;
    }
    return StoreNote(text, until);
  }
}

class StoreNoteBanner extends StatelessWidget {
  final StoreNote note;
  const StoreNoteBanner({super.key, required this.note});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.campaign_outlined, color: Colors.amber),
          const SizedBox(width: 10),
          Expanded(child: Text(note.text)),
        ],
      ),
    );
  }
}

/// Live note and running offers of one store, for its page in the customer
/// app.
class StoreExtrasPanel extends StatelessWidget {
  final String restaurantId;
  const StoreExtrasPanel({super.key, required this.restaurantId});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream:
              FirebaseFirestore.instance
                  .collection('restaurants')
                  .doc(restaurantId)
                  .snapshots(),
          builder: (context, snapshot) {
            final note = StoreNote.from(snapshot.data?.data());
            if (note == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StoreNoteBanner(note: note),
            );
          },
        ),
        StreamBuilder<List<StoreOffer>>(
          stream: OfferService.runningForStore(restaurantId),
          builder: (context, snapshot) {
            final offers = snapshot.data ?? const <StoreOffer>[];
            if (offers.isEmpty) return const SizedBox.shrink();
            return Column(
              children: [
                for (final offer in offers)
                  Card(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                    child: ListTile(
                      leading: const Icon(Icons.local_offer),
                      title: Text('${offer.title}  ${offer.badge}'),
                      subtitle: Text(
                        [
                          if ((offer.description ?? '').isNotEmpty) offer.description!,
                          if (offer.minOrder > 0)
                            AppStrings.format(
                              context,
                              'From {amount}',
                              values: {'amount': Formatters.formatPrice(offer.minOrder)},
                            ),
                          if (offer.endsAt != null)
                            '${AppStrings.translate(context, 'Until')} ${Formatters.formatDateTime(offer.endsAt!)}',
                          AppStrings.translate(context, 'Applied automatically in your cart.'),
                        ].join(' · '),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            );
          },
        ),
      ],
    );
  }
}
