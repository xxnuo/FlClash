import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/core/lazycat/lazycat.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('resolveLazyCatSidecarPath and collectLazyCatDomains', () {
    test('resolves sidecar by priority across POSIX and Windows', () {
      final existing = {
        '/custom/lzc-sidecar',
        '/app/bin/lzc-sidecar',
        '/dist/linux/lzc-sidecar',
        r'C:\dist\windows\lzc-sidecar.exe',
      };
      expect(
        resolveLazyCatSidecarPath(
          environment: const {
            'FLCLASH_LAZYCAT_SIDECAR': '/custom/lzc-sidecar',
            'LZC_BRIDGE_DIST_DIR': '/dist',
          },
          resolvedExecutable: '/app/bin/flclash',
          operatingSystem: 'linux',
          fileExists: existing.contains,
        ),
        '/custom/lzc-sidecar',
      );
      expect(
        resolveLazyCatSidecarPath(
          environment: const {'LZC_BRIDGE_DIST_DIR': '/dist'},
          resolvedExecutable: '/app/bin/flclash',
          operatingSystem: 'linux',
          fileExists: existing.contains,
        ),
        '/app/bin/lzc-sidecar',
      );
      expect(
        resolveLazyCatSidecarPath(
          environment: const {'LZC_BRIDGE_DIST_DIR': r'C:\dist'},
          resolvedExecutable: r'C:\other\flclash.exe',
          operatingSystem: 'windows',
          fileExists: existing.contains,
        ),
        r'C:\dist\windows\lzc-sidecar.exe',
      );
      expect(
        resolveLazyCatSidecarPath(
          environment: const {},
          resolvedExecutable: '/missing/flclash',
          operatingSystem: 'linux',
          fileExists: existing.contains,
        ),
        isNull,
      );
    });

    test('collectLazyCatDomains normalizes, deduplicates, keeps base', () {
      final domains = collectLazyCatDomains(
        const [
          LazyCatBoxInfo(boxDomain: ' .MyBox.Heiyu.Space. '),
          LazyCatBoxInfo(boxDomain: '*.mybox.heiyu.space'),
          LazyCatBoxInfo(boxDomain: 'office.lzc.local'),
        ],
        extraDomains: const ['  Custom.Local. ', '*.Custom.Local'],
      );
      expect(
        domains,
        containsAll([
          'heiyu.space',
          '*.heiyu.space',
          'd.heiyu.space',
          '*.d.heiyu.space',
          'mybox.heiyu.space',
          '*.mybox.heiyu.space',
          'office.lzc.local',
          '*.office.lzc.local',
          'custom.local',
          '*.custom.local',
        ]),
      );
      expect(domains.toSet().length, domains.length);
    });
  });

  group('DesktopLazyCatBridge', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('lazycat_bridge_test_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    test('handles NDJSON start, chunked ready, RPCs, events, stop', () async {
      late FakeProcess proc;
      final launchedArgs = <List<String>>[];
      final chmodPaths = <String>[];
      final logs = <String>[];

      proc = FakeProcess(
        onStdin: (line) {
          final req = jsonDecode(line) as Map<String, dynamic>;
          if (!req.containsKey('op')) {
            final ready = jsonEncode({
              'type': 'ready',
              'state': {
                'status': 'running',
                'abiVersion': 1,
                'proxyAddr': '127.0.0.1:28080',
                'proxyScheme': 'http',
                'customCaPems': ['PEM-${'A' * 4096}'],
              },
            });
            final bytes = utf8.encode('$ready\n');
            proc.stdoutCtrl.add(bytes.sublist(0, bytes.length ~/ 2));
            proc.stdoutCtrl.add(bytes.sublist(bytes.length ~/ 2));
            return;
          }
          final data = switch (req['op']) {
            'get_state' => {
              'status': 'running',
              'proxyAddr': '127.0.0.1:28080',
            },
            'call_shellapi' => {
              'ok': true,
              'response': {'boxes': <Object>[]},
            },
            'subscribe_stream' => {'streamId': 123},
            _ => <String, dynamic>{},
          };
          proc.emitOut({
            'type': 'response',
            'id': req['id'],
            'ok': true,
            'data': data,
          });
          if (req['op'] == 'stop') proc.finish(0);
        },
      );

      final bridge = DesktopLazyCatBridge(
        sidecarPath: '/fake/lzc-sidecar',
        fileExists: (_) => true,
        isPosix: true,
        chmod0700: (path) async => chmodPaths.add(path),
        onLog: (msg, {level = LogLevel.info}) => logs.add(msg),
        startProcess: (exe, args, {workingDirectory, environment}) async {
          launchedArgs.add(args);
          return proc;
        },
      );
      addTearDown(() async {
        await bridge.dispose();
        await proc.closeStreams();
      });

      final cfgDir = p.join(tempDir.path, 'cfg');
      final events = <LazyCatBridgeEvent>[];
      final exits = <int?>[];
      final eSub = bridge.events.listen(events.add);
      final xSub = bridge.onUnexpectedExit.listen(exits.add);
      addTearDown(eSub.cancel);
      addTearDown(xSub.cancel);

      final state = await bridge.start(
        LazyCatStartConfig(appConfigDir: cfgDir, deviceModel: 'linux'),
      );
      expect(launchedArgs.single, ['-config-stdin']);
      expect(Directory(p.join(cfgDir, 'rizhi')).existsSync(), isTrue);
      expect(chmodPaths, [cfgDir]);
      expect(state.proxyAddr, '127.0.0.1:28080');
      expect(state.customCaPems.single.length, 4100);
      expect((await bridge.getState()).status, 'running');
      expect(
        (await bridge.callShellApi(
          LazyCatShellApi.queryBoxListMethod,
          const {},
        ))['ok'],
        isTrue,
      );
      final sid = await bridge.subscribeStream(
        LazyCatShellApi.subscribeBoxEventsMethod,
        const {'allBoxes': true},
      );
      expect(sid, '123');
      expect(await bridge.cancelStream(sid), isTrue);
      expect(await bridge.resolveEvent('9', const {}), isTrue);
      expect(
        await bridge.rejectEvent('10', code: 'UNSUPPORTED', message: 'no'),
        isTrue,
      );
      expect(await bridge.dispatchNetworkChanged(), isTrue);

      proc.emitErr('sidecar diagnostic');
      proc.emitOut({
        'type': 'event',
        'event': {
          'id': 55,
          'kind': 'platform',
          'type': 'ui',
          'requiresReply': true,
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(events.single.id, '55');
      expect(logs, contains('[lazycat-sidecar] sidecar diagnostic'));

      await bridge.stop();
      expect(exits, isEmpty);
      expect(proc.fakeStdin.closed, isTrue);
    });

    test('escalates stop and reports unexpected exit', () async {
      late FakeProcess hung;
      hung = FakeProcess(
        exitOnSigterm: false,
        onStdin: (line) {
          if (!(jsonDecode(line) as Map).containsKey('op')) {
            hung.emitOut({
              'type': 'ready',
              'state': {'status': 'running'},
            });
          }
        },
      );
      final b1 = DesktopLazyCatBridge(
        sidecarPath: '/fake/lzc-sidecar',
        fileExists: (_) => true,
        isPosix: false,
        stopGraceTimeout: const Duration(milliseconds: 20),
        sigtermGraceTimeout: const Duration(milliseconds: 20),
        startProcess: (e, a, {workingDirectory, environment}) async => hung,
      );
      addTearDown(() async {
        await b1.dispose();
        await hung.closeStreams();
      });
      await b1.start(
        LazyCatStartConfig(appConfigDir: p.join(tempDir.path, 'k')),
      );
      await b1.stop();
      expect(hung.signals, [ProcessSignal.sigterm, ProcessSignal.sigkill]);

      late FakeProcess crash;
      crash = FakeProcess(
        onStdin: (line) {
          if (!(jsonDecode(line) as Map).containsKey('op')) {
            crash.emitOut({
              'type': 'ready',
              'state': {'status': 'running'},
            });
          }
        },
      );
      final b2 = DesktopLazyCatBridge(
        sidecarPath: '/fake/lzc-sidecar',
        fileExists: (_) => true,
        isPosix: false,
        startProcess: (e, a, {workingDirectory, environment}) async => crash,
      );
      addTearDown(() async {
        await b2.dispose();
        await crash.closeStreams();
      });
      final exitCode = b2.onUnexpectedExit.first;
      await b2.start(
        LazyCatStartConfig(appConfigDir: p.join(tempDir.path, 'c')),
      );
      final pending = b2.getState();
      crash.finish(137);
      await expectLater(pending, throwsA(isA<LazyCatBridgeException>()));
      expect(await exitCode, 137);
    });
  });

  group('AndroidLazyCatBridge', () {
    test('bridges MethodChannel and EventChannel contracts', () async {
      const mCh = MethodChannel(AndroidLazyCatBridge.methodChannelName);
      const eCh = EventChannel(AndroidLazyCatBridge.eventChannelName);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final methods = <String>[];
      MockStreamHandlerEventSink? sink;

      messenger.setMockMethodCallHandler(mCh, (call) async {
        methods.add(call.method);
        return switch (call.method) {
          'isAvailable' => true,
          'start' || 'getState' => jsonEncode({
            'status': 'running',
            'proxyAddr': '127.0.0.1:10809',
            'proxyScheme': 'socks5',
          }),
          'callShellApi' => jsonEncode({
            'ok': true,
            'response': {'boxes': <Object>[]},
          }),
          'subscribeStream' => '1844674407370955161',
          _ => true,
        };
      });
      messenger.setMockStreamHandler(
        eCh,
        MockStreamHandler.inline(
          onListen: (_, s) => sink = s,
          onCancel: (_) => sink = null,
        ),
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(mCh, null);
        messenger.setMockStreamHandler(eCh, null);
      });

      final bridge = AndroidLazyCatBridge(
        methodChannel: mCh,
        eventChannel: eCh,
      );
      addTearDown(bridge.dispose);
      final events = <LazyCatBridgeEvent>[];
      final exits = <int?>[];
      final eSub = bridge.events.listen(events.add);
      final xSub = bridge.onUnexpectedExit.listen(exits.add);
      addTearDown(eSub.cancel);
      addTearDown(xSub.cancel);

      expect(await bridge.isAvailable(), isTrue);
      final state = await bridge.start(
        const LazyCatStartConfig(appConfigDir: 'android_data'),
      );
      expect(state.proxyAddr, '127.0.0.1:10809');
      expect((await bridge.getState()).proxyScheme, 'socks5');
      expect(
        (await bridge.callShellApi(
          LazyCatShellApi.queryBoxListMethod,
          const {},
        ))['ok'],
        isTrue,
      );
      expect(
        await bridge.subscribeStream(
          LazyCatShellApi.subscribeBoxEventsMethod,
          const {'allBoxes': true},
        ),
        '1844674407370955161',
      );
      expect(await bridge.cancelStream('1844674407370955161'), isTrue);
      expect(await bridge.resolveEvent('3', const {}), isTrue);
      expect(
        await bridge.rejectEvent('4', code: 'UNSUPPORTED', message: 'no'),
        isTrue,
      );
      expect(await bridge.dispatchNetworkChanged(), isTrue);

      sink?.success(
        jsonEncode({'id': '99', 'kind': 'lifecycle', 'type': 'bridge.stopped'}),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(events.single.type, 'bridge.stopped');
      expect(exits, [null]);
      await bridge.stop();
      expect(methods, containsAll(['start', 'callShellApi', 'stop']));
    });
  });

  group('LazyCatShellApi', () {
    test('parses camelCase/snake_case BoxInfo, 2FA, and BoxEvents', () async {
      final bridge = FakeLazyCatBridge();
      addTearDown(bridge.dispose);
      bridge.onShellApi = (method, payload) async {
        if (method == LazyCatShellApi.queryBoxListMethod) {
          return {
            'ok': true,
            'response': {
              'boxes': [
                {
                  'boxId': 'b1',
                  'boxName': 'home',
                  'boxDomain': 'home.heiyu.space',
                  'status': 'READY',
                  'isDefaultBox': true,
                },
                {
                  'box_id': 'b2',
                  'box_name': 'lab',
                  'box_domain': 'lab.heiyu.space',
                  'status': 2,
                  'failed_status': 204,
                  'is_admin_login': true,
                },
              ],
            },
          };
        }
        if (method == LazyCatShellApi.firstLoginMethod) {
          return {
            'ok': true,
            'response': {
              'boxId': 'b3',
              'status': 'FAILED',
              'failedStatus': 'FAILED_LOGIN_TFA_REQUIRE',
            },
          };
        }
        return const {'ok': true, 'response': <String, dynamic>{}};
      };

      final api = LazyCatShellApi(bridge);
      final list = await api.queryBoxList();
      expect(list[0].status, LazyCatBoxStatus.ready);
      expect(list[1].status, LazyCatBoxStatus.connecting);
      expect(list[1].requiresTfa, isTrue);
      expect(list[1].isAdminLogin, isTrue);

      final loginBox = await api.firstLogin(
        boxNameOrId: 'tfa',
        userName: 'u',
        userPasswd: 'p',
      );
      expect(LazyCatShellApi.isTfaRequired(loginBox), isTrue);

      await api.setDefaultBox('b1');
      await api.setBoxEnabled('b1', false);
      await api.logoutBox('b1');
      await api.deleteBox('b1');
      expect(
        bridge.shellCalls.map((c) => c.method),
        containsAll([
          LazyCatShellApi.modifyBoxConfigMethod,
          LazyCatShellApi.logoutBoxMethod,
          LazyCatShellApi.delBoxConfigMethod,
        ]),
      );

      final snap = LazyCatBoxEvent.applyToBoxes(
        const [],
        LazyCatBoxEvent.fromJson({
          'snapshot': {
            'boxes': [
              {'box_id': 'b1', 'box_name': 'home', 'status': 'CONNECTING'},
            ],
          },
        }),
      );
      final upd = LazyCatBoxEvent.applyToBoxes(
        snap,
        LazyCatBoxEvent.fromJson({
          'state': {'boxId': 'b1', 'boxName': 'home', 'status': 'READY'},
        }),
      );
      expect(upd.single.status, LazyCatBoxStatus.ready);
      final rem = LazyCatBoxEvent.applyToBoxes(
        upd,
        LazyCatBoxEvent.fromJson({
          'removed': {'id': 'b1'},
        }),
      );
      expect(rem, isEmpty);
    });
  });

  group('LazyCatRuntimeManager', () {
    test('handles idempotency, auto-reject, backoff reconnect, stop', () async {
      final bridge = FakeLazyCatBridge()
        ..boxes = const [
          LazyCatBoxInfo(
            boxId: 'box-1',
            boxName: 'home',
            boxDomain: 'home.heiyu.space',
            status: LazyCatBoxStatus.ready,
          ),
        ];
      final attempts = <int>[];
      final mgr = LazyCatRuntimeManager(
        bridge: bridge,
        backoffDelay: (attempt) {
          attempts.add(attempt);
          return const Duration(milliseconds: 20);
        },
        onPlatformEvent: (event) async =>
            event.type == 'platform.echo' ? const {'ok': true} : null,
      );
      addTearDown(mgr.dispose);

      expect(
        [0, 1, 2, 3, 4, 5, 8].map(defaultLazyCatReconnectBackoff).toList(),
        const [
          Duration(seconds: 1),
          Duration(seconds: 2),
          Duration(seconds: 4),
          Duration(seconds: 8),
          Duration(seconds: 16),
          Duration(seconds: 30),
          Duration(seconds: 30),
        ],
      );

      const cfg = LazyCatStartConfig(appConfigDir: 'app_data/lzc');
      await mgr.start(cfg);
      await mgr.start(cfg);
      expect(bridge.startCount, 1);
      expect(mgr.snapshot.phase, LazyCatRuntimePhase.running);
      expect(mgr.snapshot.domains, contains('*.home.heiyu.space'));

      bridge.eventsCtrl.add(
        LazyCatBridgeEvent(
          id: 'e1',
          kind: 'stream',
          type: 'stream.data',
          streamId: '77',
          payload: const {
            'state': {
              'boxId': 'box-2',
              'boxName': 'work',
              'boxDomain': 'work.heiyu.space',
              'status': 'READY',
            },
          },
        ),
      );
      bridge.eventsCtrl.add(
        LazyCatBridgeEvent(
          id: 'e2',
          kind: 'platform',
          type: 'platform.openUrl',
          requiresReply: true,
        ),
      );
      bridge.eventsCtrl.add(
        LazyCatBridgeEvent(
          id: 'e3',
          kind: 'platform',
          type: 'platform.echo',
          requiresReply: true,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(mgr.snapshot.boxes.length, 2);
      expect(mgr.snapshot.domains, contains('*.work.heiyu.space'));
      expect(bridge.rejected.single['eventId'], 'e2');
      expect(bridge.rejected.single['code'], 'UNSUPPORTED');
      expect(bridge.resolved.single['eventId'], 'e3');

      bridge.failStartsRemaining = 1;
      bridge.exitCtrl.add(1);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(attempts, [0, 1]);
      expect(bridge.startCount, 3);
      expect(mgr.snapshot.phase, LazyCatRuntimePhase.running);

      bridge.exitCtrl.add(2);
      await mgr.stop();
      final countAfterStop = bridge.startCount;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(bridge.startCount, countAfterStop);
      expect(mgr.snapshot.phase, LazyCatRuntimePhase.stopped);
    });
  });
}
