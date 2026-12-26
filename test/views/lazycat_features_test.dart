import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/config/lazycat.dart';
import 'package:fl_clash/views/config/lazycat_messages_sheet.dart';
import 'package:fl_clash/views/config/lazycat_tfa_sheet.dart';
import 'package:fl_clash/views/config/lazycat_update_sheet.dart';
import 'package:fl_clash/views/config/lazycat_upload_log_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/lazycat/fakes.dart';
import '../helpers/app_paths.dart';
import '../helpers/core_mocks.dart';
import '../helpers/test_app.dart';

Map<String, dynamic> _ok(Map<String, dynamic> response) => {
  'ok': true,
  'response': response,
};

Map<String, dynamic> _httpOk(Object body) =>
    _ok({'statusCode': 200, 'body': body});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(const ConfigPatch());
    globalState.packageInfo = PackageInfo(
      appName: appName,
      packageName: packageName,
      version: '1.2.3',
      buildNumber: '1',
    );
  });

  late CoreMocks core;
  late Directory tempRoot;

  setUp(() async {
    core = coreMocks();
    when(() => core.api.patchConfig(any())).thenAnswer((_) async => 1);
    tempRoot = Directory.systemTemp.createTempSync('lazycat_features_test');
    await useAppPaths(tempRoot);
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  String? Function() mockClipboard(WidgetTester tester) {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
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
    return () => copied;
  }

  Future<ProviderContainer> pumpHost(
    WidgetTester tester, {
    required FakeLazyCatBridge bridge,
    required Widget child,
  }) async {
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
    await container.read(lazyCatActionProvider.notifier).setEnabled(true);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(locale: const Locale('en'), child: child),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('main view displays active TFA card, unread & update badges, '
      'and verifies all 7 locales', (tester) async {
    for (final code in const ['en', 'zh', 'ja', 'ru', 'fr', 'es', 'ko']) {
      final lc = LazyCatL10n.forLanguageCode(code);
      expect(lc.messagesCenter, isNotEmpty);
      expect(lc.systemUpdate, isNotEmpty);
      expect(lc.uploadLogs, isNotEmpty);
      expect(lc.unreadCount(3), contains('3'));
      expect(lc.resendIn(30), contains('30'));
      for (final status in LazyCatFailedStatus.values) {
        final msg = lazyCatFailedStatusMessage(status, lc);
        final expectNull =
            status == LazyCatFailedStatus.none ||
            status == LazyCatFailedStatus.unknown;
        expect(msg == null, expectNull);
      }
    }

    final copied = mockClipboard(tester);
    final bridge = FakeLazyCatBridge()
      ..boxes = const [
        LazyCatBoxInfo(
          boxId: 'box-1',
          boxName: 'home-box',
          boxDomain: 'home.heiyu.space',
          loginUser: 'alice',
          isAdminLogin: true,
          isDefaultBox: true,
          status: LazyCatBoxStatus.ready,
          boxOnline: true,
        ),
      ];
    final container = await pumpHost(
      tester,
      bridge: bridge,
      child: LazyCatView(
        isAndroid: false,
        externalDetector: LazyCatExternalDetector(
          probeTcp: (_, _) async => false,
          listInterfaces: () async => const [],
          probeAndroidVpn: () async => false,
        ),
      ),
    );
    final lc = LazyCatL10n.of(tester.element(find.byType(LazyCatView)));

    container.read(lazyCatUnreadCountProvider.notifier).setCount(2);
    container
        .read(lazyCatUpdateStatesProvider.notifier)
        .setResult(
          'box-1',
          LazyCatSystemUpdateCheckResult(
            info: const LazyCatSystemUpdateInfo(currentVersion: '1.0.0'),
            update: const LazyCatAvailableSystemUpdate(
              targetVersion: '1.1.0',
              updateOs: true,
            ),
          ),
        );
    bridge.eventsCtrl.add(
      LazyCatBridgeEvent(
        id: 'evt-tfa',
        kind: 'event',
        type: 'ui.showTFA',
        requiresReply: true,
        payload: const {'tfaCode': '123456', 'boxName': 'home-box'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(lc.tfaActiveCodesTitle), findsOneWidget);
    expect(find.text('123 456'), findsOneWidget);
    expect(find.text(lc.unreadCount(2)), findsOneWidget);
    expect(find.text(lc.updateAvailableBadge), findsOneWidget);
    await tester.tap(find.text('123 456'));
    await tester.pumpAndSettle();
    expect(copied(), '123456');
    await tester.tap(find.byTooltip(lc.dismiss));
    await tester.pumpAndSettle();
    expect(find.text('123 456'), findsNothing);
    await tester.tap(find.text(lc.uploadLogs));
    await tester.pumpAndSettle();
    expect(find.byType(LazyCatUploadLogSheet), findsOneWidget);
  });

  testWidgets(
    'LazyCatMessagesSheet loads messages & TFA codes and handles actions',
    (tester) async {
      final actions = <String>[];
      var unread = <Map<String, dynamic>>[
        {
          'id': 11,
          'messageType': 7,
          'title': 'New device request',
          'content': 'Bob requests login',
          'meta': '{"uid":"bob","peerId":"p-9"}',
          'createTime': 1710000000,
          'readTime': 0,
        },
        {
          'id': 12,
          'messageType': 1,
          'title': 'System notice',
          'content': 'Backup finished',
          'createTime': 1710000100,
          'readTime': 0,
        },
      ];
      final read = <Map<String, dynamic>>[];

      final bridge = FakeLazyCatBridge();
      bridge.onShellApi = (method, payload) async {
        if (method == LazyCatShellApi.queryBoxListMethod) {
          return _ok({
            'boxes': [
              {'boxId': 'b1', 'boxName': 'home', 'status': 'READY'},
            ],
          });
        }
        if (method == LazyCatShellApi.queryTfaListMethod) {
          return _ok({
            'data': [
              {
                'code': '654321',
                'ip': '10.0.0.8',
                'time': DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000,
                'deviceInfo': {'name': 'WorkMac', 'os': 'macOS'},
              },
            ],
          });
        }
        if (method == LazyCatShellApi.boxHttpRequestMethod) {
          final path = payload['path'] as String;
          final msgId = (payload['body'] as Map<String, dynamic>?)?['msgId'];
          final answer = (payload['body'] as Map<String, dynamic>?)?['answer'];
          switch (path) {
            case LazyCatMessageService.unreadMessagesPath:
              return _httpOk(unread);
            case LazyCatMessageService.readMessagesPath:
              return _httpOk(read);
            case LazyCatMessageService.noTrustDevicePath:
              actions.add('noTrust:$msgId:$answer');
              unread = unread.where((m) => m['id'] != msgId).toList();
              return _httpOk(const {'success': true});
            case LazyCatMessageService.markAsReadPath:
              actions.add('read:$msgId');
              final item = unread.firstWhere((m) => m['id'] == msgId);
              unread = unread.where((m) => m['id'] != msgId).toList();
              read.add({...item, 'readTime': 1710000200});
              return _httpOk(const {'success': true});
            case LazyCatMessageService.deleteMessagePath:
              actions.add('delete:$msgId');
              read.removeWhere((m) => m['id'] == msgId);
              unread = unread.where((m) => m['id'] != msgId).toList();
              return _httpOk(const {'success': true});
          }
        }
        return _ok(const {});
      };

      await pumpHost(
        tester,
        bridge: bridge,
        child: const LazyCatMessagesSheet(),
      );
      final lc = LazyCatL10n.of(
        tester.element(find.byType(LazyCatMessagesSheet)),
      );
      expect(find.text('654 321'), findsOneWidget);
      expect(find.textContaining('WorkMac'), findsOneWidget);
      expect(find.text('New device request'), findsOneWidget);
      expect(find.text('System notice'), findsOneWidget);
      await tester.tap(find.text(lc.approve));
      await tester.pumpAndSettle();
      expect(actions, contains('noTrust:11:0'));
      await tester.tap(find.text(lc.markAsRead));
      await tester.pumpAndSettle();
      expect(actions, contains('read:12'));
      await tester.tap(find.text(lc.messageDelete));
      await tester.pumpAndSettle();
      expect(actions, contains('delete:12'));
      expect(find.text(lc.noMessages), findsOneWidget);
    },
  );

  testWidgets(
    'LazyCatSystemUpdateSheet renders version/changelog and gates admin actions',
    (tester) async {
      var taskState = 'IDLE';
      var autoDownload = false;
      final calls = <String>[];

      final bridge = FakeLazyCatBridge();
      bridge.onShellApi = (method, payload) async {
        if (method == LazyCatShellApi.queryOsStatusMethod) {
          return _ok(const {'status': 'Normal'});
        }
        if (method == LazyCatShellApi.boxHttpRequestMethod) {
          final path = payload['path'] as String;
          final httpMethod = payload['method'] as String;
          calls.add('$httpMethod:$path');
          return switch (path) {
            LazyCatSystemUpdateService.infoPath => _httpOk({
              'currentVersion': '1.0.0',
              'currentBaseosVersion': '2.0.0',
              'task': {
                'state': taskState,
                'completedBytes': 52428800,
                'totalBytes': 104857600,
              },
            }),
            LazyCatSystemUpdateService.checkPath => _httpOk(const {
              'info': {
                'currentVersion': '1.0.0',
                'currentBaseosVersion': '2.0.0',
              },
              'update': {
                'targetVersion': '1.2.0',
                'updateOs': true,
                'totalBytes': 104857600,
                'changelog': '- Fix relay reconnect',
              },
            }),
            LazyCatSystemUpdateService.downloadPath => _httpOk({
              'currentVersion': '1.0.0',
              'task': {'state': taskState = 'DOWNLOADED'},
            }),
            LazyCatSystemUpdateService.installPath => _httpOk({
              'currentVersion': '1.0.0',
              'task': {'state': taskState = 'IDLE'},
            }),
            LazyCatSystemUpdateService.autoDownloadPath => _httpOk({
              'enabled': httpMethod == 'PUT'
                  ? autoDownload = (payload['body'] as Map)['enabled'] as bool
                  : autoDownload,
            }),
            _ => _ok(const {}),
          };
        }
        return _ok(const {});
      };

      const adminBox = LazyCatBoxInfo(
        boxId: 'b1',
        boxName: 'home',
        isAdminLogin: true,
        status: LazyCatBoxStatus.ready,
      );
      await pumpHost(
        tester,
        bridge: bridge,
        child: const LazyCatSystemUpdateSheet(box: adminBox),
      );
      final lc = LazyCatL10n.of(
        tester.element(find.byType(LazyCatSystemUpdateSheet)),
      );

      expect(find.text('1.0.0'), findsOneWidget);
      expect(find.text('1.2.0'), findsOneWidget);
      expect(find.text('- Fix relay reconnect'), findsOneWidget);
      expect(find.text(lc.downloadUpdate), findsOneWidget);
      expect(find.text(lc.autoDownloadUpdate), findsOneWidget);
      await tester.tap(find.text(lc.downloadUpdate));
      await tester.pumpAndSettle();
      expect(
        calls,
        contains('POST:${LazyCatSystemUpdateService.downloadPath}'),
      );
      await tester.tap(find.text(lc.installNow));
      await tester.pumpAndSettle();
      expect(find.text(lc.installConfirmTitle), findsOneWidget);
      await tester.tap(find.text(lc.installNow).last);
      await tester.pumpAndSettle();
      expect(calls, contains('POST:${LazyCatSystemUpdateService.installPath}'));
      taskState = 'IDLE';
      await pumpHost(
        tester,
        bridge: bridge,
        child: const LazyCatSystemUpdateSheet(
          box: LazyCatBoxInfo(
            boxId: 'b1',
            boxName: 'home',
            status: LazyCatBoxStatus.ready,
          ),
        ),
      );
      expect(find.text(lc.downloadUpdate), findsNothing);
      expect(find.text(lc.autoDownloadUpdate), findsNothing);
      expect(find.text(lc.adminOnlyNote), findsOneWidget);
    },
  );

  testWidgets('LazyCatUploadLogSheet submits diagnostics and copies log IDs', (
    tester,
  ) async {
    final copied = mockClipboard(tester);
    Map<String, dynamic>? uploadPayload;
    final bridge = FakeLazyCatBridge();
    bridge.onShellApi = (method, payload) async {
      if (method == LazyCatShellApi.queryLzcServerMethod) {
        return _ok(const {'server': 'hlogs.test'});
      }
      if (method == LazyCatShellApi.uploadDebugInfoMethod) {
        uploadPayload = Map<String, dynamic>.from(payload);
        return _ok(const {
          'id': 'client-log-88',
          'boxId': 'box-log-99',
          'appLogPath': '/var/tmp/backup.zip',
        });
      }
      return _ok(const {});
    };

    await pumpHost(
      tester,
      bridge: bridge,
      child: const LazyCatUploadLogSheet(
        box: LazyCatBoxInfo(
          boxId: 'b1',
          boxName: 'home',
          isAdminLogin: true,
          status: LazyCatBoxStatus.ready,
        ),
      ),
    );
    final lc = LazyCatL10n.of(
      tester.element(find.byType(LazyCatUploadLogSheet)),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Slow relay');
    await tester.enterText(fields.at(1), 'dev@example.com');
    await tester.tap(find.text(lc.uploadLogsShort));
    for (var i = 0; i < 20 && uploadPayload == null; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
    expect(uploadPayload?['boxPeerId'], 'b1');
    expect(uploadPayload?['issueContent'], 'Slow relay');
    expect(uploadPayload?['contact'], 'dev@example.com');
    expect(find.text('client-log-88'), findsOneWidget);
    expect(find.text('box-log-99'), findsOneWidget);
    await tester.tap(find.text('client-log-88'));
    await tester.pumpAndSettle();
    expect(copied(), 'client-log-88');
  });

  testWidgets('LazyCatTfaSheet handles 205 retry, 207 SMS trust, admin button '
      'stream, and member approval request', (tester) async {
    var codeAttempts = 0;
    var roleResponse = 'ADMIN';
    var loginSuccessCount = 0;
    final bridge = FakeLazyCatBridge();
    bridge.onShellApi = (method, payload) async {
      if (method == LazyCatShellApi.firstLoginMethod) {
        if (payload['tfaCode'] == '000000') {
          codeAttempts++;
          return _ok(const {
            'box': {
              'boxId': 'b1',
              'boxName': 'home',
              'status': 'FAILED',
              'failedStatus': 'FAILED_LOGIN_TFA_FAILED',
            },
          });
        }
        loginSuccessCount++;
        return _ok(const {
          'box': {'boxId': 'b1', 'boxName': 'home', 'status': 'READY'},
        });
      }
      if (method == LazyCatShellApi.boxServiceCallMethod) {
        final req = payload['request'] as Map<String, dynamic>;
        return switch (payload['method']) {
          LazyCatAuthService.trustDeviceMethod => _ok({
            'status': req.containsKey('verificationCode')
                ? 'DEVICE_TRUSTED'
                : 'WAIT_VERIFYCODE',
          }),
          LazyCatAuthService.queryUserRoleMethod => _ok({'role': roleResponse}),
          _ => _ok(const {}),
        };
      }
      return _ok(const {});
    };
    bridge.onSubscribeStream = (_, _) async => 'admin-btn-1';

    LazyCatBoxInfo? lastPopped;
    Future<void> openTfa({bool noTrust = false, String user = 'alice'}) async {
      lastPopped = null;
      await pumpHost(
        tester,
        bridge: bridge,
        child: Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              lastPopped = await showFormSheet<LazyCatBoxInfo>(
                context: context,
                builder: (_) => LazyCatTfaSheet(
                  boxNameOrId: 'home',
                  boxId: 'b1',
                  userName: user,
                  password: 'pw',
                  initialNoTrustedDevice: noTrust,
                ),
              );
            },
            child: const Text('open-tfa'),
          ),
        ),
      );
      await tester.tap(find.text('open-tfa'));
      await tester.pumpAndSettle();
    }

    await openTfa();
    final lc = LazyCatL10n.of(tester.element(find.byType(LazyCatTfaSheet)));

    await tester.enterText(find.byType(TextFormField).first, '000000');
    await tester.tap(find.text(lc.verifyAndLogin));
    await tester.pumpAndSettle();
    expect(codeAttempts, 1);
    expect(find.text(lc.failedLoginTfaFailed), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '123456');
    await tester.tap(find.text(lc.verifyAndLogin));
    await tester.pumpAndSettle();
    expect(loginSuccessCount, 1);
    expect(lastPopped?.boxId, 'b1');

    await openTfa(noTrust: true);
    expect(find.text(lc.tfaNoTrustedBanner), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '13800138000');
    await tester.tap(find.text(lc.sendCode));
    await tester.pumpAndSettle();
    expect(find.text(lc.smsCodeSent), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '888888');
    await tester.tap(find.text(lc.verifyAndLogin));
    await tester.pumpAndSettle();
    expect(loginSuccessCount, 2);

    await openTfa();
    await tester.tap(find.text(lc.tfaMethodNoTrust));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lc.checkUserRole));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    bridge.emitStreamData('admin-btn-1', const {
      'status': 'PENDING_BUTTON_CLICK',
    });
    await tester.pump();
    expect(find.text(lc.pressBoxButtonWaiting), findsOneWidget);
    await tester.tap(find.text(lc.cancelVerify));
    await tester.pumpAndSettle();
    expect(bridge.cancelledStreams, contains('admin-btn-1'));
    await tester.tap(find.text(lc.startButtonVerify));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    bridge.emitStreamData('admin-btn-1', const {'status': 'SUCCESS'});
    await tester.pumpAndSettle();
    expect(loginSuccessCount, 3);

    roleResponse = 'USER';
    await openTfa(user: 'bob');
    await tester.tap(find.text(lc.tfaMethodNoTrust));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lc.checkUserRole));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lc.requestAdminApproval));
    await tester.pumpAndSettle();
    expect(find.text(lc.approvalRequestSent), findsOneWidget);
  });
}
