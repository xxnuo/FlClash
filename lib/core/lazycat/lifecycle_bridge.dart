import 'dart:async';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/lazycat.dart';
import 'package:fl_clash/providers/route_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LazyCatLifecycleBridge extends ConsumerStatefulWidget {
  const LazyCatLifecycleBridge({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LazyCatLifecycleBridge> createState() =>
      _LazyCatLifecycleBridgeState();
}

class _LazyCatLifecycleBridgeState
    extends ConsumerState<LazyCatLifecycleBridge> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(appVisibleProvider, (prev, visible) {
      if (prev == false && visible) {
        unawaited(
          ref.read(lazyCatActionProvider.notifier).dispatchNetworkChanged(),
        );
      }
    });
    ref.listenManual(coreStatusProvider, (prev, next) {
      if (next == CoreStatus.connected && prev != CoreStatus.connected) {
        if (ref.read(lazyCatSettingProvider).enable) {
          unawaited(ref.read(lazyCatActionProvider.notifier).syncToCore());
        }
      }
    }, fireImmediately: true);
    ref.listenManual(lazyCatSettingProvider.select((s) => s.enable), (
      prev,
      next,
    ) {
      if (prev != next) {
        unawaited(ref.read(lazyCatActionProvider.notifier).syncFromSetting());
      }
    });
    if (ref.read(lazyCatSettingProvider).enable) {
      unawaited(ref.read(lazyCatActionProvider.notifier).syncFromSetting());
    }
    ref.listenManual(lazyCatPatchArgProvider, (prev, next) {
      if (prev != next) {
        unawaited(ref.read(lazyCatActionProvider.notifier).syncToCore());
      }
    });
    ref.listenManual(routeTrackerProvider.select((s) => s.hostEpoch), (
      prev,
      next,
    ) {
      if (prev != null && prev != next) {
        unawaited(
          ref.read(lazyCatActionProvider.notifier).dispatchNetworkChanged(),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
