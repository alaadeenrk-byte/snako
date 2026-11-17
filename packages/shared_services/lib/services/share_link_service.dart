import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_utils/shared_utils.dart';

import '../widgets/share_link_sheet.dart';
import 'share_support_stub.dart'
    if (dart.library.js_interop) 'share_support_web.dart';

class ShareLinkService {
  /// Whether the device offers its own share menu (most phones do, many
  /// desktop browsers do not).
  static bool get hasSystemShare => canUseSystemShare;

  /// Shows the share panel: QR code, copy button and social apps. Without a
  /// [context] the system share menu is opened directly.
  static Future<void> share({
    required Uri link,
    required String message,
    String? subject,
    BuildContext? context,
  }) async {
    if (context != null && context.mounted) {
      await ShareLinkSheet.show(
        context,
        link: link,
        message: message,
        subject: subject,
      );
      return;
    }
    await systemShare(link: link, message: message, subject: subject);
  }

  /// Opens the device's own share menu (WhatsApp, Instagram, TikTok...).
  static Future<void> systemShare({
    required Uri link,
    required String message,
    String? subject,
  }) async {
    await Share.share('$message\n$link', subject: subject);
  }

  /// Copies [link] and returns true. Browsers may refuse clipboard access;
  /// then, when [context] is given, the link is shown with a copy button so
  /// the user can copy it by hand, and false is returned.
  static Future<bool> copy(Uri link, {BuildContext? context}) async {
    if (await copyText(link.toString())) return true;
    if (context == null || !context.mounted) return false;
    await showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(AppStrings.translate(dialogContext, 'Copy this link')),
            content: SelectableText(link.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(AppStrings.translate(dialogContext, 'Close')),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.copy),
                label: Text(AppStrings.translate(dialogContext, 'Copy')),
                onPressed: () async {
                  final copied = await copyText(link.toString());
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppStrings.translate(
                          dialogContext,
                          copied
                              ? 'Link copied'
                              : 'Press and hold the link to copy it',
                        ),
                      ),
                    ),
                  );
                  if (copied) Navigator.of(dialogContext).pop();
                },
              ),
            ],
          ),
    );
    return false;
  }

  /// Copies [text] with the clipboard API, falling back to the browser's
  /// older copy command. Returns whether either worked.
  static Future<bool> copyText(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (_) {
      return legacyCopy(text);
    }
  }
}
