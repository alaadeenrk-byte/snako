import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/share_link_service.dart';

/// Bottom sheet that shares one link: a QR code to scan, the link with a
/// copy button, and buttons for the common social and messaging apps.
class ShareLinkSheet extends StatelessWidget {
  final Uri link;
  final String message;
  final String? subject;

  const ShareLinkSheet({
    super.key,
    required this.link,
    required this.message,
    this.subject,
  });

  static Future<void> show(
    BuildContext context, {
    required Uri link,
    required String message,
    String? subject,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (_) => ShareLinkSheet(link: link, message: message, subject: subject),
    );
  }

  String get _text => '$message\n$link';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final encodedText = Uri.encodeComponent(_text);
    final encodedLink = Uri.encodeComponent(link.toString());

    final targets = <_ShareTarget>[
      _ShareTarget(
        'WhatsApp',
        Icons.chat,
        const Color(0xFF25D366),
        open: Uri.parse('https://wa.me/?text=$encodedText'),
      ),
      _ShareTarget(
        'Facebook',
        Icons.facebook,
        const Color(0xFF1877F2),
        open: Uri.parse(
          'https://www.facebook.com/sharer/sharer.php?u=$encodedLink',
        ),
      ),
      _ShareTarget(
        'Messenger',
        Icons.forum,
        const Color(0xFF0084FF),
        open: Uri.parse('fb-messenger://share/?link=$encodedLink'),
      ),
      _ShareTarget(
        'Instagram',
        Icons.camera_alt_outlined,
        const Color(0xFFE1306C),
        open: Uri.parse('https://www.instagram.com/'),
        copyFirst: true,
      ),
      _ShareTarget(
        'TikTok',
        Icons.music_note,
        const Color(0xFF111111),
        open: Uri.parse('https://www.tiktok.com/'),
        copyFirst: true,
      ),
      _ShareTarget(
        'Telegram',
        Icons.send,
        const Color(0xFF229ED9),
        open: Uri.parse(
          'https://t.me/share/url?url=$encodedLink'
          '&text=${Uri.encodeComponent(message)}',
        ),
      ),
      _ShareTarget(
        'X',
        Icons.alternate_email,
        const Color(0xFF000000),
        open: Uri.parse(
          'https://twitter.com/intent/tweet?url=$encodedLink'
          '&text=${Uri.encodeComponent(message)}',
        ),
      ),
      _ShareTarget(
        'SMS',
        Icons.sms_outlined,
        const Color(0xFF2EC4A0),
        open: Uri.parse('sms:?&body=$encodedText'),
      ),
      _ShareTarget(
        'Email',
        Icons.email_outlined,
        const Color(0xFF6D6D6D),
        open: Uri(
          scheme: 'mailto',
          query:
              'subject=${Uri.encodeComponent(subject ?? 'Snako')}'
              '&body=$encodedText',
        ),
      ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.translate(context, 'Share'),
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Center(child: LinkQrCode(link: link, size: 180)),
            const SizedBox(height: 6),
            Text(
              AppStrings.translate(context, 'Scan with a phone camera'),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      link.toString(),
                      maxLines: 2,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: Text(AppStrings.translate(context, 'Copy')),
                    onPressed: () => _copy(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 12,
              children: [
                for (final target in targets)
                  _ShareTargetButton(
                    target: target,
                    onTap: () => _openTarget(context, target),
                  ),
                if (ShareLinkService.hasSystemShare)
                  _ShareTargetButton(
                    target: _ShareTarget(
                      AppStrings.translate(context, 'More apps'),
                      Icons.more_horiz,
                      theme.colorScheme.primary,
                    ),
                    onTap:
                        () => ShareLinkService.systemShare(
                          link: link,
                          message: message,
                          subject: subject,
                        ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    final copied = await ShareLinkService.copy(link, context: context);
    if (!copied || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.translate(context, 'Link copied'))),
    );
  }

  Future<void> _openTarget(BuildContext context, _ShareTarget target) async {
    // Instagram and TikTok cannot receive a link from a web page; the link
    // is copied so it can be pasted into a story, post or bio.
    if (target.copyFirst) {
      final copied = await ShareLinkService.copyText(_text);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              copied
                  ? 'Link copied. Paste it in {app}.'
                  : 'Copy the link above, then paste it in {app}.',
              values: {'app': target.label},
            ),
          ),
        ),
      );
    }
    final destination = target.open;
    if (destination == null) return;
    var opened = false;
    try {
      opened = await launchUrl(
        destination,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Could not open {app}',
              values: {'app': target.label},
            ),
          ),
        ),
      );
    }
  }
}

/// A scannable QR code for [link] on a white card, readable in dark mode.
class LinkQrCode extends StatelessWidget {
  final Uri link;
  final double size;

  const LinkQrCode({super.key, required this.link, this.size = 160});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: QrImageView(
        data: link.toString(),
        size: size,
        backgroundColor: Colors.white,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Color(0xFF1E1A1D),
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Color(0xFF1E1A1D),
        ),
      ),
    );
  }
}

/// Dialog with one QR code per Snako app, for quick scanning in person.
class AppQrCodesDialog extends StatelessWidget {
  /// Optional referral code added to the driver and restaurant app links.
  final String? referralCode;

  const AppQrCodesDialog({super.key, this.referralCode});

  static Future<void> show(BuildContext context, {String? referralCode}) {
    return showDialog<void>(
      context: context,
      builder: (_) => AppQrCodesDialog(referralCode: referralCode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apps = [
      (ShareAppTarget.customer, 'Customer app'),
      (ShareAppTarget.driver, 'Driver app'),
      (ShareAppTarget.restaurant, 'Restaurant app'),
    ];
    return AlertDialog(
      title: Text(AppStrings.translate(context, 'Snako app QR codes')),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final app in apps) ...[
                Text(
                  AppStrings.translate(context, app.$2),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                LinkQrCode(
                  link: ShareLinks.app(app.$1, referralCode: referralCode),
                  size: 150,
                ),
                const SizedBox(height: 20),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppStrings.translate(context, 'Close')),
        ),
      ],
    );
  }
}

class _ShareTarget {
  final String label;
  final IconData icon;
  final Color color;
  final Uri? open;
  final bool copyFirst;

  const _ShareTarget(
    this.label,
    this.icon,
    this.color, {
    this.open,
    this.copyFirst = false,
  });
}

class _ShareTargetButton extends StatelessWidget {
  final _ShareTarget target;
  final VoidCallback onTap;

  const _ShareTargetButton({required this.target, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: target.color,
                child: Icon(target.icon, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                target.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
