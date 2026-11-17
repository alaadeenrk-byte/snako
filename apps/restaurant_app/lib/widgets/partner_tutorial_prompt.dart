import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// The first time the partner app opens on a device, offers the YouTube
/// video that shows how to create a Snako Partner account. Shown once.
class PartnerTutorialPrompt extends StatefulWidget {
  final Widget child;

  const PartnerTutorialPrompt({super.key, required this.child});

  static const videoUrl = 'https://www.youtube.com/watch?v=11vo32V-K58';
  static const _shownKey = 'snako.partnerTutorialShown';

  @override
  State<PartnerTutorialPrompt> createState() => _PartnerTutorialPromptState();
}

class _PartnerTutorialPromptState extends State<PartnerTutorialPrompt> {
  // Login and signup both use this widget; check only once per run.
  static bool _checked = false;

  @override
  void initState() {
    super.initState();
    if (!_checked) {
      _checked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
    }
  }

  Future<void> _maybeShow() async {
    SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    if (prefs.getBool(PartnerTutorialPrompt._shownKey) == true) return;
    await prefs.setBool(PartnerTutorialPrompt._shownKey, true);
    if (!mounted) return;
    String tr(String text) => AppStrings.translate(context, text);
    await showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            icon: const Icon(
              Icons.play_circle_fill,
              color: SnakoColors.harissa,
              size: 56,
            ),
            title: Text(
              tr('Welcome to Snako Partner'),
              textAlign: TextAlign.center,
            ),
            content: Text(
              tr(
                'Watch this short video to see how to create your Snako Partner account step by step.',
              ),
              textAlign: TextAlign.center,
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(tr('Later')),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: SnakoColors.harissa,
                ),
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  launchUrl(
                    Uri.parse(PartnerTutorialPrompt.videoUrl),
                    mode: LaunchMode.externalApplication,
                  );
                },
                icon: const Icon(Icons.smart_display),
                label: Text(tr('Watch the video')),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
