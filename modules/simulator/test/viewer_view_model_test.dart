import 'package:flutter_test/flutter_test.dart';
import 'package:simulator/features/viewer/viewer.dart';
import 'package:simulator/services/services.dart';

void main() {
  late MemorySettingsStore settings;
  late ViewerViewModel viewer;
  late int notified;

  setUp(() {
    settings = MemorySettingsStore();
    notified = 0;
    viewer = ViewerViewModel(settings: settings)..addListener(() => notified++);
  });

  tearDown(() => viewer.dispose());

  test('keeps the selected preset', () {
    viewer
      ..select(SizePreset.tablet)
      ..select(SizePreset.tablet);

    expect(viewer.preset, SizePreset.tablet);
    expect(viewer.shownPreset, SizePreset.tablet);
    expect(notified, 1);
  });

  test('picking a size leaves the board, the last one too', () {
    viewer
      ..select(SizePreset.phone)
      ..showBoard();
    expect(viewer.shownPreset, isNull);
    expect(viewer.preset, SizePreset.phone);

    viewer.select(SizePreset.phone);
    expect(viewer.boardOn, isFalse);
    expect(viewer.shownPreset, SizePreset.phone);

    viewer
      ..showBoard()
      ..select(SizePreset.tablet);
    expect(viewer.boardOn, isFalse);
    expect(viewer.shownPreset, SizePreset.tablet);
  });

  test('touch mode is on until turned off, and stays off', () async {
    await viewer.init();
    expect(viewer.touchMode, isTrue);

    await viewer.toggleTouchMode();
    expect(viewer.touchMode, isFalse);
    expect(notified, 1);

    final next = ViewerViewModel(settings: settings);
    addTearDown(next.dispose);
    await next.init();
    expect(next.touchMode, isFalse);
  });
}
