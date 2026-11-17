import 'package:flutter/material.dart';

/// Round photo that falls back to [fallback] when there is no URL or the
/// image cannot be loaded. Unlike CircleAvatar.backgroundImage, a photo that
/// fails to decode does not break painting of the rest of the screen.
class NetworkAvatar extends StatelessWidget {
  final String? url;
  final double radius;
  final Widget fallback;
  final Color? backgroundColor;

  const NetworkAvatar({
    super.key,
    required this.url,
    required this.fallback,
    this.radius = 20,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final link = url?.trim() ?? '';
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child:
          link.isEmpty
              ? fallback
              : ClipOval(
                child: Image.network(
                  link,
                  width: radius * 2,
                  height: radius * 2,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => fallback,
                ),
              ),
    );
  }
}
