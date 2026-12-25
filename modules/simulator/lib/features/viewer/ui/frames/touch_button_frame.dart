import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:simulator/features/viewer/view_models/view_models.dart';
import 'package:simulator/ui/widgets/widgets.dart';

/// The toolbar's touch mode button. Inert on the board, whose frames take
/// the mouse as a mouse.
class TouchButtonFrame extends StatelessWidget {
  const TouchButtonFrame({super.key});

  static const buttonKey = ValueKey('toolbar-touch');

  @override
  Widget build(BuildContext context) {
    final touchMode = context.select<ViewerViewModel, bool>(
      (viewModel) => viewModel.touchMode,
    );
    final boardOn = context.select<ViewerViewModel, bool>(
      (viewModel) => viewModel.boardOn,
    );
    final viewModel = context.read<ViewerViewModel>();
    return IconToolButton(
      key: buttonKey,
      icon: LucideIcons.pointer,
      tooltip: switch ((boardOn, touchMode)) {
        (true, _) => 'Touch mode: not on the board',
        (false, true) => 'Touch mode on: drag to scroll, like a finger',
        (false, false) => 'Touch mode off: the mouse is a mouse',
      },
      selected: touchMode && !boardOn,
      onTap: switch (boardOn) {
        true => null,
        false => viewModel.toggleTouchMode,
      },
    );
  }
}
