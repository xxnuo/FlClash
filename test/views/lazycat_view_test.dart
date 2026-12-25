import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart' show LazyCat;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/config/lazycat.dart';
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

  @override
  Future<LazyCatBridgeState> start(LazyCatStartConfig config) async {
    final base = await super.start(config);
    return LazyCatBridgeState(
      status: base.status,
      abiVersion: base.abiVersion,
      peerId: peerId,
      proxyAddr: base.proxyAddr,
      proxyScheme: base.proxyScheme,
      profile: base.profile,
      clientClass: base.clientClass,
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
      final l = tester.element(find.byType(LazyCatView)).appLocalizations;

      expect(find.text(l.lazyCatStatusStopped), findsOneWidget);
      expect(find.text(l.lazyCatTunOffNote), findsOneWidget);
      expect(find.text('127.0.0.1:18080'), findsNothing);

      container
          .read(patchClashConfigProvider.notifier)
          .update((s) => s.copyWith.tun(enable: true));
      await tester.pumpAndSettle();
      expect(find.text(l.lazyCatTunOffNote), findsNothing);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(bridge.startCount, 1);
      expect(find.text(l.lazyCatStatusRunning), findsOneWidget);
      expect(find.text('127.0.0.1:18080'), findsOneWidget);
      expect(find.text('peer-lzc-01'), findsOneWidget);
      expect(find.text(l.lazyCatNoBoxes), findsOneWidget);
    },
  );

  testWidgets('shows unavailable and start error states clearly', (
    tester,
  ) async {
    final unavailableBridge = _TestLazyCatBridge()..available = false;
    await pumpView(tester, bridge: unavailableBridge);
    final l = tester.element(find.byType(LazyCatView)).appLocalizations;

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(find.text(l.lazyCatStatusError), findsOneWidget);
    expect(find.text(l.lazyCatUnavailable), findsOneWidget);

    final failingBridge = _TestLazyCatBridge()..failStartsRemaining = 1;
    await pumpView(tester, bridge: failingBridge);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(find.text(l.lazyCatStatusError), findsOneWidget);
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
      final l = tester.element(find.byType(LazyCatView)).appLocalizations;

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(find.text('home-box'), findsOneWidget);
      expect(find.text(l.lazyCatDefaultBox), findsOneWidget);
      expect(find.text(l.lazyCatBoxOnline), findsOneWidget);
      expect(find.textContaining('home-box.heiyu.space'), findsWidgets);

      await tester.tap(find.text(l.lazyCatAddBox));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), 'office-box');
      await tester.enterText(fields.at(1), 'bob');
      await tester.enterText(fields.at(2), 'secret-pass');
      await tester.tap(find.text(l.lazyCatLogin).last);
      await tester.pumpAndSettle();

      expect(find.byType(InputDialog), findsOneWidget);
      expect(find.text(l.lazyCatTfaTitle), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(InputDialog),
          matching: find.byType(TextFormField),
        ),
        '654321',
      );
      await tester.tap(find.text(l.submit));
      await tester.pumpAndSettle();

      expect(loginPayloads.length, 2);
      expect(loginPayloads.first['tfaCode'], isNull);
      expect(loginPayloads.last['tfaCode'], '654321');
      expect(find.text('office-box'), findsOneWidget);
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
    final l = tester.element(find.byType(LazyCatView)).appLocalizations;

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('backup-box'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.lazyCatSetDefault));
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
    await tester.tap(find.text(l.lazyCatLogout));
    await tester.pumpAndSettle();
    expect(find.text(l.lazyCatLogoutConfirm('backup-box')), findsOneWidget);
    await tester.tap(find.text(l.lazyCatLogout).last);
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
    await tester.tap(find.text(l.lazyCatDeleteBox));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.delete));
    await tester.pumpAndSettle();

    expect(find.text('backup-box'), findsNothing);
  });

  testWidgets('displays intercepted domains and saves custom domains', (
    tester,
  ) async {
    final bridge = _TestLazyCatBridge();
    final (:container, manager: _) = await pumpView(
      tester,
      bridge: bridge,
      overrides: [
        lazyCatSettingProvider.overrideWithBuild(
          (_, _) => const LazyCat(customDomains: ['corp.local']),
        ),
      ],
    );
    final l = tester.element(find.byType(LazyCatView)).appLocalizations;

    expect(find.text('heiyu.space'), findsOneWidget);
    expect(find.text('corp.local'), findsWidgets);

    await tester.tap(find.text(l.lazyCatCustomDomains));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byType(InputDialog),
        matching: find.byType(TextFormField),
      ),
      'intranet.example, *.lab.local\nintranet.example',
    );
    await tester.tap(find.text(l.submit));
    await tester.pumpAndSettle();

    expect(container.read(lazyCatSettingProvider).customDomains, [
      'intranet.example',
      '*.lab.local',
    ]);
    expect(find.text('intranet.example'), findsOneWidget);
    expect(find.text('*.lab.local'), findsOneWidget);
  });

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
    final l = tester.element(find.byType(LazyCatView)).appLocalizations;

    expect(find.text(l.lazyCatExternalClientTitle), findsOneWidget);
    expect(find.text(l.lazyCatExternalClientNote), findsOneWidget);
  });
}
