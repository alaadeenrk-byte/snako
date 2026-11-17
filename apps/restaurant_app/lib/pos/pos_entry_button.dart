import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import '../providers/auth_provider.dart';

/// "Mode Caisse" button, shown only to stores in the pilot: the Snako team
/// sets `posEnabled: true` on the store (stores cannot set it themselves).
class PosEntryButton extends StatelessWidget {
  const PosEntryButton({super.key});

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
        if (snapshot.data?.data()?['posEnabled'] != true) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SnakoColors.semoule,
              foregroundColor: SnakoColors.cafeNoir,
            ),
            icon: const Icon(Icons.point_of_sale),
            label: Text(AppStrings.translate(context, 'Cashier mode')),
            onPressed: () => Navigator.of(context).pushNamed('/pos'),
          ),
        );
      },
    );
  }
}
