import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/mitm_network.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/actions/setup_profile.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod/riverpod.dart';

import '../core/lazycat/fakes.dart';
import '../helpers/app_paths.dart';
import '../helpers/core_mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(const ConfigPatch());
    globalState.packageInfo = PackageInfo(
      appName: appName,
      packageName: packageName,
      version: '0.0.0',
      buildNumber: '1',
    );
  });

  group('lazyCatSettingProvider and vpnOptionsProvider', () {
    test(
      'updates LazyCat settings and links vpnOptions.lazycatBypassSelf',
      () async {
        final container = ProviderContainer(
          overrides: [
            isDeveloperBuildProvider.overrideWithValue(false),
            mitmModuleNetworkProvider.overrideWith(
              (_) async => const MitmNetwork(),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.listen(lazyCatSettingProvider, (_, _) {});

        expect(container.read(lazyCatSettingProvider), const LazyCat());
        final initialVpn = await container.read(vpnOptionsProvider.future);
        expect(initialVpn.lazycatBypassSelf, isFalse);

        container.read(lazyCatSettingProvider.notifier).value = const LazyCat(
          enable: true,
          customDomains: ['corp.local'],
        );

        expect(container.read(configProvider).lazyCat.enable, isTrue);
        expect(container.read(configProvider).lazyCat.customDomains, [
          'corp.local',
        ]);

        final updatedVpn = await container.read(vpnOptionsProvider.future);
        expect(updatedVpn.lazycatBypassSelf, isTrue);
      },
    );
  });

  group('lazyCatPatchArgProvider', () {
    test(
      'returns disabled patch when setting is off or runtime is not ready',
      () {
        final bridge = FakeLazyCatBridge();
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

        expect(
          container.read(lazyCatPatchArgProvider),
          const LazyCatPatchArg(enable: false),
        );

        container.read(lazyCatSettingProvider.notifier).value = const LazyCat(
          enable: true,
        );
        expect(
          container.read(lazyCatPatchArgProvider),
          const LazyCatPatchArg(enable: false),
        );
      },
    );

    test(
      'builds complete patch merging box domains and custom domains',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_patch_arg');
        addTearDown(() => root.deleteSync(recursive: true));
        await useAppPaths(root);

        final bridge = FakeLazyCatBridge()
          ..boxes = const [
            LazyCatBoxInfo(
              boxId: 'b1',
              boxName: 'alpha',
              boxDomain: 'alpha.heiyu.space',
              status: LazyCatBoxStatus.ready,
              boxOnline: true,
            ),
          ];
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

        await manager.start(
          LazyCatStartConfig(appConfigDir: p.join(root.path, 'lazycat')),
        );
        container.read(lazyCatSettingProvider.notifier).value = const LazyCat(
          enable: true,
          customDomains: ['intranet.corp', '*.corp.local'],
          customAddresses: ['10.10.0.0/16', 'fd00::/8'],
        );

        final patch = container.read(lazyCatPatchArgProvider);
        expect(patch.enable, isTrue);
        expect(patch.proxyAddr, '127.0.0.1:18080');
        expect(
          patch.domains,
          containsAll([
            'heiyu.space',
            '*.heiyu.space',
            'alpha.heiyu.space',
            '*.alpha.heiyu.space',
            'intranet.corp',
            '*.corp.local',
          ]),
        );
        expect(
          patch.cidrs,
          containsAll(['fc03:1136:3800::/40', '10.10.0.0/16', 'fd00::/8']),
        );
        expect(
          patch.bypassExecutable,
          system.isDesktop ? '/opt/flclash/lzc-bridge' : '',
        );
      },
    );
  });

  group('LazyCatAction', () {
    test('setEnabled starts/stops sidecar, syncs patchConfig with dedup, '
        'and resyncs after reconnect', () async {
      final root = Directory.systemTemp.createTempSync('lazycat_action');
      addTearDown(() => root.deleteSync(recursive: true));
      await useAppPaths(root);

      final bridge = FakeLazyCatBridge();
      final manager = LazyCatRuntimeManager(bridge: bridge);
      final mocks = coreMocks();
      final sent = <ConfigPatch>[];
      when(() => mocks.api.patchConfig(any())).thenAnswer((invocation) async {
        sent.add(invocation.positionalArguments.first as ConfigPatch);
        return sent.length;
      });

      final container = ProviderContainer(
        overrides: [
          coreHandlerProvider.overrideWithValue(mocks.controller),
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
      expect(bridge.startCount, 1);
      expect(sent, isEmpty);

      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
      await action.syncToCore();
      expect(sent.length, 1);
      expect(sent.last.lazycat?.enable, isTrue);
      expect(sent.last.lazycat?.proxyAddr, '127.0.0.1:18080');

      await action.syncToCore();
      expect(sent.length, 1);

      await action.setCustomDomains(['  my.corp  ', '', '*.my.corp']);
      expect(sent.length, 2);
      expect(sent.last.lazycat?.domains, containsAll(['my.corp', '*.my.corp']));

      await action.setCustomTargets(
        domains: ['corp.example'],
        addresses: ['192.168.50.10', 'fd12::/16'],
      );
      expect(sent.length, 3);
      expect(sent.last.lazycat?.domains, contains('corp.example'));
      expect(
        sent.last.lazycat?.cidrs,
        containsAll(['fc03:1136:3800::/40', '192.168.50.10/32', 'fd12::/16']),
      );

      final diag = await action.loadBoxLogs(
        const LazyCatBoxInfo(boxId: 'b1', boxName: 'alpha'),
      );
      expect(diag, contains('Box: alpha (b1)'));

      container.read(coreStatusProvider.notifier).value =
          CoreStatus.disconnected;
      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
      await action.syncToCore();
      expect(sent.length, 4);

      await action.setEnabled(false);
      expect(bridge.stopCount, 1);
      expect(sent.length, 5);
      expect(sent.last.lazycat, const LazyCatPatchArg(enable: false));
    });

    test(
      'stopForExit stops running manager and forwards shell actions',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_exit');
        addTearDown(() => root.deleteSync(recursive: true));
        await useAppPaths(root);

        final bridge = FakeLazyCatBridge();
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
        expect(await action.dispatchNetworkChanged(), isTrue);

        await action.setDefaultBox('b1');
        await action.setBoxEnabled('b1', false);
        await action.logoutBox('b1');
        await action.deleteBox('b1');
        await action.refreshBoxes();
        expect(
          bridge.shellCalls.map((call) => call.method),
          containsAll([
            LazyCatShellApi.modifyBoxConfigMethod,
            LazyCatShellApi.logoutBoxMethod,
            LazyCatShellApi.delBoxConfigMethod,
            LazyCatShellApi.queryBoxListMethod,
          ]),
        );

        final stopsBefore = bridge.stopCount;
        await action.stopForExit();
        expect(bridge.stopCount, stopsBefore + 1);
        expect(manager.snapshot.phase, LazyCatRuntimePhase.stopped);
      },
    );

    test(
      'developerBuild suppresses sidecar start in syncFromSetting',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_dev');
        addTearDown(() => root.deleteSync(recursive: true));
        await useAppPaths(root);

        final bridge = FakeLazyCatBridge();
        final manager = LazyCatRuntimeManager(bridge: bridge);
        final container = ProviderContainer(
          overrides: [
            lazyCatRuntimeManagerProvider.overrideWithValue(manager),
            isDeveloperBuildProvider.overrideWithValue(true),
          ],
        );
        addTearDown(() async {
          container.dispose();
          await manager.dispose();
        });
        container.listen(lazyCatSettingProvider, (_, _) {});

        await container.read(lazyCatActionProvider.notifier).setEnabled(true);
        expect(bridge.startCount, 0);
        expect(manager.snapshot.phase, LazyCatRuntimePhase.stopped);
      },
    );

    test('SystemAction.closeCore stops running LazyCat sidecar', () async {
      final root = Directory.systemTemp.createTempSync('lazycat_sys_close');
      addTearDown(() => root.deleteSync(recursive: true));
      await useAppPaths(root);

      final bridge = FakeLazyCatBridge();
      final manager = LazyCatRuntimeManager(bridge: bridge);
      final mocks = coreMocks();
      when(() => mocks.backend.close()).thenAnswer(
        (_) async => const CoreLifecycleResult(
          revision: 1,
          outcome: CoreLifecycleOutcome.applied,
        ),
      );
      when(() => mocks.api.readySession).thenReturn(null);
      final sysAction = _CloseCoreSystemAction();
      final container = ProviderContainer(
        overrides: [
          coreHandlerProvider.overrideWithValue(mocks.controller),
          lazyCatRuntimeManagerProvider.overrideWithValue(manager),
          isDeveloperBuildProvider.overrideWithValue(false),
          systemActionProvider.overrideWith(() => sysAction),
        ],
      );
      globalState.container = container;
      addTearDown(() async {
        container.dispose();
        await manager.dispose();
      });
      container.listen(lazyCatSettingProvider, (_, _) {});
      container.listen(lazyCatRuntimeProvider, (_, _) {});

      await container.read(lazyCatActionProvider.notifier).setEnabled(true);
      expect(manager.snapshot.phase, LazyCatRuntimePhase.running);

      final stopsBefore = bridge.stopCount;
      container.read(systemActionProvider.notifier);
      await sysAction.runCloseCore();
      expect(bridge.stopCount, stopsBefore + 1);
      expect(manager.snapshot.phase, LazyCatRuntimePhase.stopped);
    });

    test(
      'SetupProfileBuilder recipeOf embeds current lazyCatPatchArg',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_recipe');
        addTearDown(() => root.deleteSync(recursive: true));
        await useAppPaths(root);

        final bridge = FakeLazyCatBridge();
        final manager = LazyCatRuntimeManager(bridge: bridge);
        final mocks = coreMocks();
        final container = ProviderContainer(
          overrides: [
            coreHandlerProvider.overrideWithValue(mocks.controller),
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

        await container.read(lazyCatActionProvider.notifier).setEnabled(true);
        final ref = container.read(Provider<Ref>((ref) => ref));
        final builder = SetupProfileBuilder(() => ref, () => mocks.controller);
        final recipe = await builder.recipeOf(
          setupState: const SetupState(
            profileId: null,
            profileLastUpdateDate: null,
            profileType: ProfileType.custom,
            rules: [],
            proxyGroups: [],
            addedRules: [],
            script: null,
            overrides: ProfileOverrides(),
          ),
          inputs: const ConfigInputs(
            patchConfig: PatchClashConfig(),
            appendSystemDns: false,
            bypassPrivateRoute: false,
            authentication: AuthenticationProps(),
            tailscale: Tailscale(),
          ),
        );
        final lazycatPatch = recipe.patch.last.toJson();
        expect(lazycatPatch['op'], 'replace');
        expect(lazycatPatch['path'], '/lazycat');
        expect((lazycatPatch['value'] as Map)['enable'], isTrue);
        expect((lazycatPatch['value'] as Map)['proxy-addr'], '127.0.0.1:18080');
      },
    );

    test(
      'vpnRouteAddress carves out LazyCat IPv4 and IPv6 CIDRs when enabled',
      () async {
        final routesWithBypassOff = await const Tun().vpnRouteAddress(
          bypassPrivateRoute: true,
        );
        final routesWithLazyCat = await const Tun().vpnRouteAddress(
          bypassPrivateRoute: true,
          alwaysInclude: const [
            'fc03:1136:3800::/40',
            '10.10.0.0/16',
            'fd00::/16',
          ],
        );
        expect(routesWithBypassOff, isNot(contains('fc03:1136:3800::/40')));
        expect(routesWithLazyCat, contains('fc03:1136:3800::/40'));
        expect(routesWithLazyCat, contains('10.10.0.0/16'));
        expect(routesWithLazyCat, contains('fd00::/16'));
        expect(routesWithLazyCat, isNot(contains('fc00::/7')));
        expect(routesWithLazyCat, isNot(contains('10.0.0.0/8')));

        final container = ProviderContainer(
          overrides: [
            isDeveloperBuildProvider.overrideWithValue(false),
            mitmModuleNetworkProvider.overrideWith(
              (_) async => const MitmNetwork(),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.listen(lazyCatSettingProvider, (_, _) {});
        container.read(lazyCatSettingProvider.notifier).value = const LazyCat(
          enable: true,
          customAddresses: ['10.20.0.0/16'],
        );
        final providerRoutes = await container.read(
          vpnRouteAddressProvider.future,
        );
        expect(providerRoutes, contains('fc03:1136:3800::/40'));
        expect(providerRoutes, contains('10.20.0.0/16'));
      },
    );

    test(
      'passes inboundForward config with excluded controller/proxy ports and toggles cleanly',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_inbound');
        addTearDown(() => root.deleteSync(recursive: true));
        await useAppPaths(root);

        final bridge = FakeLazyCatBridge();
        final manager = LazyCatRuntimeManager(bridge: bridge);
        final mocks = coreMocks();
        when(() => mocks.api.patchConfig(any())).thenAnswer((_) async => 1);
        final container = ProviderContainer(
          overrides: [
            coreHandlerProvider.overrideWithValue(mocks.controller),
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
        container.read(coreStatusProvider.notifier).value =
            CoreStatus.connected;
        container
            .read(patchClashConfigProvider.notifier)
            .update(
              (s) => s.copyWith(
                allowLan: false,
                mixedPort: 7890,
                externalController: ExternalControllerStatus.open,
              ),
            );

        await container.read(lazyCatActionProvider.notifier).setEnabled(true);
        expect(bridge.startCount, 1);
        final firstCfg = bridge.lastStartConfig!;
        expect(firstCfg.inboundForward?.enabled, isTrue);
        expect(
          firstCfg.inboundForward?.excludePorts,
          containsAll(<int>[7890, 9090]),
        );
        expect(firstCfg.toJson()['inboundForward'], <String, dynamic>{
          'enabled': true,
          'excludePorts': firstCfg.inboundForward!.excludePorts,
        });

        await container
            .read(lazyCatActionProvider.notifier)
            .setInboundForward(false);
        expect(bridge.startCount, 2);
        expect(bridge.lastStartConfig?.inboundForward, isNull);
        expect(
          bridge.lastStartConfig?.toJson().containsKey('inboundForward'),
          isFalse,
        );
        expect(firstCfg.modules?.notification, isTrue);
        expect(
          firstCfg.extraLogPaths['lfc-client.log'],
          p.join(root.path, 'lazycat', 'lfc-client.log'),
        );
      },
    );

    test(
      'uploads logs, tracks unread count, and throttles update checks',
      () async {
        final root = Directory.systemTemp.createTempSync('lazycat_ext_act');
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
        expect((await action.uploadLogs(issueContent: 'bug')).id, 'u-9');
        expect(
          File(p.join(root.path, 'lazycat', 'lfc-client.log')).existsSync(),
          isTrue,
        );
        expect((await action.loadMessages(includeTfa: false)).unreadCount, 1);
        expect(container.read(lazyCatUnreadCountProvider), 1);
        expect(await action.handleNoTrustDevice('b1', 5, accept: true), isTrue);
        expect(container.read(lazyCatUnreadCountProvider), 0);

        final t0 = DateTime.utc(2026, 6, 1, 10);
        await action.checkBoxSystemUpdate('b1', now: t0);
        await action.checkBoxSystemUpdate(
          'b1',
          now: t0.add(const Duration(hours: 2)),
        );
        expect(checkCalls, 1);
        await action.checkBoxSystemUpdate('b1', force: true, now: t0);
        expect(checkCalls, 2);
        expect(
          container.read(lazyCatUpdateStatesProvider)['b1']?.hasUpdate,
          isTrue,
        );
      },
    );
  });
}

class _CloseCoreSystemAction extends SystemAction {
  Future<void> runCloseCore() => closeCore();
}
