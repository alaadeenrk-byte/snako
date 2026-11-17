import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

class ShareAppsSheet extends StatelessWidget {
  /// Signed-in user; when they are an affiliate, the QR codes carry their
  /// referral code.
  final String? userId;

  const ShareAppsSheet({super.key, this.userId});

  static Future<ShareAppTarget?> show(BuildContext context, {String? userId}) {
    return showModalBottomSheet<ShareAppTarget>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ShareAppsSheet(userId: userId),
    );
  }

  Future<void> _showQrCodes(BuildContext context) async {
    String? referralCode;
    final uid = userId;
    if (uid != null) {
      try {
        referralCode =
            (await AffiliateProgramService().getMember(uid))?.referralCode;
      } catch (_) {}
    }
    if (!context.mounted) return;
    await AppQrCodesDialog.show(context, referralCode: referralCode);
  }

  @override
  Widget build(BuildContext context) {
    final options = [
      (ShareAppTarget.customer, 'Customer app', Icons.shopping_bag_outlined),
      (ShareAppTarget.driver, 'Driver app', Icons.delivery_dining),
      (ShareAppTarget.restaurant, 'Restaurant app', Icons.restaurant_outlined),
    ];

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(
              AppStrings.translate(context, 'Choose an app to share'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          ...options.map(
            (option) => ListTile(
              leading: Icon(option.$3),
              title: Text(AppStrings.translate(context, option.$2)),
              onTap: () => Navigator.of(context).pop(option.$1),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.qr_code_2),
            title: Text(AppStrings.translate(context, 'Show QR codes')),
            subtitle: Text(
              AppStrings.translate(
                context,
                'One code per app, for quick scanning',
              ),
            ),
            onTap: () => _showQrCodes(context),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Text(
              AppStrings.translate(
                context,
                'Customer-app shares are free. Only driver and restaurant app links shared by enrolled affiliates count.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
