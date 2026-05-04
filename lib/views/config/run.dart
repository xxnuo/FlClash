import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RunView extends ConsumerStatefulWidget {
  const RunView({super.key});

  @override
  ConsumerState createState() => _RunViewState();
}

class _RunViewState extends ConsumerState<RunView> {
  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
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
                      onPressed: () {},
                      minVerticalPadding: 8,
                      title: const Text('忽略电池优化'),
                      subtitle: const Text('为保证后台运行，请关闭本应用的电池优化。点击前往设置。'),
                      trailing: Switch(value: false, onChanged: (_) {}),
                    ),
                  DecorationListItem(
                    onPressed: () {},
                    minVerticalPadding: 8,
                    title: const Text('位置权限'),
                    subtitle: const Text('根据系统要求，获取Wi-Fi名称需要您授予位置权限。'),
                    trailing: Switch(value: false, onChanged: (_) {}),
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
              child: CommonCard(
                onPressed: () {},
                radius: 24,
                padding: const EdgeInsets.symmetric(
                  horizontal: 0,
                  vertical: 60,
                ),
                type: CommonCardType.filled,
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
