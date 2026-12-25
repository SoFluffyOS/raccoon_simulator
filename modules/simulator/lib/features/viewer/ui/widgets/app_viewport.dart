import 'package:flutter/widgets.dart';
import 'package:raccoon_runtime/raccoon_runtime.dart';
import 'package:raccoon_view/raccoon_view.dart';
import 'package:simulator/design/design.dart';
import 'package:simulator/features/viewer/models/models.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// The hosted app at [preset]'s size: the whole viewport for Fit, else the
/// device's logical size at its pixel ratio, scaled down to fit.
class AppViewport extends StatelessWidget {
  const AppViewport({
    super.key,
    required this.connection,
    required this.preset,
    required this.touch,
  });

  /// Wraps exactly the app's pixels, for screenshots.
  static const screenKey = ValueKey('simulator-screen');

  final RunnerConnection connection;
  final SizePreset preset;

  /// Whether the mouse goes to the app as a finger.
  final bool touch;

  @override
  Widget build(BuildContext context) {
    final screen = RepaintBoundary(
      key: screenKey,
      child: RaccoonView(
        connection: connection,
        pixelRatio: preset.pixelRatio,
        touch: touch,
      ),
    );
    final size = preset.size;
    if (size == null) return screen;
    // On a canvas: a dot grid, an edge, the size in a corner, so the space
    // around a phone-sized app reads as a drawing board.
    return RaccoonCanvas(
      size: size,
      pixelRatio: preset.pixelRatio,
      ink: Palette.border,
      labelStyle: context.fluffyTheme.typography.caption2,
      padding: EdgeInsets.all(Spacing.d16),
      child: screen,
    );
  }
}
