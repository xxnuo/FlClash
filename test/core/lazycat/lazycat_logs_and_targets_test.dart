import 'dart:io';

import 'package:fl_clash/core/lazycat/lazycat.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LazyCat address and target helpers', () {
    test('normalizeLazyCatAddress handles IPv4, IPv6, brackets, and CIDRs', () {
      expect(normalizeLazyCatAddress('1.2.3.4'), '1.2.3.4/32');
      expect(normalizeLazyCatAddress('10.10.1.5/16'), '10.10.0.0/16');
      expect(normalizeLazyCatAddress('fc03::1'), 'fc03::1/128');
      expect(normalizeLazyCatAddress('[fc03::1]'), 'fc03::1/128');
      expect(
        normalizeLazyCatAddress('fc03:1136:3800::/40'),
        'fc03:1136:3800::/40',
      );
      expect(normalizeLazyCatAddress('fd00::1234/8'), 'fd00::/8');
      expect(normalizeLazyCatAddress('*.example.com'), '');
      expect(normalizeLazyCatAddress('10.0.0.1/33'), '');
      expect(normalizeLazyCatAddress('fc03::1/129'), '');
      expect(normalizeLazyCatAddress('[1.2.3.4]'), '');
      expect(normalizeLazyCatAddress('fe80::1%eth0'), '');
    });

    test('collectLazyCatAddresses merges base CIDR, out-of-range box VIPs, '
        'and custom addresses', () {
      expect(lazyCatBaseAddresses, ['fc03:1136:3800::/40']);
      final result = collectLazyCatAddresses(
        const [
          LazyCatBoxInfo(boxId: 'b1', boxVirtualIp: 'fc03:1136:3800::1'),
          LazyCatBoxInfo(boxId: 'b2', boxVirtualIp: 'fd12:3456::9'),
        ],
        extraAddresses: const ['192.168.1.10', '10.10.0.0/16', 'not-an-ip'],
      );
      expect(result, [
        '10.10.0.0/16',
        '192.168.1.10/32',
        'fc03:1136:3800::/40',
        'fd12:3456::9/128',
      ]);
    });

    test('splitLazyCatTargets separates domains and normalized addresses', () {
      final parsed = splitLazyCatTargets(
        'corp.local, *.Example.com\n'
        '192.168.1.10; 10.10.0.0/16\n'
        '[fc03::1], fd00::/8, CORP.LOCAL, 192.168.1.10/32, 10.0.0.1/99',
      );
      expect(parsed.domains, ['corp.local', '*.Example.com']);
      expect(parsed.addresses, [
        '192.168.1.10/32',
        '10.10.0.0/16',
        'fc03::1/128',
        'fd00::/8',
      ]);
    });
  });

  group('LazyCat log capture and diagnostics', () {
    test(
      'DesktopLazyCatBridge captures stderr logs in bounded buffer',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_bridge_logs');
        addTearDown(() => root.deleteSync(recursive: true));

        late FakeProcess proc;
        final forwarded = <String>[];
        final bridge = DesktopLazyCatBridge(
          sidecarPath: '/opt/lzc-bridge',
          fileExists: (_) => true,
          chmod0700: (_) async {},
          onBridgeLog: forwarded.add,
          startProcess: (exe, args, {workingDirectory, environment}) async {
            proc = FakeProcess(
              onStdin: (line) {
                if (line.contains('"appConfigDir"')) {
                  proc.emitOut({
                    'type': 'ready',
                    'state': {
                      'status': 'running',
                      'proxyAddr': '127.0.0.1:18080',
                    },
                  });
                }
              },
            );
            return proc;
          },
        );
        addTearDown(() async {
          await bridge.dispose();
          await proc.closeStreams();
        });

        final streamed = <String>[];
        final sub = bridge.logLines.listen(streamed.add);
        addTearDown(sub.cancel);

        await bridge.start(
          LazyCatStartConfig(appConfigDir: p.join(root.path, 'cfg')),
        );
        for (var i = 0; i < 320; i++) {
          proc.emitErr('stderr line $i');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(bridge.recentLogs.length, 300);
        expect(bridge.recentLogs.first, contains('stderr line 20'));
        expect(bridge.recentLogs.last, contains('stderr line 319'));
        expect(forwarded.last, contains('stderr line 319'));
        expect(streamed.last, contains('stderr line 319'));
      },
    );

    test('LazyCatRuntimeManager collects box history, bridge logs, and rizhi '
        'file tail', () async {
      final root = Directory.systemTemp.createTempSync('lazycat_diag_logs');
      addTearDown(() => root.deleteSync(recursive: true));
      final configDir = p.join(root.path, 'lazycat');
      final rizhiDir = Directory(p.join(configDir, 'rizhi'))
        ..createSync(recursive: true);
      File(
        p.join(rizhiDir.path, 'hportal.log'),
      ).writeAsStringSync('booting hportal\nconnected to relay\n');

      final bridge = FakeLazyCatBridge()
        ..boxes = const [
          LazyCatBoxInfo(
            boxId: 'box-1',
            boxName: 'home-box',
            boxDomain: 'home.heiyu.space',
            boxVirtualIp: 'fc03:1136:3800::10',
            loginUser: 'alice',
            status: LazyCatBoxStatus.failed,
            statusReason: 'handshake timeout after 15s',
          ),
        ];
      final manager = LazyCatRuntimeManager(bridge: bridge);
      addTearDown(manager.dispose);

      await manager.start(LazyCatStartConfig(appConfigDir: configDir));
      bridge.emitLog('[lazycat-sidecar] relay dial failed');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final logs = await manager.readBoxDiagnosticLogs(
        manager.snapshot.boxes.single,
      );
      expect(logs, contains('Box: home-box (box-1)'));
      expect(logs, contains('Status Reason: handshake timeout after 15s'));
      expect(logs, contains('=== Box Events ==='));
      expect(logs, contains('reason=handshake timeout after 15s'));
      expect(logs, contains('=== Bridge Logs ==='));
      expect(logs, contains('[lazycat-sidecar] relay dial failed'));
      expect(logs, contains('=== Sidecar File Logs ==='));
      expect(logs, contains('connected to relay'));
    });
  });

  group('LazyCatL10n', () {
    test('resolves all 7 supported locales and falls back to English', () {
      for (final code in const ['en', 'zh', 'ja', 'ru', 'fr', 'es', 'ko']) {
        final l = LazyCatL10n.forLocale(Locale(code));
        expect(l.settings, isNotEmpty);
        expect(l.targets, isNotEmpty);
        expect(l.viewLogs, isNotEmpty);
        expect(l.logoutConfirm('box-a'), contains('box-a'));
        expect(l.deleteConfirm('box-a'), contains('box-a'));
      }
      expect(LazyCatL10n.forLanguageCode('zh').title, '懒猫微服');
      expect(LazyCatL10n.forLanguageCode('zh').targets, '接管域名和地址');
      expect(
        LazyCatL10n.forLanguageCode('de').settings,
        LazyCatL10n.forLanguageCode('en').settings,
      );
    });
  });
}
