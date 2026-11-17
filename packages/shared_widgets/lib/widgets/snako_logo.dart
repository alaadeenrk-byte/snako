import 'package:flutter/material.dart';

class SnakoLogo extends StatelessWidget {
  const SnakoLogo({super.key, this.width = 240, this.height = 74, this.label});

  final double width;
  final double height;

  /// Which app this is (e.g. 'Driver', 'Partner'), shown under the logo.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final asset =
        Theme.of(context).brightness == Brightness.dark
            ? 'packages/shared_widgets/assets/brand/snako-bilingual-reverse-noir.png'
            : 'packages/shared_widgets/assets/brand/snako-bilingual-positive.png';

    final logo = Image.asset(
      asset,
      width: width,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: label == null ? 'Snako, سناكو' : 'Snako $label',
    );
    if (label == null) return logo;

    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        logo,
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label!.toUpperCase(),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
        ),
      ],
    );
  }
}
