import 'package:flutter/material.dart';

/// Responsive breakpoints following Material 3 adaptive layout guidelines.
///
/// - **compact**: phones (width < 600)
/// - **medium**: small tablets, large phones in landscape (600 ≤ width < 840)
/// - **expanded**: large tablets, desktops (width ≥ 840)
enum LayoutSize { compact, medium, expanded }

class ResponsiveLayout {
  static const double compactBreakpoint = 600;
  static const double mediumBreakpoint = 840;
  static const double expandedBreakpoint = 1200;

  /// Determine the current layout size from context.
  static LayoutSize of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= mediumBreakpoint) return LayoutSize.expanded;
    if (width >= compactBreakpoint) return LayoutSize.medium;
    return LayoutSize.compact;
  }

  /// Whether the layout is wide enough to show a persistent side panel.
  static bool showSidePanel(BuildContext context) {
    return of(context) == LayoutSize.expanded;
  }

  /// Whether we're in landscape orientation.
  static bool isLandscape(BuildContext context) {
    return MediaQuery.orientationOf(context) == Orientation.landscape;
  }

  /// Search bar max width — capped on wide screens so it doesn't stretch edge to edge.
  static double searchBarMaxWidth(BuildContext context) {
    final layout = of(context);
    switch (layout) {
      case LayoutSize.compact:
        return double.infinity;
      case LayoutSize.medium:
        return 480;
      case LayoutSize.expanded:
        return 520;
    }
  }

  /// Side panel width for location details on expanded layouts.
  static double sidePanelWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= expandedBreakpoint) return 380;
    return 340;
  }

  /// Horizontal padding for the search bar.
  static double searchBarHorizontalPadding(BuildContext context) {
    final layout = of(context);
    switch (layout) {
      case LayoutSize.compact:
        return 16;
      case LayoutSize.medium:
        return 24;
      case LayoutSize.expanded:
        return 24;
    }
  }

  /// Bottom offset for control buttons — accounts for bottom sheet on compact.
  static double controlButtonsBottom(BuildContext context, {bool hasBottomSheet = false}) {
    final layout = of(context);
    if (layout == LayoutSize.expanded) return 24;
    return hasBottomSheet ? 140 : 100;
  }

  /// Drawer width for side panel mode.
  static double drawerWidth(BuildContext context) {
    final layout = of(context);
    switch (layout) {
      case LayoutSize.compact:
        return 304; // Default flutter drawer width
      case LayoutSize.medium:
        return 320;
      case LayoutSize.expanded:
        return 340;
    }
  }
}
