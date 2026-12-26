import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart' show LazyCat;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/config/lazycat.dart';
import 'package:fl_clash/views/config/lazycat_tfa_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/lazycat/fakes.dart';
import '../helpers/app_paths.dart';
import '../helpers/core_mocks.dart';
import '../helpers/test_app.dart';

class _TestLazyCatBridge extends FakeLazyCatBridge {
  String peerId = 'peer-lzc-01';
  String deviceDomain = '11-a094-faee-5ede-df66-0.d.heiyu.space';

  @override
  Future<LazyCatBridgeState> start(LazyCatStartConfig config) async {
    final base = await super.start(config);
    return LazyCatBridgeState(
      status: base.status,
      abiVersion: base.abiVersion,
      peerId: peerId,
      deviceDomain: deviceDomain,
      proxyAddr: base.proxyAddr,
      proxyScheme: base.proxyScheme,
      profile: base.profile,
      clientClass: base.clientClass,
      inboundForwardEnabled: config.inboundForward?.enabled ?? false,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(const ConfigPatch());
  });

  late CoreMocks core;
  late Directory tempRoot;

  setUp(() async {
    core = coreMocks();
    when(() => core.api.patchConfig(any())).thenAnswer((_) async => 1);
    tempRoot = Directory.systemTemp.createTempSync('lazycat_view_test');
    await useAppPaths(tempRoot);
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  Future<({ProviderContainer container, LazyCatRuntimeManager manager})>
  pumpView(
    WidgetTester tester, {
    required _TestLazyCatBridge bridge,
    List<Override> overrides = const [],
    Widget? view,
  }) async {
    final effectiveView =
        view ??
        LazyCatView(
          isAndroid: false,
          externalDetector: LazyCatExternalDetector(
            probeTcp: (_, _) async => false,
            listInterfaces: () async => const [],
            probeAndroidVpn: () async => false,
          ),
        );
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final manager = LazyCatRuntimeManager(bridge: bridge);
    final container = ProviderContainer(
      overrides: [
        coreHandlerProvider.overrideWithValue(core.controller),
        lazyCatRuntimeManagerProvider.overrideWithValue(manager),
        isDeveloperBuildProvider.overrideWithValue(false),
        ...overrides,
      ],
    );
    addTearDown(() async {
      container.dispose();
      await manager.dispose();
    });

    globalState.container = container;
    container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
    container
        .read(viewSizeProvider.notifier)
        .update((_) => const Size(900, 1600));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(locale: const Locale('en'), child: effectiveView),
      ),
    );
    await tester.pumpAndSettle();
    return (container: container, manager: manager);
  }

  testWidgets(
    'shows stopped state, TUN note, and starts runtime with proxy and peer ID',
    (tester) async {
      final bridge = _TestLazyCatBridge();
      final (:container, manager: _) = await pumpView(tester, bridge: bridge);
      final lc = LazyCatL10n.of(tester.element(find.byType(LazyCatView)));

      expect(find.text(lc.statusStopped), findsOneWidget);
      expect(find.text(lc.tunOffNote), findsOneWidget);
      expect(find.text('127.0.0.1:18080'), findsNothing);

      container
          .read(patchClashConfigProvider.notifier)
          .update((s) => s.copyWith.tun(enable: true));
      await tester.pumpAndSettle();
      expect(find.text(lc.tunOffNote), findsNothing);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(bridge.startCount, 1);
      expect(find.text(lc.statusRunning), findsOneWidget);
      expect(find.text('127.0.0.1:18080'), findsOneWidget);
      expect(
        find.text('11-a094-faee-5ede-df66-0.d.heiyu.space'),
        findsOneWidget,
      );
      expect(find.text('peer-lzc-01'), findsOneWidget);
      expect(find.text(lc.noBoxes), findsOneWidget);
    },
  );

  testWidgets('shows unavailable and start error states clearly', (
    tester,
  ) async {
    final unavailableBridge = _TestLazyCatBridge()..available = false;
    await pumpView(tester, bridge: unavailableBridge);
    final lc = LazyCatL10n.of(tester.element(find.byType(LazyCatView)));

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(find.text(lc.statusError), findsOneWidget);
    expect(find.text(lc.unavailable), findsOneWidget);

    final failingBridge = _TestLazyCatBridge()..failStartsRemaining = 1;
    await pumpView(tester, bridge: failingBridge);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(find.text(lc.statusError), findsOneWidget);
    expect(find.textContaining('start failed'), findsOneWidget);
  });

  testWidgets(
    'lists configured boxes, handles login, and completes 2FA verification',
    (tester) async {
      final bridge = _TestLazyCatBridge();
      final boxes = <Map<String, dynamic>>[
        {
          'boxId': 'box-1',
          'boxName': 'home-box',
          'boxDomain': 'home-box.heiyu.space',
          'loginUser': 'alice',
          'status': 'READY',
          'isDefaultBox': true,
          'boxOnline': true,
        },
      ];
      final loginPayloads = <Map<String, dynamic>>[];

      bridge.onShellApi = (method, payload) async {
        if (method == LazyCatShellApi.queryBoxListMethod) {
          return {
            'ok': true,
            'response': {'boxes': boxes},
          };
        }
        if (method == LazyCatShellApi.firstLoginMethod) {
          loginPayloads.add(Map<String, dynamic>.from(payload));
          if (payload['boxNameOrId'] == 'office-box' &&
              payload['tfaCode'] == null) {
            return {
              'ok': true,
              'response': {
                'box': {
                  'boxId': 'box-2',
                  'boxName': 'office-box',
                  'status': 'FAILED',
                  'failedStatus': 'FAILED_LOGIN_TFA_REQUIRE',
                },
              },
            };
          }
          final added = {
            'boxId': 'box-2',
            'boxName': payload['boxNameOrId'],
            'boxDomain': '${payload['boxNameOrId']}.heiyu.space',
            'loginUser': payload['userName'],
            'status': 'READY',
            'isDefaultBox': false,
            'boxOnline': true,
          };
          boxes.add(added);
          return {
            'ok': true,
            'response': {'box': added},
          };
        }
        return const {'ok': true, 'response': <String, dynamic>{}};
      };

      await pumpView(tester, bridge: bridge);
      final element = tester.element(find.byType(LazyCatView));
      final lc = LazyCatL10n.of(element);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(find.text('home-box'), findsOneWidget);
      expect(find.text(lc.defaultBox), findsOneWidget);
      expect(find.text(lc.boxOnline), findsOneWidget);
      expect(find.textContaining('home-box.heiyu.space'), findsWidgets);

      await tester.tap(find.text(lc.addBox));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), 'office-box');
      await tester.enterText(fields.at(1), 'bob');
      await tester.enterText(fields.at(2), 'secret-pass');
      await tester.tap(find.text(lc.login).last);
      await tester.pumpAndSettle();

      expect(find.byType(LazyCatTfaSheet), findsOneWidget);
      expect(find.text(lc.tfaTitle), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(LazyCatTfaSheet),
          matching: find.byType(TextFormField),
        ),
        '654321',
      );
      await tester.tap(find.text(lc.verifyAndLogin));
      await tester.pumpAndSettle();

      expect(loginPayloads.length, 2);
      expect(loginPayloads.first['tfaCode'], isNull);
      expect(loginPayloads.last['tfaCode'], '654321');
      expect(find.text('office-box'), findsOneWidget);
    },
  );

  testWidgets(
    'hides statusReason inline and opens device logs sheet with copy',
    (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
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

      const longReason = 'very long relay handshake failure details 0xdeadbeef';
      final bridge = _TestLazyCatBridge();
      bridge.onShellApi = (method, payload) async {
        if (method == LazyCatShellApi.queryBoxListMethod) {
          return {
            'ok': true,
            'response': {
              'boxes': [
                {
                  'boxId': 'box-err',
                  'boxName': 'err-box',
                  'boxDomain': 'err.heiyu.space',
                  'loginUser': 'carol',
                  'status': 'FAILED',
                  'statusReason': longReason,
                  'isDefaultBox': false,
                  'boxOnline': false,
                },
              ],
            },
          };
        }
        return const {'ok': true, 'response': <String, dynamic>{}};
      };

      await pumpView(tester, bridge: bridge);
      final element = tester.element(find.byType(LazyCatView));
      final l = element.appLocalizations;
      final lc = LazyCatL10n.of(element);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      bridge.emitLog('[lazycat-sidecar] relay probe failed');
      await tester.pump();

      expect(find.text('err-box'), findsOneWidget);
      expect(find.text('err.heiyu.space · carol'), findsOneWidget);
      expect(find.textContaining(longReason), findsNothing);

      await tester.tap(find.text('err-box'));
      await tester.pumpAndSettle();

      expect(find.text(l.errorDetails), findsNothing);
      expect(find.textContaining(longReason), findsNothing);
      expect(find.text(lc.viewLogs), findsOneWidget);

      await tester.tap(find.text(lc.viewLogs));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text(lc.boxLogs), findsOneWidget);
      expect(find.textContaining(longReason), findsOneWidget);
      expect(
        find.textContaining('[lazycat-sidecar] relay probe failed'),
        findsOneWidget,
      );

      await tester.tap(find.text(lc.copyLogs));
      await tester.pumpAndSettle();
      expect(copiedText, contains(longReason));
      expect(copiedText, contains('[lazycat-sidecar] relay probe failed'));
    },
  );

  testWidgets('supports set default, logout confirmation, and delete box', (
    tester,
  ) async {
    final bridge = _TestLazyCatBridge();
    final boxes = <Map<String, dynamic>>[
      {
        'boxId': 'box-1',
        'boxName': 'primary-box',
        'boxDomain': 'primary.heiyu.space',
        'loginUser': 'alice',
        'status': 'READY',
        'isDefaultBox': true,
        'boxOnline': true,
      },
      {
        'boxId': 'box-2',
        'boxName': 'backup-box',
        'boxDomain': 'backup.heiyu.space',
        'loginUser': 'bob',
        'status': 'READY',
        'isDefaultBox': false,
        'boxOnline': true,
      },
    ];

    bridge.onShellApi = (method, payload) async {
      if (method == LazyCatShellApi.queryBoxListMethod) {
        return {
          'ok': true,
          'response': {'boxes': boxes},
        };
      }
      if (method == LazyCatShellApi.modifyBoxConfigMethod &&
          payload['setAsDefaultBox'] == true) {
        for (final item in boxes) {
          item['isDefaultBox'] = item['boxId'] == payload['id'];
        }
      }
      if (method == LazyCatShellApi.logoutBoxMethod) {
        for (final item in boxes) {
          if (item['boxName'] == payload['boxNameOrId']) {
            item['status'] = 'DISABLED';
            item['loginUser'] = '';
          }
        }
      }
      if (method == LazyCatShellApi.delBoxConfigMethod) {
        boxes.removeWhere((item) => item['boxId'] == payload['id']);
      }
      return const {'ok': true, 'response': <String, dynamic>{}};
    };

    await pumpView(tester, bridge: bridge);
    final element = tester.element(find.byType(LazyCatView));
    final l = element.appLocalizations;
    final lc = LazyCatL10n.of(element);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('backup-box'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lc.setDefault));
    await tester.pumpAndSettle();

    expect(
      bridge.shellCalls.any(
        (call) =>
            call.method == LazyCatShellApi.modifyBoxConfigMethod &&
            call.payload['id'] == 'box-2' &&
            call.payload['setAsDefaultBox'] == true,
      ),
      isTrue,
    );

    await tester.tap(find.text('backup-box'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lc.logout));
    await tester.pumpAndSettle();
    expect(find.text(lc.logoutConfirm('backup-box')), findsOneWidget);
    await tester.tap(find.text(lc.logout).last);
    await tester.pumpAndSettle();

    expect(
      bridge.shellCalls.any(
        (call) =>
            call.method == LazyCatShellApi.logoutBoxMethod &&
            call.payload['boxNameOrId'] == 'backup-box',
      ),
      isTrue,
    );

    await tester.tap(find.text('backup-box'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lc.deleteBox));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.delete));
    await tester.pumpAndSettle();

    expect(find.text('backup-box'), findsNothing);
  });

  testWidgets(
    'displays takeover domains & addresses and saves mixed custom targets',
    (tester) async {
      final bridge = _TestLazyCatBridge();
      final (:container, manager: _) = await pumpView(
        tester,
        bridge: bridge,
        overrides: [
          lazyCatSettingProvider.overrideWithBuild(
            (_, _) => const LazyCat(
              customDomains: ['corp.local'],
              customAddresses: ['10.10.0.0/16'],
            ),
          ),
        ],
      );
      final element = tester.element(find.byType(LazyCatView));
      final l = element.appLocalizations;
      final lc = LazyCatL10n.of(element);

      expect(find.text(lc.targets), findsOneWidget);
      expect(find.text('fc03:1136:3800::/40'), findsOneWidget);
      expect(find.text('10.10.0.0/16'), findsOneWidget);
      expect(find.text('heiyu.space'), findsOneWidget);
      expect(find.text('corp.local'), findsWidgets);

      await tester.tap(find.text(lc.customTargets));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(InputDialog),
          matching: find.byType(TextFormField),
        ),
        'intranet.example, *.lab.local\n192.168.1.10\nfd00::/8',
      );
      await tester.tap(find.text(l.submit));
      await tester.pumpAndSettle();

      final setting = container.read(lazyCatSettingProvider);
      expect(setting.customDomains, ['intranet.example', '*.lab.local']);
      expect(setting.customAddresses, ['192.168.1.10/32', 'fd00::/8']);
      expect(find.text('intranet.example'), findsOneWidget);
      expect(find.text('*.lab.local'), findsOneWidget);
      expect(find.text('192.168.1.10/32'), findsOneWidget);
      expect(find.text('fd00::/8'), findsOneWidget);
    },
  );

  testWidgets('shows warning notice when another LazyCat client is detected', (
    tester,
  ) async {
    final bridge = _TestLazyCatBridge();
    await pumpView(
      tester,
      bridge: bridge,
      view: LazyCatView(
        isAndroid: false,
        externalDetector: LazyCatExternalDetector(
          probeTcp: (_, _) async => true,
          listInterfaces: () async => const [],
          probeAndroidVpn: () async => false,
        ),
      ),
    );
    final lc = LazyCatL10n.of(tester.element(find.byType(LazyCatView)));

    expect(find.text(lc.externalClientTitle), findsOneWidget);
    expect(find.text(lc.externalClientNote), findsOneWidget);
  });

  testWidgets('toggles inbound forward on desktop and hides it on Android', (
    tester,
  ) async {
    final desktopBridge = _TestLazyCatBridge();
    final (:container, manager: _) = await pumpView(
      tester,
      bridge: desktopBridge,
    );
    final lc = LazyCatL10n.of(tester.element(find.byType(LazyCatView)));

    expect(find.text(lc.inboundForward), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(desktopBridge.lastStartConfig?.inboundForward?.enabled, isTrue);

    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    expect(container.read(lazyCatSettingProvider).inboundForward, isFalse);
    expect(desktopBridge.startCount, 2);
    expect(desktopBridge.lastStartConfig?.inboundForward, isNull);

    final androidBridge = _TestLazyCatBridge();
    await pumpView(
      tester,
      bridge: androidBridge,
      view: LazyCatView(
        isAndroid: true,
        externalDetector: LazyCatExternalDetector(
          probeTcp: (_, _) async => false,
          listInterfaces: () async => const [],
          probeAndroidVpn: () async => false,
        ),
      ),
    );
    expect(find.text(lc.inboundForward), findsNothing);
  });
}
