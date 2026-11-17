import 'package:flutter/material.dart';

/// Window size classes used across the apps.
///
/// compact  < 600   phones
/// medium   < 1024  tablets, small windows
/// expanded < 1600  laptops, desktops
/// large   >= 1600  large monitors, TVs
enum ScreenSize { compact, medium, expanded, large }

abstract final class Breakpoints {
  static const double medium = 600;
  static const double expanded = 1024;
  static const double large = 1600;

  static ScreenSize fromWidth(double width) {
    if (width >= large) return ScreenSize.large;
    if (width >= expanded) return ScreenSize.expanded;
    if (width >= medium) return ScreenSize.medium;
    return ScreenSize.compact;
  }
}

extension ResponsiveContext on BuildContext {
  ScreenSize get screenSize =>
      Breakpoints.fromWidth(MediaQuery.sizeOf(this).width);

  bool get isCompact => screenSize == ScreenSize.compact;

  /// Picks a value for the current size class, falling back to the next
  /// smaller one that was given.
  T responsive<T>({required T compact, T? medium, T? expanded, T? large}) {
    switch (screenSize) {
      case ScreenSize.large:
        return large ?? expanded ?? medium ?? compact;
      case ScreenSize.expanded:
        return expanded ?? medium ?? compact;
      case ScreenSize.medium:
        return medium ?? compact;
      case ScreenSize.compact:
        return compact;
    }
  }
}

/// How wide a page may grow on large screens.
enum PageWidth {
  /// Forms, auth and settings pages.
  form(560),

  /// Lists, details and dashboards.
  content(1200),

  /// Maps and pages that manage their own layout.
  full(double.infinity);

  const PageWidth(this.maxWidth);
  final double maxWidth;
}

/// Centers [child] and caps its width. The MediaQuery width seen by the
/// child is reduced to match, so screens that size themselves from
/// MediaQuery keep working.
class ResponsivePage extends StatelessWidget {
  final PageWidth width;
  final Widget child;

  const ResponsivePage({
    super.key,
    this.width = PageWidth.content,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = width.maxWidth;
    final mediaQuery = MediaQuery.of(context);
    if (mediaQuery.size.width <= maxWidth) return child;

    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: MediaQuery(
            data: mediaQuery.copyWith(
              size: Size(maxWidth, mediaQuery.size.height),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Centers [child] with a maximum width, for use inside a page body.
class ResponsiveCenter extends StatelessWidget {
  final double maxWidth;
  final Widget child;

  const ResponsiveCenter({
    super.key,
    this.maxWidth = 1200,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Wraps every route builder in a [ResponsivePage]. Routes not listed in
/// [widths] use [defaultWidth].
Map<String, WidgetBuilder> responsiveRoutes(
  Map<String, WidgetBuilder> routes, {
  Map<String, PageWidth> widths = const {},
  PageWidth defaultWidth = PageWidth.content,
}) {
  return routes.map(
    (name, builder) => MapEntry(
      name,
      (context) => ResponsivePage(
        width: widths[name] ?? defaultWidth,
        child: builder(context),
      ),
    ),
  );
}

/// App-wide adjustments, for MaterialApp.builder: larger text on big
/// screens viewed from a distance (TVs, large monitors).
class ResponsiveAppFrame extends StatelessWidget {
  final Widget? child;

  const ResponsiveAppFrame({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final width = mediaQuery.size.width;
    final minScale =
        width >= 2400
            ? 1.3
            : width >= Breakpoints.large
            ? 1.12
            : 1.0;
    final current = mediaQuery.textScaler.scale(1);

    return MediaQuery(
      data:
          current >= minScale
              ? mediaQuery
              : mediaQuery.copyWith(textScaler: TextScaler.linear(minScale)),
      child: child ?? const SizedBox.shrink(),
    );
  }
}

class ResponsiveNavDestination {
  final Widget icon;
  final Widget? selectedIcon;
  final String label;

  const ResponsiveNavDestination({
    required this.icon,
    this.selectedIcon,
    required this.label,
  });
}

/// Bottom navigation on phones, a navigation rail beside the content on
/// tablets, desktops and TVs. Tab bodies are capped at [PageWidth.content].
class ResponsiveNavScaffold extends StatelessWidget {
  final List<ResponsiveNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;

  const ResponsiveNavScaffold({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final size = context.screenSize;

    if (size == ScreenSize.compact) {
      return Scaffold(
        body: body,
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: selectedIndex,
          onTap: onDestinationSelected,
          items: [
            for (final d in destinations)
              BottomNavigationBarItem(
                icon: d.icon,
                activeIcon: d.selectedIcon,
                label: d.label,
              ),
          ],
        ),
      );
    }

    final extended = size == ScreenSize.expanded || size == ScreenSize.large;
    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            right: false,
            child: NavigationRail(
              extended: extended,
              minExtendedWidth: 200,
              labelType:
                  extended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: d.icon,
                    selectedIcon: d.selectedIcon,
                    label: Text(d.label),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(
            child: ResponsivePage(width: PageWidth.content, child: body),
          ),
        ],
      ),
    );
  }
}
