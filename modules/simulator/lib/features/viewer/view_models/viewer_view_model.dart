import 'package:flutter/foundation.dart';
import 'package:simulator/features/viewer/models/models.dart';
import 'package:simulator/services/settings_store.dart';

/// What the viewport shows: one app at the size [preset], or the board,
/// every running device on one canvas; and whether the mouse is a finger.
final class ViewerViewModel extends ChangeNotifier {
  ViewerViewModel({required SettingsStore settings}) : _settings = settings;

  final SettingsStore _settings;
  var _preset = SizePreset.fit;
  var _boardOn = false;
  var _touchMode = true;
  var _disposed = false;

  /// The size one app shows at, and comes back to from the board.
  SizePreset get preset => _preset;

  /// [preset] while it is what shows; null on the board, where each frame
  /// has a size of its own.
  SizePreset? get shownPreset => switch (_boardOn) {
    true => null,
    false => _preset,
  };

  bool get boardOn => _boardOn;

  /// Whether the mouse goes to the app as a finger, as in a phone's
  /// simulator: lists drag and fling. On until the user turns it off.
  bool get touchMode => _touchMode;

  /// Loads the saved touch mode.
  Future<void> init() async {
    final saved = await _settings.touchMode() ?? true;
    if (_disposed || saved == _touchMode) return;
    _touchMode = saved;
    notifyListeners();
  }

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

  Future<void> toggleTouchMode() async {
    _touchMode = !_touchMode;
    notifyListeners();
    await _settings.setTouchMode(_touchMode);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
