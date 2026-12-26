import 'dart:async';

import 'package:fl_clash/core/lazycat/lazycat.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LazyCatBoxStatus, LazyCatFailedStatus, and StartConfig', () {
    test('maps proto BoxStatus numbers 0..4 and FailedStatus codes', () {
      expect(LazyCatBoxStatus.parse(0), LazyCatBoxStatus.disabled);
      expect(LazyCatBoxStatus.parse(1), LazyCatBoxStatus.connecting);
      expect(LazyCatBoxStatus.parse(2), LazyCatBoxStatus.ready);
      expect(LazyCatBoxStatus.parse(3), LazyCatBoxStatus.failed);
      expect(LazyCatBoxStatus.parse(4), LazyCatBoxStatus.enabled);
      expect(LazyCatBoxStatus.parse('2'), LazyCatBoxStatus.ready);
      expect(
        LazyCatBoxStatus.parse('BOX_STATUS_FAILED'),
        LazyCatBoxStatus.failed,
      );

      expect(
        LazyCatFailedStatus.parse(100),
        LazyCatFailedStatus.localDisabledBox,
      );
      expect(
        LazyCatFailedStatus.parse(101),
        LazyCatFailedStatus.localNoSuchBox,
      );
      expect(
        LazyCatFailedStatus.parse(102),
        LazyCatFailedStatus.localConnectingTimeout,
      );
      expect(
        LazyCatFailedStatus.parse(103),
        LazyCatFailedStatus.localDeviceRemoved,
      );
      expect(
        LazyCatFailedStatus.parse(200),
        LazyCatFailedStatus.loginHserverNotInit,
      );
      expect(
        LazyCatFailedStatus.parse(201),
        LazyCatFailedStatus.loginInvalidPassword,
      );
      expect(
        LazyCatFailedStatus.parse(202),
        LazyCatFailedStatus.loginTokenExpired,
      );
      expect(
        LazyCatFailedStatus.parse(203),
        LazyCatFailedStatus.loginMismatchBoxVersion,
      );
      expect(
        LazyCatFailedStatus.parse(204),
        LazyCatFailedStatus.loginTfaRequire,
      );
      expect(
        LazyCatFailedStatus.parse(205),
        LazyCatFailedStatus.loginTfaFailed,
      );
      expect(
        LazyCatFailedStatus.parse(206),
        LazyCatFailedStatus.loginTfaTimeout,
      );
      expect(
        LazyCatFailedStatus.parse(207),
        LazyCatFailedStatus.loginNoTrustedDeviceOnline,
      );
      expect(
        LazyCatFailedStatus.parse(301),
        LazyCatFailedStatus.boxsysUnknownException,
      );
      expect(
        LazyCatFailedStatus.parse(302),
        LazyCatFailedStatus.boxsysWaitingDatadiskDecryption,
      );
      expect(
        LazyCatFailedStatus.parse(303),
        LazyCatFailedStatus.boxsysDatadiskNotInit,
      );

      expect(isLazyCatTfaRequiredStatus(204), isTrue);
      expect(isLazyCatTfaRequiredStatus(207), isFalse);
      expect(isLazyCatNeedsTfaFlow(204), isTrue);
      expect(isLazyCatNeedsTfaFlow(207), isTrue);

      const box207 = LazyCatBoxInfo(failedStatus: '207');
      expect(box207.requiresTfa, isTrue);
      expect(box207.needsTfaFlow, isTrue);
      expect(box207.isNoTrustedDeviceOnline, isTrue);
      expect(
        const LazyCatBoxInfo(failedStatus: '205').isTfaCodeInvalid,
        isTrue,
      );
      expect(const LazyCatBoxInfo(failedStatus: '206').isTfaTimeout, isTrue);
    });

    test('serializes modules and extraLogPaths on LazyCatStartConfig', () {
      const config = LazyCatStartConfig(
        appConfigDir: 'cfg',
        modules: LazyCatModuleConfig(notification: true),
        extraLogPaths: <String, String>{'lfc-client.log': 'cfg/lfc-client.log'},
      );
      expect(config.toJson()['modules'], <String, dynamic>{
        'notification': true,
      });
      expect(config.toJson()['extraLogPaths'], <String, String>{
        'lfc-client.log': 'cfg/lfc-client.log',
      });
      expect(config.copyWith(clearModules: true).modules, isNull);
    });
  });

  group('LazyCatAuthService', () {
    test(
      'handles TrustDevice, QueryUserRole, NoTrustDeviceUser, and Admin stream',
      () async {
        final bridge = FakeLazyCatBridge();
        addTearDown(bridge.dispose);
        bridge.onShellApi = (method, payload) async {
          expect(method, LazyCatShellApi.boxServiceCallMethod);
          expect(
            payload['serviceName'],
            LazyCatAuthService.unsafeBridgeServiceName,
          );
          final req = payload['request'] as Map<String, dynamic>;
          return switch (payload['method']) {
            LazyCatAuthService.trustDeviceMethod => <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'status': req.containsKey('verificationCode')
                    ? 'DEVICE_TRUSTED'
                    : 'WAIT_VERIFYCODE',
                'reason': 'sms sent',
              },
            },
            LazyCatAuthService.queryUserRoleMethod => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{'role': 'ADMIN'},
            },
            LazyCatAuthService.noTrustDeviceUserMethod =>
              const <String, dynamic>{
                'ok': true,
                'response': <String, dynamic>{},
              },
            _ => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{},
            },
          };
        };
        bridge.onSubscribeStream = (method, payload) async {
          expect(method, LazyCatShellApi.boxServiceSubscribeMethod);
          expect(
            payload['method'],
            LazyCatAuthService.noTrustDeviceAdminMethod,
          );
          return 'admin-stream-1';
        };

        final auth = LazyCatAuthService(LazyCatShellApi(bridge), bridge.events);
        final step1 = await auth.trustDevice(
          boxId: 'b1',
          user: 'alice',
          password: 'pw',
          phoneNumber: '13800000000',
        );
        expect(step1.status, LazyCatTrustDeviceStatus.waitVerifyCode);
        final step2 = await auth.trustDevice(
          boxId: 'b1',
          user: 'alice',
          password: 'pw',
          phoneNumber: '13800000000',
          verificationCode: '123456',
        );
        expect(step2.status, LazyCatTrustDeviceStatus.deviceTrusted);

        expect(
          await auth.queryUserRole(boxId: 'b1', uid: 'alice', password: 'pw'),
          LazyCatUserRole.admin,
        );
        await auth.requestNoTrustDeviceUser(
          boxId: 'b1',
          uid: 'bob',
          password: 'pw',
        );

        final adminStream = await auth.startNoTrustDeviceAdmin(
          boxId: 'b1',
          uid: 'alice',
          password: 'pw',
        );
        final events = <LazyCatNoTrustAdminEvent>[];
        final done = Completer<void>();
        adminStream.events.listen(events.add, onDone: done.complete);

        bridge.emitStreamData('admin-stream-1', const <String, dynamic>{
          'status': 'PENDING_BUTTON_CLICK',
          'reason': 'press power button',
        });
        bridge.emitStreamData('admin-stream-1', const <String, dynamic>{
          'status': 'SUCCESS',
        });
        bridge.emitStreamEnd('admin-stream-1');
        await done.future;

        expect(events.map((e) => e.status), const <LazyCatNoTrustAdminStatus>[
          LazyCatNoTrustAdminStatus.pendingButtonClick,
          LazyCatNoTrustAdminStatus.success,
        ]);

        final stream2 = await auth.startNoTrustDeviceAdmin(
          boxId: 'b1',
          uid: 'alice',
          password: 'pw',
        );
        await stream2.cancel();
        expect(bridge.cancelledStreams, contains('admin-stream-1'));
      },
    );

    test('filters active TFA entries within 5 minutes', () async {
      final now = DateTime.utc(2026, 6, 1, 12, 0, 0);
      final active = LazyCatTfaEntry.fromJson(<String, dynamic>{
        'code': '112233',
        'ip': '10.0.0.1',
        'ipLocation': 'Shanghai',
        'time':
            now.subtract(const Duration(minutes: 2)).millisecondsSinceEpoch ~/
            1000,
        'deviceInfo': const <String, dynamic>{
          'name': 'Laptop',
          'model': 'X1',
          'os': 'Linux',
        },
      });
      final expired = LazyCatTfaEntry.fromJson(<String, dynamic>{
        'code': '998877',
        'time':
            now.subtract(const Duration(minutes: 6)).millisecondsSinceEpoch ~/
            1000,
      });
      expect(active.isActive(now), isTrue);
      expect(active.deviceName, 'Laptop');
      expect(expired.isActive(now), isFalse);
    });
  });

  group('LazyCatMessageService', () {
    test('merges unread/read, attaches TFA, and handles actions', () async {
      final now = DateTime.utc(2026, 6, 1, 12, 0, 0);
      final bridge = FakeLazyCatBridge();
      addTearDown(bridge.dispose);
      bridge.onShellApi = (method, payload) async {
        if (method == LazyCatShellApi.queryTfaListMethod) {
          return <String, dynamic>{
            'ok': true,
            'response': <String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'code': '556677',
                  'time': now
                      .subtract(const Duration(minutes: 1))
                      .toIso8601String(),
                },
                <String, dynamic>{
                  'code': '000000',
                  'time': now
                      .subtract(const Duration(minutes: 10))
                      .toIso8601String(),
                },
              ],
            },
          };
        }
        final path = payload['path'] as String;
        return switch (path) {
          LazyCatMessageService.unreadMessagesPath => <String, dynamic>{
            'ok': true,
            'response': <String, dynamic>{
              'statusCode': 200,
              'body': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 10,
                  'messageType': 7,
                  'title': 'Approve login',
                  'content': 'New device requests trust',
                  'meta': '{"uid":"bob","peerId":"peer-9"}',
                  'createTime': 1700000200,
                  'readTime': 0,
                },
              ],
            },
          },
          LazyCatMessageService.readMessagesPath => <String, dynamic>{
            'ok': true,
            'response': <String, dynamic>{
              'statusCode': 200,
              'body': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 9,
                  'messageType': 1,
                  'title': 'System notice',
                  'content': 'Done',
                  'meta': '',
                  'createTime': 1700000100,
                  'readTime': 1700000150,
                },
              ],
            },
          },
          _ => const <String, dynamic>{
            'ok': true,
            'response': <String, dynamic>{
              'statusCode': 200,
              'body': <String, dynamic>{'success': true},
            },
          },
        };
      };

      final service = LazyCatMessageService(LazyCatShellApi(bridge));
      const box = LazyCatBoxInfo(
        boxId: 'b1',
        boxName: 'home',
        status: LazyCatBoxStatus.ready,
      );
      final snap = await service.listBoxMessages(
        box,
        acceptLanguage: 'zh-CN',
        now: now,
      );
      expect(snap.unreadCount, 1);
      expect(snap.fallbackLegacy, isFalse);
      expect(snap.supportsDelete, isTrue);
      expect(snap.messages.first.isNoTrustDeviceRequest, isTrue);
      expect(snap.messages.first.canApproveNoTrustDevice, isTrue);
      expect(snap.messages.first.noTrustUid, 'bob');
      expect(snap.messages.first.noTrustPeerId, 'peer-9');
      expect(snap.activeTfaCodes.map((e) => e.code), const <String>['556677']);

      expect(await service.markAsRead('b1', 10), isTrue);
      expect(await service.markAllAsRead('b1', const <int>[10, 11]), 2);
      expect(await service.deleteMessage('b1', 9), isTrue);
      expect(await service.handleNoTrustDevice('b1', 10, accept: true), isTrue);
      expect(
        await service.handleNoTrustDevice('b1', 10, accept: false),
        isTrue,
      );

      final noTrustCalls = bridge.shellCalls
          .where(
            (c) => c.payload['path'] == LazyCatMessageService.noTrustDevicePath,
          )
          .toList();
      expect((noTrustCalls[0].payload['body'] as Map)['answer'], 0);
      expect((noTrustCalls[1].payload['body'] as Map)['answer'], 1);
    });

    test('falls back to /message/messages on 404 from older boxes', () async {
      final bridge = FakeLazyCatBridge();
      addTearDown(bridge.dispose);
      bridge.onShellApi = (method, payload) async {
        final path = payload['path'];
        if (path == LazyCatMessageService.unreadMessagesPath) {
          return const <String, dynamic>{
            'ok': true,
            'response': <String, dynamic>{
              'statusCode': 404,
              'bodyText': 'Not Found',
            },
          };
        }
        return <String, dynamic>{
          'ok': true,
          'response': <String, dynamic>{
            'statusCode': 200,
            'body': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'messageType': 2,
                'title': 'Legacy',
                'meta': '{"uid":"u1","peerId":"p1"}',
                'readTime': 0,
              },
            ],
          },
        };
      };

      final service = LazyCatMessageService(LazyCatShellApi(bridge));
      final snap = await service.listBoxMessages(
        const LazyCatBoxInfo(boxId: 'old', status: LazyCatBoxStatus.ready),
        includeTfa: false,
      );
      expect(snap.fallbackLegacy, isTrue);
      expect(snap.supportsDelete, isFalse);
      expect(snap.supportsMarkRead, isFalse);
      expect(snap.unreadCount, 1);
      expect(snap.messages.single.isNoTrustDeviceRequest, isTrue);
    });
  });

  group('LazyCatSystemUpdateService', () {
    test(
      'covers info, check, download, pause, install 202, auto-download, OsStatus',
      () async {
        final bridge = FakeLazyCatBridge();
        addTearDown(bridge.dispose);
        bridge.onShellApi = (method, payload) async {
          if (method == LazyCatShellApi.queryOsStatusMethod) {
            return const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'status': 'Upgrading',
                'exceptionReason': '',
              },
            };
          }
          expect(payload['target'], 'box_domain');
          return switch (payload['path']) {
            LazyCatSystemUpdateService.infoPath => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'statusCode': 200,
                'body': <String, dynamic>{
                  'currentVersion': '1.2.0',
                  'currentBaseosVersion': '0.9.0',
                  'task': <String, dynamic>{
                    'state': 'DOWNLOADING',
                    'targetVersion': '1.3.0',
                    'completedBytes': 50,
                    'totalBytes': 100,
                  },
                },
              },
            },
            LazyCatSystemUpdateService.checkPath => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'statusCode': 200,
                'body': <String, dynamic>{
                  'info': <String, dynamic>{'currentVersion': '1.2.0'},
                  'update': <String, dynamic>{
                    'targetVersion': '1.3.0',
                    'updateOs': true,
                    'totalBytes': 1024,
                    'changelog': 'Bug fixes',
                  },
                },
              },
            },
            LazyCatSystemUpdateService.downloadPath => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'statusCode': 200,
                'body': <String, dynamic>{
                  'currentVersion': '1.2.0',
                  'task': <String, dynamic>{'state': 'DOWNLOADING'},
                },
              },
            },
            LazyCatSystemUpdateService.pausePath => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'statusCode': 200,
                'body': <String, dynamic>{
                  'currentVersion': '1.2.0',
                  'task': <String, dynamic>{'state': 'PAUSED'},
                },
              },
            },
            LazyCatSystemUpdateService.installPath => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{'statusCode': 202},
            },
            LazyCatSystemUpdateService.autoDownloadPath => <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{
                'statusCode': 200,
                'body': <String, dynamic>{
                  'enabled': payload['method'] == 'PUT'
                      ? (payload['body'] as Map)['enabled']
                      : true,
                },
              },
            },
            _ => const <String, dynamic>{
              'ok': true,
              'response': <String, dynamic>{'statusCode': 200},
            },
          };
        };

        final service = LazyCatSystemUpdateService(LazyCatShellApi(bridge));
        final info = await service.getInfo('b1');
        expect(info.task?.state, LazyCatSystemUpdateState.downloading);
        expect(info.task?.progress, 0.5);

        final check = await service.checkUpdate('b1');
        expect(check.hasUpdate, isTrue);
        expect(check.update?.targetVersion, '1.3.0');

        expect(
          (await service.startDownload('b1')).task?.state,
          LazyCatSystemUpdateState.downloading,
        );
        expect(
          (await service.pauseDownload('b1')).task?.state,
          LazyCatSystemUpdateState.paused,
        );
        expect(await service.installUpdate('b1'), isNull);
        expect(await service.getAutoDownload('b1'), isTrue);
        expect(await service.setAutoDownload('b1', false), isFalse);

        final os = await service.queryOsStatus('b1');
        expect(os.status, LazyCatOsStatusKind.upgrading);
      },
    );
  });
}
