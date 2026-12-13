import 'package:flutter/material.dart';

/// Screen size breakpoints for mobile, tablet, and desktop/web layouts.
class ResponsiveBreakpoints {
  ResponsiveBreakpoints._();

  static const double tablet = 600;
  static const double desktop = 1024;
  static const double maxContentWidth = 1120;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tablet;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= tablet && width < desktop;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktop;

  /// Returns the recommended column count for responsive grids.
  static int gridColumns(BuildContext context, {int maxColumns = 3}) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= desktop) return maxColumns;
    if (width >= tablet) return maxColumns >= 2 ? 2 : 1;
    return 1;
  }
}

/// Centers content within a max width and applies responsive horizontal padding.
class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = ResponsiveBreakpoints.maxContentWidth,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = ResponsiveBreakpoints.isMobile(context)
        ? 16.0
        : ResponsiveBreakpoints.isTablet(context)
            ? 24.0
            : 32.0;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ??
              EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 16),
          child: child,
        ),
      ),
    );
  }
}
