import 'dart:io';

import 'package:fl_clash/core/lazycat/lazycat.dart';
import 'package:fl_clash/core/lazycat/lifecycle_bridge.dart';
import 'package:fl_clash/models/models.dart' show LazyCat;
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers/app_paths.dart';
import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LazyCatLogUploadService and RuntimeManager platform events', () {
    test(
      'writes diagnostic log, resolves hlogs host, and uploads debug info',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'lazycat_log_upload',
        );
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final logPath = p.join(tempDir.path, 'lfc-client.log');

        final bridge = FakeLazyCatBridge();
        addTearDown(bridge.dispose);
        bridge.onShellApi = (method, payload) async {
          if (method == LazyCatShellApi.queryLzcServerMethod) {
            return const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{'domain': 'logs.example.test'},
            };
          }
          if (method == LazyCatShellApi.uploadDebugInfoMethod) {
            expect(payload['url'], 'https://logs.example.test');
            expect(payload['boxPeerId'], 'peer-1');
            return const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'id': 'dbg-42',
                'boxId': 'b1',
                'appLogPath': '/tmp/dbg.tar.gz',
              },
            };
          }
          return const <String, dynamic>{
            'ok': true,
            'response': <String, dynamic>{},
          };
        };

        final service = LazyCatLogUploadService(LazyCatShellApi(bridge));
        final result = await service.upload(
          version: '1.0.0',
          issueContent: 'cannot connect',
          contact: 'user@example.test',
          boxPeerId: 'peer-1',
          diagnosticLogPath: logPath,
          diagnosticSummary: '=== LFC Summary ===',
        );
        expect(File(logPath).readAsStringSync(), '=== LFC Summary ===');
        expect(result.id, 'dbg-42');
        expect(result.boxId, 'b1');
        expect(result.uploadUrl, 'https://logs.example.test');
      },
    );

    test(
      'auto-handles ui.showTFA, ui.closeDialog, notification.notify, and rejects unknown',
      () async {
        final bridge = FakeLazyCatBridge();
        final manager = LazyCatRuntimeManager(bridge: bridge);
        addTearDown(manager.dispose);

        final prompts = <LazyCatIncomingTfaPrompt>[];
        final closed = <int>[];
        final notifs = <LazyCatNotificationEvent>[];
        final s1 = manager.tfaPrompts.listen(prompts.add);
        final s2 = manager.closedDialogs.listen(closed.add);
        final s3 = manager.notifications.listen(notifs.add);
        addTearDown(() async {
          await s1.cancel();
          await s2.cancel();
          await s3.cancel();
        });

        bridge.eventsCtrl.add(
          LazyCatBridgeEvent(
            id: 'ev-tfa',
            kind: 'platform',
            type: 'ui.showTFA',
            requiresReply: true,
            payload: const <String, dynamic>{
              'tfaCode': '246810',
              'boxName': 'home-box',
            },
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(prompts.single.tfaCode, '246810');
        expect(prompts.single.boxName, 'home-box');
        final dialogId = prompts.single.dialogId;
        expect(manager.snapshot.activeTfaPrompts.single.dialogId, dialogId);
        expect(bridge.resolved.first['eventId'], 'ev-tfa');
        expect((bridge.resolved.first['payload'] as Map)['dialogId'], dialogId);

        bridge.eventsCtrl.add(
          LazyCatBridgeEvent(
            id: 'ev-close',
            kind: 'platform',
            type: 'ui.closeDialog',
            requiresReply: true,
            payload: <String, dynamic>{'dialogId': dialogId},
          ),
        );
        bridge.eventsCtrl.add(
          LazyCatBridgeEvent(
            id: 'ev-notify',
            kind: 'platform',
            type: 'notification.notify',
            requiresReply: true,
            payload: const <String, dynamic>{
              'boxId': 'b1',
              'appId': 'app.demo',
              'title': 'Backup done',
              'body': 'All files synced',
              'deeplinkUrl': 'lzc://app.demo',
            },
          ),
        );
        bridge.eventsCtrl.add(
          LazyCatBridgeEvent(
            id: 'ev-unknown',
            kind: 'platform',
            type: 'platform.unknown',
            requiresReply: true,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(closed, <int>[dialogId]);
        expect(manager.snapshot.activeTfaPrompts, isEmpty);
        expect(notifs.single.title, 'Backup done');
        expect(notifs.single.deeplinkUrl, 'lzc://app.demo');
        expect(bridge.resolved.length, 3);
        expect(bridge.rejected.single['eventId'], 'ev-unknown');
        expect(bridge.rejected.single['code'], 'UNSUPPORTED');
      },
    );

    test(
      'LazyCatAction delegates remaining message, update, and auth calls',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_act_more');
        addTearDown(() => root.deleteSync(recursive: true));
        await useAppPaths(root);
        final bridge = FakeLazyCatBridge();
        installLazyCatServiceMocks(bridge);
        final manager = LazyCatRuntimeManager(bridge: bridge);
        final container = ProviderContainer(
          overrides: [
            lazyCatRuntimeManagerProvider.overrideWithValue(manager),
            isDeveloperBuildProvider.overrideWithValue(false),
          ],
        );
        addTearDown(() async {
          container.dispose();
          await manager.dispose();
        });
        container.listen(lazyCatSettingProvider, (_, _) {});
        container.listen(lazyCatRuntimeProvider, (_, _) {});

        final action = container.read(lazyCatActionProvider.notifier);
        await action.setEnabled(true);
        expect(await action.markMessageRead('b1', 5), isTrue);
        expect(await action.markAllMessagesRead('b1', const [5, 6]), 2);
        expect(await action.deleteMessage('b1', 5), isTrue);
        action.dismissTfaPrompt(1);
        expect(
          (await action.getBoxSystemUpdateInfo('b1')).currentVersion,
          '1.0',
        );
        expect(
          (await action.downloadBoxSystemUpdate('b1')).currentVersion,
          '1.0',
        );
        expect((await action.pauseBoxSystemUpdate('b1')).currentVersion, '1.0');
        expect(await action.installBoxSystemUpdate('b1'), isNull);
        expect(await action.getBoxAutoDownload('b1'), isTrue);
        expect(await action.setBoxAutoDownload('b1', false), isTrue);
        expect(
          (await action.queryBoxOsStatus('b1')).status,
          LazyCatOsStatusKind.normal,
        );
        expect(
          (await action.trustDeviceByPhone(
            boxId: 'b1',
            user: 'u',
            password: 'p',
            phoneNumber: '138',
          )).status,
          LazyCatTrustDeviceStatus.deviceTrusted,
        );
        expect(
          await action.queryBoxUserRole(boxId: 'b1', uid: 'u', password: 'p'),
          LazyCatUserRole.user,
        );
        final admin = await action.startNoTrustDeviceAdmin(
          boxId: 'b1',
          uid: 'u',
          password: 'p',
        );
        expect(await action.cancelBoxStream(admin.streamId), isTrue);
        await admin.cancel();
        await action.requestNoTrustDeviceUser(
          boxId: 'b1',
          uid: 'u',
          password: 'p',
        );
      },
    );

    testWidgets(
      'LazyCatLifecycleBridge handles events safely without Navigator and checks updates',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('lazycat_lifecycle');
        addTearDown(() => root.deleteSync(recursive: true));
        await useAppPaths(root);
        var checkCalls = 0;
        final bridge = FakeLazyCatBridge();
        installLazyCatServiceMocks(
          bridge,
          onSystemUpdateCheck: () => checkCalls++,
        );
        final manager = LazyCatRuntimeManager(bridge: bridge);
        final container = ProviderContainer(
          overrides: [
            lazyCatRuntimeManagerProvider.overrideWithValue(manager),
            isDeveloperBuildProvider.overrideWithValue(false),
            lazyCatSettingProvider.overrideWithBuild(
              (_, _) => const LazyCat(enable: true),
            ),
          ],
        );
        addTearDown(() async {
          container.dispose();
          await manager.dispose();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const LazyCatLifecycleBridge(child: SizedBox.shrink()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump();
        expect(checkCalls, 1);

        bridge.eventsCtrl.add(
          LazyCatBridgeEvent(
            id: 'lc-tfa',
            kind: 'platform',
            type: 'ui.showTFA',
            requiresReply: true,
            payload: const <String, dynamic>{
              'tfaCode': '111222',
              'boxName': 'home',
            },
          ),
        );
        bridge.eventsCtrl.add(
          LazyCatBridgeEvent(
            id: 'lc-notify',
            kind: 'platform',
            type: 'notification.notify',
            requiresReply: true,
            payload: const <String, dynamic>{
              'boxId': 'b1',
              'title': 'Hello',
              'body': 'World',
            },
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump();
        expect(container.read(lazyCatUnreadCountProvider), 1);
      },
    );
  });
}
