import 'package:flutter/foundation.dart';
import 'package:simulator/features/viewer/models/models.dart';

/// What the viewport shows: one app at the size [preset], or the board,
/// every running device on one canvas.
final class ViewerViewModel extends ChangeNotifier {
  var _preset = SizePreset.fit;
  var _boardOn = false;

  /// The size one app shows at, and comes back to from the board.
  SizePreset get preset => _preset;

  /// [preset] while it is what shows; null on the board, where each frame
  /// has a size of its own.
  SizePreset? get shownPreset => switch (_boardOn) {
    true => null,
    false => _preset,
  };

  bool get boardOn => _boardOn;

  /// Shows the board, where every running device is, if it is not shown.
  void showBoard() {
    if (_boardOn) return;
    _boardOn = true;
    notifyListeners();
  }

  void toggleBoard() {
    _boardOn = !_boardOn;
    notifyListeners();
  }

  /// Shows one app at [preset], leaving the board if it is on.
  void select(SizePreset preset) {
    if (preset == shownPreset) return;
    _preset = preset;
    _boardOn = false;
    notifyListeners();
  }
}
