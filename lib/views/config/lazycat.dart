import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'lazycat_messages_sheet.dart';
import 'lazycat_sheets.dart';
import 'lazycat_upload_log_sheet.dart';

class LazyCatEntry extends StatelessWidget {
  const LazyCatEntry({super.key});

  @override
  Widget build(BuildContext context) {
    return ListItem.open(
      title: Text(LazyCatL10n.of(context).title),
      leading: const GlyphIcon(AppGlyphs.resourceBox),
      widget: const LazyCatView(),
    );
  }
}

class LazyCatView extends ConsumerStatefulWidget {
  const LazyCatView({super.key, this.isAndroid, this.externalDetector});

  final bool? isAndroid;
  final LazyCatExternalDetector? externalDetector;

  @override
  ConsumerState<LazyCatView> createState() => _LazyCatViewState();
}

class _LazyCatViewState extends ConsumerState<LazyCatView> {
  var _refreshing = false;
  var _externalClient = LazyCatExternalClientSource.none;

  LazyCatExternalDetector get _detector =>
      widget.externalDetector ?? const LazyCatExternalDetector();

  @override
  void initState() {
    super.initState();
    unawaited(_probeExternalClient());
  }

  Future<void> _probeExternalClient() async {
    final ownProxyAddr = ref.read(lazyCatRuntimeProvider).state?.proxyAddr;
    final detected = await _detector.detect(
      isAndroid: widget.isAndroid ?? system.isAndroid,
      ownProxyAddr: ownProxyAddr,
    );
    if (mounted && detected != _externalClient) {
      setState(() => _externalClient = detected);
    }
  }

  Future<void> _handleRefresh() async {
    if (_refreshing) {
      return;
    }
    setState(() => _refreshing = true);
    try {
      await _probeExternalClient();
      await globalState.safeRun(
        () => ref.read(lazyCatActionProvider.notifier).refreshBoxes(),
        silence: false,
      );
    } finally {
      if (mounted) {
        setState(() => _refreshing = false);
      }
    }
  }

  Future<void> _handleAddBox() async {
    await showFormSheet<LazyCatBoxInfo>(
      context: context,
      builder: (_) => const LazyCatLoginSheet(),
    );
  }

  Future<void> _handleOpenMessages() async {
    await showNestedSheet<void>(
      context,
      builder: (_) => const LazyCatMessagesSheet(),
    );
  }

  Future<void> _handleUploadLogs() async {
    await showFormSheet<void>(
      context: context,
      builder: (_) => const LazyCatUploadLogSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lc = LazyCatL10n.of(context);
    final snapshot = ref.watch(lazyCatRuntimeProvider);
    final isRunning = snapshot.phase == LazyCatRuntimePhase.running;
    return Scaffold(
      title: lc.settings,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: lc.refresh,
          isLoading: _refreshing,
          onPressed: isRunning && !_refreshing
              ? () => unawaited(_handleRefresh())
              : null,
        ),
        IconButtonData(
          glyph: AppGlyphs.add,
          tooltip: lc.addBox,
          onPressed: isRunning ? () => unawaited(_handleAddBox()) : null,
        ),
      ],
      body: SectionsView(
        bottom: context.listInsets.margin,
        children: [
          _StatusSection(
            isAndroid: widget.isAndroid,
            externalClient: _externalClient,
            onToggleComplete: _probeExternalClient,
          ),
          if (isRunning && snapshot.activeTfaPrompts.isNotEmpty)
            _ActiveTfaSection(prompts: snapshot.activeTfaPrompts),
          if (isRunning)
            _QuickActionsSection(
              onOpenMessages: _handleOpenMessages,
              onUploadLogs: _handleUploadLogs,
            ),
          if (isRunning) _BoxesSection(onAddBox: _handleAddBox),
          const _TargetsSection(),
        ],
      ),
    );
  }
}

class _StatusSection extends ConsumerWidget {
  const _StatusSection({
    this.isAndroid,
    this.externalClient = LazyCatExternalClientSource.none,
    this.onToggleComplete,
  });

  final bool? isAndroid;
  final LazyCatExternalClientSource externalClient;
  final Future<void> Function()? onToggleComplete;

  String _phaseLabel(LazyCatRuntimePhase phase, LazyCatL10n lc) {
    return switch (phase) {
      LazyCatRuntimePhase.stopped => lc.statusStopped,
      LazyCatRuntimePhase.starting => lc.statusStarting,
      LazyCatRuntimePhase.running => lc.statusRunning,
      LazyCatRuntimePhase.reconnecting => lc.statusReconnecting,
      LazyCatRuntimePhase.error => lc.statusError,
    };
  }

  Color? _phaseColor(LazyCatRuntimePhase phase, BuildContext context) {
    return switch (phase) {
      LazyCatRuntimePhase.running => context.colorScheme.success,
      LazyCatRuntimePhase.starting ||
      LazyCatRuntimePhase.reconnecting => context.colorScheme.warning,
      LazyCatRuntimePhase.error => context.colorScheme.error,
      LazyCatRuntimePhase.stopped => null,
    };
  }

  String? _statusDetail(LazyCatRuntimeSnapshot snapshot, LazyCatL10n lc) {
    final error = snapshot.lastError?.trim() ?? '';
    if (!snapshot.available &&
        (snapshot.phase == LazyCatRuntimePhase.error || error.isNotEmpty)) {
      return lc.unavailable;
    }
    if (error.isNotEmpty) {
      return error;
    }
    return null;
  }

  Widget _copyRow(String title, String value, BuildContext context) {
    return ListItem(
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: infoSectionContentGap,
        children: [
          Flexible(
            child: TooltipLabel(
              value,
              style: context.listValueStyle.toTabular,
              maxLines: 1,
            ),
          ),
          const GlyphIcon(AppGlyphs.copy, size: listBadgeGlyphSize),
        ],
      ),
      onTap: () => unawaited(dialogs.copy(value)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final lc = LazyCatL10n.of(context);
    final snapshot = ref.watch(lazyCatRuntimeProvider);
    final setting = ref.watch(lazyCatSettingProvider);
    final enabled = setting.enable;
    final inboundForward = setting.inboundForward;
    final android = isAndroid ?? system.isAndroid;
    final tun = android
        ? ref.watch(vpnSettingProvider.select((s) => s.enable))
        : ref.watch(patchClashConfigProvider.select((s) => s.tun.enable));
    final detail = _statusDetail(snapshot, lc);
    final bridgeState = snapshot.state;
    final proxyAddr = bridgeState?.proxyAddr.trim() ?? '';
    final deviceDomain = bridgeState?.deviceDomain.trim() ?? '';
    final peerId = bridgeState?.peerId.trim() ?? '';
    return generateSection(
      footer: tun ? null : lc.tunOffNote,
      items: [
        ListItem.toggle(
          leading: const GlyphIcon(AppGlyphs.resourceBox),
          title: Text(lc.enable),
          value: enabled,
          onChanged: (value) {
            unawaited(
              globalState.safeRun(() async {
                await ref
                    .read(lazyCatActionProvider.notifier)
                    .setEnabled(value);
                if (onToggleComplete != null) {
                  await onToggleComplete!();
                }
              }, silence: false),
            );
          },
        ),
        if (!android)
          ListItem.toggle(
            leading: const GlyphIcon(AppGlyphs.devices),
            title: Text(lc.inboundForward),
            subtitle: Text(lc.inboundForwardNote),
            value: inboundForward,
            onChanged: (value) {
              unawaited(
                globalState.safeRun(
                  () => ref
                      .read(lazyCatActionProvider.notifier)
                      .setInboundForward(value),
                  silence: false,
                ),
              );
            },
          ),
        if (externalClient != LazyCatExternalClientSource.none)
          ListItem(
            leading: GlyphIcon(
              AppGlyphs.info,
              color: context.colorScheme.warning,
            ),
            title: Text(
              lc.externalClientTitle,
              style: AppTextStyle.body
                  .of(context)
                  .copyWith(color: context.colorScheme.warning),
            ),
            subtitle: Text(lc.externalClientNote),
          ),
        ListItem(
          title: Text(l.status),
          subtitle: detail == null
              ? null
              : Text(
                  detail,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: context.colorScheme.error),
                ),
          trailing: Text(
            _phaseLabel(snapshot.phase, lc),
            style: context.listValueStyle.copyWith(
              color: _phaseColor(snapshot.phase, context),
            ),
          ),
        ),
        if (snapshot.phase == LazyCatRuntimePhase.running &&
            proxyAddr.isNotEmpty)
          _copyRow(lc.proxyAddress, proxyAddr, context),
        if (snapshot.phase == LazyCatRuntimePhase.running &&
            deviceDomain.isNotEmpty)
          _copyRow(lc.deviceDomain, deviceDomain, context),
        if (snapshot.phase == LazyCatRuntimePhase.running && peerId.isNotEmpty)
          _copyRow(lc.peerId, peerId, context),
      ],
    );
  }
}

class _ActiveTfaSection extends ConsumerWidget {
  const _ActiveTfaSection({required this.prompts});

  final List<LazyCatIncomingTfaPrompt> prompts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lc = LazyCatL10n.of(context);
    return generateSection(
      title: lc.tfaActiveCodesTitle,
      items: [
        for (final prompt in prompts)
          ListItem(
            key: ValueKey('tfa-${prompt.dialogId}'),
            leading: const GlyphIcon(AppGlyphs.key),
            title: Text(
              formatLazyCatTfaCode(prompt.tfaCode),
              style: AppTextStyle.headline
                  .of(context, emphasized: true)
                  .toTabular,
            ),
            subtitle: prompt.boxName.isNotEmpty
                ? Text('${prompt.boxName} · ${lc.tfaTapToCopy}')
                : Text(lc.tfaTapToCopy),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: infoSectionContentGap,
              children: [
                const GlyphIcon(AppGlyphs.copy, size: listBadgeGlyphSize),
                IconButton(
                  tooltip: lc.dismiss,
                  onPressed: () {
                    ref
                        .read(lazyCatActionProvider.notifier)
                        .dismissTfaPrompt(prompt.dialogId);
                  },
                  icon: const GlyphIcon(
                    AppGlyphs.close,
                    size: listBadgeGlyphSize,
                  ),
                ),
              ],
            ),
            onTap: () => unawaited(dialogs.copy(prompt.tfaCode)),
          ),
      ],
    );
  }
}

class _QuickActionsSection extends ConsumerWidget {
  const _QuickActionsSection({
    required this.onOpenMessages,
    required this.onUploadLogs,
  });

  final Future<void> Function() onOpenMessages;
  final Future<void> Function() onUploadLogs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lc = LazyCatL10n.of(context);
    final unread = ref.watch(lazyCatUnreadCountProvider);
    return generateSection(
      items: [
        ListItem(
          leading: const GlyphIcon(AppGlyphs.send),
          title: Text(lc.messagesCenter),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: infoSectionContentGap,
            children: [
              if (unread > 0)
                RecordLabel(
                  label: lc.unreadCount(unread),
                  tone: RecordTone.error,
                ),
              const GlyphIcon(AppGlyphs.chevronForward),
            ],
          ),
          onTap: () => unawaited(onOpenMessages()),
        ),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.upload),
          title: Text(lc.uploadLogs),
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onTap: () => unawaited(onUploadLogs()),
        ),
      ],
    );
  }
}

class _BoxesSection extends ConsumerWidget {
  const _BoxesSection({required this.onAddBox});

  final Future<void> Function() onAddBox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lc = LazyCatL10n.of(context);
    final boxes = ref.watch(lazyCatRuntimeProvider.select((s) => s.boxes));
    return generateSection(
      title: lc.boxes,
      items: [
        if (boxes.isEmpty)
          ListItem(title: Text(lc.noBoxes))
        else
          for (final box in boxes)
            _BoxItem(box: box, key: ValueKey(box.identityKey)),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.add),
          title: Text(lc.addBox),
          onTap: () => unawaited(onAddBox()),
        ),
      ],
    );
  }
}

class _BoxItem extends ConsumerWidget {
  const _BoxItem({required this.box, super.key});

  final LazyCatBoxInfo box;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lc = LazyCatL10n.of(context);
    final hasUpdate = ref.watch(
      lazyCatUpdateStatesProvider.select(
        (states) =>
            box.boxId.isNotEmpty && (states[box.boxId]?.hasUpdate ?? false),
      ),
    );
    final (statusLabel, tone) = lazyCatBoxStatusPresentation(box.status, lc);
    final subtitleParts = <String>[
      if (box.boxDomain.isNotEmpty) box.boxDomain,
      if (box.loginUser.isNotEmpty) box.loginUser,
    ];
    return ListItem(
      leading: const GlyphIcon(AppGlyphs.computer),
      title: Row(
        spacing: infoSectionContentGap,
        children: [
          Flexible(
            child: TooltipLabel(lazyCatBoxDisplayName(box), maxLines: 1),
          ),
          if (box.isDefaultBox)
            RecordLabel(label: lc.defaultBox, tone: RecordTone.success),
          if (hasUpdate)
            RecordLabel(
              label: lc.updateAvailableBadge,
              tone: RecordTone.warning,
            ),
        ],
      ),
      subtitle: subtitleParts.isEmpty ? null : Text(subtitleParts.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: infoSectionContentGap,
        children: [
          RecordLabel(label: statusLabel, tone: tone),
          const GlyphIcon(AppGlyphs.chevronForward),
        ],
      ),
      onTap: () => unawaited(
        showNestedSheet<void>(
          context,
          builder: (_) => LazyCatBoxActionSheet(boxKey: box.identityKey),
        ),
      ),
    );
  }
}

class _TargetsSection extends ConsumerWidget {
  const _TargetsSection();

  Future<void> _editCustomTargets(
    BuildContext context,
    WidgetRef ref,
    List<String> currentDomains,
    List<String> currentAddresses,
  ) async {
    final lc = LazyCatL10n.of(context);
    final current = [...currentDomains, ...currentAddresses];
    final result = await dialogs.showCommonDialog<String>(
      context: context,
      child: InputDialog(
        title: lc.customTargets,
        value: current.join('\n'),
        hintText: lc.customTargetsHint,
        keyboardType: TextInputType.multiline,
      ),
    );
    if (result == null || !context.mounted) {
      return;
    }
    final parsed = splitLazyCatTargets(result);
    await globalState.safeRun(
      () => ref
          .read(lazyCatActionProvider.notifier)
          .setCustomTargets(
            domains: parsed.domains,
            addresses: parsed.addresses,
          ),
      silence: false,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final lc = LazyCatL10n.of(context);
    final snapshot = ref.watch(lazyCatRuntimeProvider);
    final setting = ref.watch(lazyCatSettingProvider);
    final customAll = [...setting.customDomains, ...setting.customAddresses];
    final effectiveAddresses = collectLazyCatAddresses(
      snapshot.boxes,
      extraAddresses: setting.customAddresses,
    );
    final effectiveDomains = collectLazyCatDomains(
      snapshot.boxes,
      extraDomains: [...snapshot.domains, ...setting.customDomains],
    );
    final effectiveTargets = [...effectiveAddresses, ...effectiveDomains];
    return generateSection(
      title: lc.targets,
      last: true,
      items: [
        ListItem(
          leading: const GlyphIcon(AppGlyphs.edit),
          title: Text(lc.customTargets),
          subtitle: Text(customAll.isEmpty ? l.none : customAll.join(', ')),
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onTap: () => unawaited(
            _editCustomTargets(
              context,
              ref,
              setting.customDomains,
              setting.customAddresses,
            ),
          ),
        ),
        for (final target in effectiveTargets)
          ListItem(
            title: TooltipLabel(target, maxLines: 1),
            trailing: const GlyphIcon(AppGlyphs.copy, size: listBadgeGlyphSize),
            onTap: () => unawaited(dialogs.copy(target)),
          ),
      ],
    );
  }
}
