import 'package:flutter_test/flutter_test.dart';
import 'package:simulator/features/viewer/viewer.dart';

void main() {
  late ViewerViewModel viewer;
  late int notified;

  setUp(() {
    notified = 0;
    viewer = ViewerViewModel()..addListener(() => notified++);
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
}
