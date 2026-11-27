import 'package:flutter/widgets.dart';

import '../theme/sure_spacing.dart';

/// Bottom padding for a scrollable whose `Scaffold` draws no
/// `bottomNavigationBar`.
///
/// `Scaffold` strips `MediaQuery.padding.bottom` from the body only when it
/// puts something below it (a navigation bar or footer), and a `ListView` given
/// an explicit `padding` never adds the inset itself (Flutter only auto-pads
/// when `padding == null`). A screen with neither therefore lets its last card
/// slide under the Android navigation bar — the 3-button bar is ~48dp tall, so
/// a bare `SureSpacing.huge` (32dp) is not enough. [extra] is the visual gap
/// kept above the inset.
double listBottomPadding(
  BuildContext context, {
  double extra = SureSpacing.huge,
}) {
  return MediaQuery.paddingOf(context).bottom + extra;
}
