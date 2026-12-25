import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:simulator/features/viewer/view_models/view_models.dart';
import 'package:simulator/ui/widgets/widgets.dart';

/// The toolbar's touch mode button, for the one app and the board alike.
class TouchButtonFrame extends StatelessWidget {
  const TouchButtonFrame({super.key});

  static const buttonKey = ValueKey('toolbar-touch');

  @override
  Widget build(BuildContext context) {
    final touchMode = context.select<ViewerViewModel, bool>(
      (viewModel) => viewModel.touchMode,
    );
    return IconToolButton(
      key: buttonKey,
      icon: LucideIcons.pointer,
      tooltip: switch (touchMode) {
        true => 'Touch mode on: drag to scroll, like a finger',
        false => 'Touch mode off: the mouse is a mouse',
      },
      selected: touchMode,
      onTap: context.read<ViewerViewModel>().toggleTouchMode,
    );
  }
}
