import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// Dashboard shortcut to outside deliveries (stores and customers not on
/// Snako). The QR codes' web page invites them to join Snako: for an active
/// affiliate with the driver's referral link, otherwise with the normal links.
class OutsideDeliveryCard extends StatelessWidget {
  final String driverId;

  const OutsideDeliveryCard({required this.driverId, super.key});

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream:
          FirebaseFirestore.instance
              .collection('affiliateMembers')
              .doc(driverId)
              .snapshots(),
      builder: (context, snapshot) {
        // Same rule as the server: only an active member's link counts.
        final affiliate = snapshot.data?.data()?['status'] == 'active';
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pushNamed('/outside-deliveries'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: SnakoColors.harissa.withValues(
                          alpha: 0.12,
                        ),
                        child: const Icon(
                          Icons.qr_code_2,
                          color: SnakoColors.harissa,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('Outside delivery'),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              tr(
                                'QR proof for stores and customers not on Snako',
                              ),
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color:
                          affiliate
                              ? SnakoColors.mintTea.withValues(alpha: 0.15)
                              : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          affiliate ? Icons.handshake : Icons.link,
                          size: 18,
                          color:
                              affiliate
                                  ? SnakoColors.mintTea
                                  : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(
                              affiliate
                                  ? 'Your QR codes include your affiliate link: stores and drivers who join from them count for you.'
                                  : 'Normal QR codes. Join the affiliate program in Profile to earn from people who join from them.',
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed:
                          () => Navigator.of(
                            context,
                          ).pushNamed('/outside-deliveries'),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: Text(tr('Open outside deliveries')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
