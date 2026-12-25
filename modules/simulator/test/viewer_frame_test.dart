import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:raccoon/raccoon.dart';
import 'package:raccoon_runtime/raccoon_runtime.dart';
import 'package:raccoon_view/raccoon_view.dart';
import 'package:simulator/design/design.dart';
import 'package:simulator/features/features.dart' hide LogLine;
import 'package:simulator/services/services.dart';
import 'package:simulator/ui/ui.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

import 'support/fake_runner.dart';
import 'support/watched_folder.dart';

void main() {
  late Directory temp;
  late SessionService sessions;
  late ProjectViewModel project;
  late RunLog log;
  late RunViewModel run;
  late AgentRuns agentRuns;
  late ViewerViewModel viewer;
  late BoardViewModel board;
  late RuntimeViewModel runtime;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('simulator_viewer');
    sessions = SessionService(
      connect: (endpoint, {yields = false, claims = false}) =>
          RunnerClient.connect(
            endpoint,
            startupGrace: const Duration(milliseconds: 50),
          ),
      reconnectDelay: const Duration(milliseconds: 50),
    );
    project = ProjectViewModel(settings: MemorySettingsStore());
    log = RunLog();
    run = RunViewModel(log: log);
    agentRuns = AgentRuns(log: log);
    viewer = ViewerViewModel(settings: MemorySettingsStore());
    board = BoardViewModel(settings: MemorySettingsStore());
    final host = HostInfo(
      operatingSystem: 'linux',
      environment: {'HOME': temp.path, 'PATH': ''},
      temporaryDirectory: temp.path,
      workingDirectory: temp.path,
      executable: p.join(temp.path, 'raccoon_simulator'),
    );
    runtime = RuntimeViewModel(
      host: host,
      settings: MemorySettingsStore(),
      doctor: RuntimeDoctor(host: host),
      fixer: RuntimeFixer(host: host),
      onLine: (_) {},
      locateSdk: (_) => null,
      locateCheckout: (_) => null,
    );
  });

  tearDown(() {
    sessions.dispose();
    project.dispose();
    run.dispose();
    agentRuns.dispose();
    log.dispose();
    viewer.dispose();
    board.dispose();
    runtime.dispose();
    temp.deleteSync(recursive: true);
  });

  Future<void> openProject(String name) async {
    final directory = Directory(p.join(temp.path, name))..createSync();
    File(p.join(directory.path, 'pubspec.yaml')).writeAsStringSync(
      'name: $name\ndependencies:\n  flutter:\n    sdk: flutter\n',
    );
    await project.open(directory.path);
  }

  Widget app() => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: sessions),
      ChangeNotifierProvider.value(value: project),
      ChangeNotifierProvider.value(value: run),
      ChangeNotifierProvider.value(value: agentRuns),
      ChangeNotifierProvider.value(value: viewer),
      ChangeNotifierProvider.value(value: board),
      ChangeNotifierProvider.value(value: runtime),
    ],
    child: FluffyTheme(
      data: SimulatorTheme.data,
      child: Directionality(
        textDirection: TextDirection.ltr,
        // The window's overlay, which WidgetsApp gives the real one: the
        // startup failure's words select.
        child: Overlay(
          initialEntries: [OverlayEntry(builder: (_) => const ViewerFrame())],
        ),
      ),
    ),
  );

  Future<void> until(bool Function() condition) async {
    for (var i = 0; i < 100; i++) {
      if (condition()) return;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    fail('condition not met in time');
  }

  RunnerConnection shownConnection(WidgetTester tester) =>
      tester.widget<RaccoonView>(find.byType(RaccoonView)).connection;

  testWidgets('waits for an app to run from an editor', (tester) async {
    await tester.pumpWidget(app());
    expect(find.text('Waiting for your app'), findsOneWidget);
  });

  testWidgets('points at setup when a check fails', (tester) async {
    runtime.refresh();
    await tester.pumpWidget(app());

    expect(find.text('Raccoon needs setup'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
  });

  testWidgets('shows an app run from an editor without a project', (
    tester,
  ) async {
    late FakeRunner editorRun;
    await tester.runAsync(() async {
      editorRun = await FakeRunner.start(
        p.join(temp.path, 'counter.sock'),
        pid: 4,
      );
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.session('counter') != null);
    });
    await tester.pumpWidget(app());

    expect(shownConnection(tester), same(sessions.session('counter')?.client));

    await tester.runAsync(editorRun.stop);
    // A poll may still see the closing runner's socket for a moment, and
    // reconnect or count it as refused; the window settles once it is gone.
    final waiting = find.text('Waiting for your app');
    for (var i = 0; i < 100 && waiting.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(waiting, findsOneWidget);
    expect(sessions.shownApp(), isNull);
  });

  testWidgets('says to press Run while no runner serves the app', (
    tester,
  ) async {
    await tester.runAsync(() => openProject('hello'));
    await tester.pumpWidget(app());
    expect(find.text('hello'), findsOneWidget);
    expect(find.byType(RaccoonView), findsNothing);
  });

  testWidgets(
    'shows the live session by name, and the new one after a restart',
    (tester) async {
      final socket = p.join(temp.path, 'hello.sock');
      final runners = <FakeRunner>[];
      await tester.runAsync(() async {
        await openProject('hello');
        runners.add(await FakeRunner.start(socket, pid: 1));
        sessions.follow([watched(temp.path)]);
        await until(() => sessions.session('hello')?.pid == 1);
      });
      await tester.pumpWidget(app());
      final first = sessions.session('hello')?.client;
      expect(shownConnection(tester), same(first));

      await tester.runAsync(() async {
        await runners.first.stop();
        runners.add(await FakeRunner.start(socket, pid: 2));
        await until(() => sessions.session('hello')?.pid == 2);
      });
      await tester.pump();

      final second = sessions.session('hello')?.client;
      expect(second, isNot(same(first)));
      expect(shownConnection(tester), same(second));

      await tester.runAsync(() async {
        for (final runner in runners) {
          await runner.stop();
        }
      });
    },
  );

  testWidgets('the board shows a run the simulator starts from the click', (
    tester,
  ) async {
    // Its tool still starting: no runner yet.
    run.dispose();
    run = RunViewModel(log: log, start: (_) => Completer<FlutterRun>().future);
    viewer.toggleBoard();
    await tester.pumpWidget(app());
    unawaited(run.run(directory: temp.path, appName: 'wonders', flutter: 'f'));
    await tester.pump();
    expect(find.text('Starting flutter run'), findsOneWidget);
  });

  testWidgets('the board shows every session, not just the shown app', (
    tester,
  ) async {
    final runners = <FakeRunner>[];
    await tester.runAsync(() async {
      await openProject('hello');
      runners.add(await FakeRunner.start(p.join(temp.path, 'hello.sock')));
      runners.add(
        await FakeRunner.start(p.join(temp.path, 'other@tablet.sock')),
      );
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.sessions.length == 2);
    });
    await tester.pumpWidget(app());
    expect(find.byType(RaccoonView), findsOneWidget);
    expect(find.byType(RaccoonBoard), findsNothing);

    viewer.toggleBoard();
    await tester.pump();
    expect(find.byType(RaccoonBoard), findsOneWidget);
    expect(find.byType(RaccoonView), findsNWidgets(2));
    expect(find.textContaining('Raccoon Tablet · other'), findsOneWidget);

    viewer.toggleBoard();
    await tester.pump();
    expect(find.byType(RaccoonBoard), findsNothing);
    expect(find.byType(RaccoonView), findsOneWidget);

    await tester.runAsync(() async {
      for (final runner in runners) {
        await runner.stop();
      }
    });
  });

  // What the runner relays when main() dies of a Pigeon call nobody serves.
  const pigeon = 'dev.flutter.pigeon.absent_plugin.AbsentHostApi.initialize';
  RunnerMessage logLine(String line) => RunnerMessage(
    log: LogLine(tag: 'stderr', message: line),
  );
  final diedInMain = [
    logLine(
      'raccoon_runner: nothing answered $pigeon (no client); the app sees no '
      'plugin',
    ),
    logLine(
      '[ERROR:flutter/runtime/dart_vm_initializer.cc(40)] Unhandled '
      'Exception: PlatformException(channel-error, Unable to establish '
      'connection on channel: "$pigeon"., null, null)',
    ),
    logLine('#0      main (package:counter/main.dart:24:5)'),
    RunnerMessage(
      plugins: Plugins(
        plugins: [
          PluginReport(
            name: 'absent_plugin',
            state: PluginState.PLUGIN_STATE_NO_HOST,
            detail: 'no Linux implementation',
          ),
          PluginReport(
            name: 'url_launcher_linux',
            state: PluginState.PLUGIN_STATE_LOADED,
          ),
        ],
      ),
    ),
  ];

  testWidgets('shows why an app stopped before its first frame', (
    tester,
  ) async {
    late FakeRunner editorRun;
    await tester.runAsync(() async {
      editorRun = await FakeRunner.start(p.join(temp.path, 'counter.sock'));
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.session('counter') != null);
      diedInMain.forEach(editorRun.send);
      await until(
        () => sessions.startupFailure('counter')?.hints.isNotEmpty ?? false,
      );
    });
    await tester.pumpWidget(app());

    expect(
      find.text('counter stopped before its first frame'),
      findsOneWidget,
    );
    expect(
      find.textContaining('PlatformException(channel-error'),
      findsOneWidget,
    );
    expect(
      find.text('absent_plugin has no Linux implementation'),
      findsOneWidget,
    );
    expect(find.byType(RaccoonView), findsNothing);

    // The plugin report is a tap away.
    expect(find.text('url_launcher_linux: loaded'), findsNothing);
    await tester.tap(find.text('Plugin report'));
    await tester.pump();
    expect(find.text('url_launcher_linux: loaded'), findsOneWidget);

    await tester.runAsync(editorRun.stop);
  });

  // raccoon#411: the runner's reason has no stack behind it; an exception
  // the app threw does.
  testWidgets('a run the runner stopped says so, not that nothing caught it', (
    tester,
  ) async {
    late FakeRunner editorRun;
    await tester.runAsync(() async {
      editorRun = await FakeRunner.start(p.join(temp.path, 'counter.sock'));
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.session('counter') != null);
      editorRun.send(
        logLine(
          '🦝 the app did not start: built with another Flutter (Invalid '
          'kernel binary format version (expected 141, found 138)); flutter '
          'run -d raccoon builds it again',
        ),
      );
      await until(
        () => sessions.startupFailure('counter')?.didNotStart ?? false,
      );
    });
    await tester.pumpWidget(app());

    expect(
      find.text('counter stopped before its first frame'),
      findsOneWidget,
    );
    expect(
      find.text('flutter run -d raccoon builds it again'),
      findsOneWidget,
    );
    expect(
      find.text('The runner stopped the run before the app ran.'),
      findsOneWidget,
    );
    expect(find.textContaining('Nothing caught it'), findsNothing);

    await tester.runAsync(editorRun.stop);
  });

  testWidgets('an exception main() died of points at the stack', (
    tester,
  ) async {
    late FakeRunner editorRun;
    await tester.runAsync(() async {
      editorRun = await FakeRunner.start(p.join(temp.path, 'counter.sock'));
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.session('counter') != null);
      for (final line in [
        '[ERROR:flutter/runtime/dart_vm_initializer.cc(40)] Unhandled '
            'Exception: StateError: Bad state: no config',
        '#0      main (package:counter/main.dart:24:5)',
      ]) {
        editorRun.send(logLine(line));
      }
      await until(
        () =>
            sessions.startupFailure('counter')?.stackTrace.isNotEmpty ?? false,
      );
    });
    await tester.pumpWidget(app());

    expect(
      find.text(
        "Nothing caught it before the first frame. The run's log has the "
        'stack.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('The runner stopped the run before the app ran.'),
      findsNothing,
    );

    await tester.runAsync(editorRun.stop);
  });

  // What the runner reports since raccoon#386 and #392: a window plugin left
  // out for want of the view, as no implementation with the reason; one that
  // stopped at CMake for want of a dev package, with the command.
  const wantsView =
      "no implementation on Raccoon: it wants the view's GTK window, and "
      'there is no view yet (#365)';
  const devPackage =
      'did not build: needs the development files of json-glib-1.0, as '
      'flutter run -d linux does: sudo apt install libjson-glib-dev; see '
      '/tmp/raccoon-plugins/ffmpeg_kit_flutter_new_min/build.log';
  final diedOfViewAndDevPackage = [
    for (final channel in [
      'yaru_window_linux',
      'plugins.flutter.io/ffmpeg_kit_flutter_new_min',
    ])
      logLine(
        'raccoon_runner: nothing answered $channel (no client); the app sees '
        'no plugin',
      ),
    logLine(
      '[ERROR:flutter/runtime/dart_vm_initializer.cc(40)] Unhandled '
      'Exception: MissingPluginException(No implementation found for '
      'method setTitle on channel yaru_window_linux)',
    ),
    RunnerMessage(
      plugins: Plugins(
        plugins: [
          PluginReport(
            name: 'yaru_window_linux',
            state: PluginState.PLUGIN_STATE_NO_HOST,
            detail: wantsView,
          ),
          PluginReport(
            name: 'ffmpeg_kit_flutter_new_min',
            state: PluginState.PLUGIN_STATE_FAILED,
            detail: devPackage,
          ),
        ],
      ),
    ),
  ];

  testWidgets('a startup failure names the view and the dev package, in '
      'words that select, with the command to copy', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    late FakeRunner editorRun;
    await tester.runAsync(() async {
      editorRun = await FakeRunner.start(p.join(temp.path, 'counter.sock'));
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.session('counter') != null);
      diedOfViewAndDevPackage.forEach(editorRun.send);
      await until(
        () => sessions.startupFailure('counter')?.hints.length == 2,
      );
    });
    await tester.pumpWidget(app());

    expect(find.text('yaru_window_linux has $wantsView'), findsOneWidget);
    expect(
      find.text('ffmpeg_kit_flutter_new_min did not load: $devPackage'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Install what they need to build: sudo apt install '
        'libjson-glib-dev.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Plugin report'));
    await tester.pump();
    expect(find.text('yaru_window_linux has $wantsView'), findsNWidgets(2));
    expect(
      find.text('ffmpeg_kit_flutter_new_min did not load: $devPackage'),
      findsNWidgets(2),
    );
    // The hints, the command and the report are in one selectable region,
    // not cut.
    final command = find.textContaining('sudo apt install libjson-glib-dev');
    expect(command, findsNWidgets(3));
    for (final text in tester.widgetList<Text>(command)) {
      expect(text.maxLines, isNull);
    }
    expect(
      find.ancestor(of: command.first, matching: find.byType(SelectableRegion)),
      findsOneWidget,
    );

    await tester.tap(find.text('Copy Command'));
    await tester.pump();
    expect(copied, ['sudo apt install libjson-glib-dev']);
    expect(find.text('Copied'), findsOneWidget);

    await tester.runAsync(editorRun.stop);
  });

  testWidgets('once the app draws, it is shown whatever its log said', (
    tester,
  ) async {
    late FakeRunner editorRun;
    await tester.runAsync(() async {
      editorRun = await FakeRunner.start(p.join(temp.path, 'counter.sock'));
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.session('counter') != null);
      diedInMain.forEach(editorRun.send);
      await until(() => sessions.startupFailure('counter') != null);
    });
    await tester.pumpWidget(app());
    expect(
      find.text('counter stopped before its first frame'),
      findsOneWidget,
    );

    await tester.runAsync(() async {
      editorRun.send(
        RunnerMessage(
          frame: Frame(
            width: 1,
            height: 1,
            rowBytes: 4,
            pixels: [0, 0, 0, 255],
          ),
        ),
      );
      await until(
        () => sessions.session('counter')?.client.latestFrame != null,
      );
      diedInMain.take(3).forEach(editorRun.send);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();

    expect(find.text('counter stopped before its first frame'), findsNothing);
    expect(shownConnection(tester), same(sessions.session('counter')?.client));

    await tester.runAsync(editorRun.stop);
  });

  testWidgets('explains a runner another client holds', (tester) async {
    late FakeRunner busy;
    await tester.runAsync(() async {
      await openProject('hello');
      busy = await FakeRunner.start(
        p.join(temp.path, 'hello.sock'),
        busyWith: 42,
      );
      sessions.follow([watched(temp.path)]);
      await until(() => sessions.isRefused('hello'));
    });
    await tester.pumpWidget(app());
    expect(find.text('The runner is taken'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.runAsync(busy.stop);
  });
}
