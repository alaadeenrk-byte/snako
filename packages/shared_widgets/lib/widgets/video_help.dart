import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/snako_theme.dart';

/// Short explainer videos (YouTube Shorts).
abstract final class SnakoVideos {
  /// How to use Snako on an iPhone (Home Screen, notifications).
  static const iphone = 'https://youtube.com/shorts/7H3E04K48Vg';

  /// How to register as a driver.
  static const driverRegistration = 'https://youtube.com/shorts/1eUn6s9LB9Q';

  /// How the affiliate program works.
  static const affiliate = 'https://youtube.com/shorts/CesirMmFzAA';

  /// Opens [url] in the YouTube app or a new browser tab.
  static Future<void> open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
}

/// A button that opens an explainer video.
class VideoHelpButton extends StatelessWidget {
  final String label;
  final String url;
  final bool filled;

  const VideoHelpButton({
    required this.label,
    required this.url,
    this.filled = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final text = Text(AppStrings.translate(context, label));
    const icon = Icon(Icons.play_circle_fill);
    void open() => SnakoVideos.open(url);
    return filled
        ? FilledButton.icon(onPressed: open, icon: icon, label: text)
        : OutlinedButton.icon(onPressed: open, icon: icon, label: text);
  }
}

/// On iPhone and iPad browsers, shows a window over the app each time it
/// opens, with the iPhone video ([SnakoVideos.iphone]), until the user ticks
/// "Don't show this again". Place it in `MaterialApp.builder`; it needs no
/// Navigator.
class IosVideoPrompt extends StatefulWidget {
  final Widget? child;

  const IosVideoPrompt({required this.child, super.key});

  @override
  State<IosVideoPrompt> createState() => _IosVideoPromptState();
}

class _IosVideoPromptState extends State<IosVideoPrompt> {
  static const _hiddenKey = 'snako.iosVideoHidden';
  bool _visible = false;
  bool _dontShowAgain = false;

  @override
  void initState() {
    super.initState();
    if (isIosDevice()) _decide();
  }

  Future<void> _decide() async {
    var hidden = false;
    try {
      hidden =
          (await SharedPreferences.getInstance()).getBool(_hiddenKey) ?? false;
    } catch (_) {}
    if (!hidden && mounted) setState(() => _visible = true);
  }

  Future<void> _close() async {
    setState(() => _visible = false);
    if (_dontShowAgain) {
      try {
        await (await SharedPreferences.getInstance()).setBool(_hiddenKey, true);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child ?? const SizedBox.shrink();
    if (!_visible) return child;
    String tr(String text) => AppStrings.translate(context, text);
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: GestureDetector(
            onTap: _close,
            child: const ColoredBox(color: Color(0x99000000)),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                color: scheme.surface,
                elevation: 12,
                borderRadius: BorderRadius.circular(24),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: IconButton(
                          tooltip: tr('Close'),
                          onPressed: _close,
                          icon: const Icon(Icons.close),
                        ),
                      ),
                      Icon(Icons.phone_iphone, size: 48, color: scheme.primary),
                      const SizedBox(height: 12),
                      Text(
                        tr('Important for iPhone users'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr(
                          'Watch this short video to set up Snako on your iPhone, so it works well and you get your notifications.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const VideoHelpButton(
                        label: 'Watch the video',
                        url: SnakoVideos.iphone,
                        filled: true,
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        value: _dontShowAgain,
                        onChanged:
                            (value) =>
                                setState(() => _dontShowAgain = value ?? false),
                        title: Text(tr("Don't show this again")),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                      TextButton(onPressed: _close, child: Text(tr('Close'))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The first time a screen using it opens on a device, offers a video
/// (like the partner app's sign-up video). Shown once per device.
class VideoTutorialPrompt extends StatefulWidget {
  final Widget child;
  final String title;
  final String message;
  final String url;

  /// Remembers on this device that the video was offered.
  final String shownKey;

  const VideoTutorialPrompt({
    required this.child,
    required this.title,
    required this.message,
    required this.url,
    required this.shownKey,
    super.key,
  });

  @override
  State<VideoTutorialPrompt> createState() => _VideoTutorialPromptState();
}

class _VideoTutorialPromptState extends State<VideoTutorialPrompt> {
  // Login and signup both use it; check once per run for each key.
  static final _checked = <String>{};

  @override
  void initState() {
    super.initState();
    if (_checked.add(widget.shownKey)) {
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
    if (prefs.getBool(widget.shownKey) == true) return;
    await prefs.setBool(widget.shownKey, true);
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
            title: Text(tr(widget.title), textAlign: TextAlign.center),
            content: Text(tr(widget.message), textAlign: TextAlign.center),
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
                  SnakoVideos.open(widget.url);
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
