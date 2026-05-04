import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wifi_ssid/wifi_ssid.dart';

class RunView extends ConsumerStatefulWidget {
  const RunView({super.key});

  @override
  ConsumerState createState() => _RunViewState();
}

class _RunViewState extends ConsumerState<RunView> {
  void _handleRequestLocationPermission() {
    final permission = ref.read(locationPermissionsProvider);
    if (permission == WifiSsidPermission.granted) {
      return;
    }
    if (permission == WifiSsidPermission.permanentlyDenied) {
      if (system.isMacOS) {
        globalState.showMessage(
          title: '需要位置权限',
          cancelable: false,
          message: TextSpan(
            style: context.textTheme.bodyMedium,
            children: const [
              TextSpan(text: '1. 打开 '),
              TextSpan(text: '系统设置'),
              TextSpan(text: ' > '),
              TextSpan(text: '隐私与安全性'),
              TextSpan(text: '\n2. 选择 '),
              TextSpan(text: '定位服务'),
              TextSpan(text: '\n3. 在右侧列表中找到并勾选 '),
              TextSpan(text: appName),
              TextSpan(text: '\n\n完成设置后，返回应用即可正常使用。感谢您的配合。'),
            ],
          ),
        );
      }
      if (system.isAndroid) {}
      return;
    }
    WifiSsidManager.instance.checkPermission();
  }

  void _handleOpenBatteryOptimizationSettings() {
    final batteryOptimizationDisable = ref.read(
      batteryOptimizationDisableProvider,
    );
    if (batteryOptimizationDisable) {
      return;
    }
    app?.openBatteryOptimizationSettings();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final batteryOptimizationDisable = ref.watch(
      batteryOptimizationDisableProvider,
    );
    final locationPermissions = ref.watch(locationPermissionsProvider);
    return CommonScaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: generateSectionV3(
                title: '前置条件',
                items: [
                  if (system.isAndroid)
                    DecorationListItem(
                      onPressed: _handleOpenBatteryOptimizationSettings,
                      minVerticalPadding: 8,
                      title: const Text('忽略电池优化'),
                      subtitle: const Text('为保证后台运行，请关闭本应用的电池优化。点击前往设置。'),
                      trailing: Switch(
                        value: batteryOptimizationDisable,
                        onChanged: (_) {
                          _handleOpenBatteryOptimizationSettings();
                        },
                      ),
                    ),
                  if (system.isAndroid || system.isMacOS)
                    DecorationListItem(
                      onPressed: _handleRequestLocationPermission,
                      minVerticalPadding: 8,
                      title: const Text('位置权限'),
                      subtitle: const Text('根据系统要求，获取Wi-Fi名称需要您授予位置权限。'),
                      trailing: Switch(
                        value:
                            locationPermissions == WifiSsidPermission.granted,
                        onChanged: (_) {
                          _handleRequestLocationPermission();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: ListHeader(
                title: '排除SSIDs',
                subTitle: '连接到被排除SSID的WIFI时，将会自动切换应用运行状态',
                actions: [
                  CommonMinFilledButtonTheme(
                    child: FilledButton.tonal(
                      onPressed: () {},
                      child: Text(appLocalizations.add),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
            ).copyWith(top: 12),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 0,
                  vertical: 48,
                ),
                // type: CommonCardType.filled,
                child: const NullStatus(label: 'SSIDs为空'),
              ),
            ),
          ),
        ],
      ),
      title: '按需运行',
    );
  }
}
