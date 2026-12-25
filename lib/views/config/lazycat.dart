import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LazyCatEntry extends StatelessWidget {
  const LazyCatEntry({super.key});

  @override
  Widget build(BuildContext context) {
    return ListItem.open(
      title: Text(context.appLocalizations.lazyCat),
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
      builder: (_) => const _LazyCatLoginSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final snapshot = ref.watch(lazyCatRuntimeProvider);
    final isRunning = snapshot.phase == LazyCatRuntimePhase.running;
    return Scaffold(
      title: l.lazyCatSettings,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: l.lazyCatRefresh,
          isLoading: _refreshing,
          onPressed: isRunning && !_refreshing
              ? () => unawaited(_handleRefresh())
              : null,
        ),
        IconButtonData(
          glyph: AppGlyphs.add,
          tooltip: l.lazyCatAddBox,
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
          if (isRunning) _BoxesSection(onAddBox: _handleAddBox),
          const _DomainsSection(),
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

  String _phaseLabel(LazyCatRuntimePhase phase, AppLocalizations l) {
    return switch (phase) {
      LazyCatRuntimePhase.stopped => l.lazyCatStatusStopped,
      LazyCatRuntimePhase.starting => l.lazyCatStatusStarting,
      LazyCatRuntimePhase.running => l.lazyCatStatusRunning,
      LazyCatRuntimePhase.reconnecting => l.lazyCatStatusReconnecting,
      LazyCatRuntimePhase.error => l.lazyCatStatusError,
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

  String? _statusDetail(LazyCatRuntimeSnapshot snapshot, AppLocalizations l) {
    final error = snapshot.lastError?.trim() ?? '';
    if (!snapshot.available &&
        (snapshot.phase == LazyCatRuntimePhase.error || error.isNotEmpty)) {
      return l.lazyCatUnavailable;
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
    final snapshot = ref.watch(lazyCatRuntimeProvider);
    final tun = (isAndroid ?? system.isAndroid)
        ? ref.watch(vpnSettingProvider.select((s) => s.enable))
        : ref.watch(patchClashConfigProvider.select((s) => s.tun.enable));
    final detail = _statusDetail(snapshot, l);
    final bridgeState = snapshot.state;
    final proxyAddr = bridgeState?.proxyAddr.trim() ?? '';
    final peerId = bridgeState?.peerId.trim() ?? '';
    return generateSection(
      footer: tun ? null : l.lazyCatTunOffNote,
      items: [
        ConfigToggleItem(
          leading: const GlyphIcon(AppGlyphs.resourceBox),
          title: (l) => l.enableLazyCat,
          selector: lazyCatSettingProvider.select((s) => s.enable),
          onChanged: (ref, value) {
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
        if (externalClient != LazyCatExternalClientSource.none)
          ListItem(
            leading: GlyphIcon(
              AppGlyphs.info,
              color: context.colorScheme.warning,
            ),
            title: Text(
              l.lazyCatExternalClientTitle,
              style: AppTextStyle.body
                  .of(context)
                  .copyWith(color: context.colorScheme.warning),
            ),
            subtitle: Text(l.lazyCatExternalClientNote),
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
            _phaseLabel(snapshot.phase, l),
            style: context.listValueStyle.copyWith(
              color: _phaseColor(snapshot.phase, context),
            ),
          ),
        ),
        if (snapshot.phase == LazyCatRuntimePhase.running &&
            proxyAddr.isNotEmpty)
          _copyRow(l.lazyCatProxyAddress, proxyAddr, context),
        if (snapshot.phase == LazyCatRuntimePhase.running && peerId.isNotEmpty)
          _copyRow(l.lazyCatPeerId, peerId, context),
      ],
    );
  }
}

class _BoxesSection extends ConsumerWidget {
  const _BoxesSection({required this.onAddBox});

  final Future<void> Function() onAddBox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final boxes = ref.watch(lazyCatRuntimeProvider.select((s) => s.boxes));
    return generateSection(
      title: l.lazyCatBoxes,
      items: [
        if (boxes.isEmpty)
          ListItem(title: Text(l.lazyCatNoBoxes))
        else
          for (final box in boxes)
            _BoxItem(box: box, key: ValueKey(box.identityKey)),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.add),
          title: Text(l.lazyCatAddBox),
          onTap: () => unawaited(onAddBox()),
        ),
      ],
    );
  }
}

String _boxDisplayName(LazyCatBoxInfo box) {
  if (box.boxName.isNotEmpty) {
    return box.boxName;
  }
  return box.identityKey;
}

(String, RecordTone) _boxStatusPresentation(
  LazyCatBoxStatus status,
  AppLocalizations l,
) {
  return switch (status) {
    LazyCatBoxStatus.ready => (l.lazyCatBoxOnline, RecordTone.success),
    LazyCatBoxStatus.connecting ||
    LazyCatBoxStatus.enabled => (l.lazyCatBoxConnecting, RecordTone.warning),
    LazyCatBoxStatus.disabled => (l.lazyCatBoxDisabled, RecordTone.neutral),
    LazyCatBoxStatus.failed => (l.lazyCatBoxFailed, RecordTone.error),
    LazyCatBoxStatus.unknown => (l.lazyCatBoxDisabled, RecordTone.neutral),
  };
}

class _BoxItem extends StatelessWidget {
  const _BoxItem({required this.box, super.key});

  final LazyCatBoxInfo box;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final (statusLabel, tone) = _boxStatusPresentation(box.status, l);
    final subtitleParts = <String>[
      if (box.boxDomain.isNotEmpty) box.boxDomain,
      if (box.loginUser.isNotEmpty) box.loginUser,
      if (box.statusReason.isNotEmpty) box.statusReason,
    ];
    return ListItem(
      leading: const GlyphIcon(AppGlyphs.computer),
      title: Row(
        spacing: infoSectionContentGap,
        children: [
          Flexible(child: TooltipLabel(_boxDisplayName(box), maxLines: 1)),
          if (box.isDefaultBox)
            RecordLabel(label: l.lazyCatDefaultBox, tone: RecordTone.success),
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
          builder: (_) => _BoxActionSheet(boxKey: box.identityKey),
        ),
      ),
    );
  }
}

class _BoxActionSheet extends ConsumerWidget {
  const _BoxActionSheet({required this.boxKey});

  final String boxKey;

  Future<void> _runAction(
    BuildContext context,
    Future<void> Function() action, {
    bool closeAfter = false,
  }) async {
    var succeeded = false;
    await globalState.safeRun(() async {
      await action();
      succeeded = true;
    }, silence: false);
    if (succeeded && closeAfter && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmLogout(
    BuildContext context,
    WidgetRef ref,
    LazyCatBoxInfo box,
  ) async {
    final l = context.appLocalizations;
    final name = _boxDisplayName(box);
    final confirmed = await dialogs.showMessage(
      context: context,
      title: l.lazyCatLogout,
      message: TextSpan(text: l.lazyCatLogoutConfirm(name)),
      confirmText: l.lazyCatLogout,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final target = box.boxName.isNotEmpty ? box.boxName : box.identityKey;
    await _runAction(
      context,
      () => ref.read(lazyCatActionProvider.notifier).logoutBox(target),
      closeAfter: true,
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    LazyCatBoxInfo box,
  ) async {
    final l = context.appLocalizations;
    final name = _boxDisplayName(box);
    final confirmed = await dialogs.showMessage(
      context: context,
      title: l.lazyCatDeleteBox,
      message: TextSpan(text: l.lazyCatDeleteConfirm(name)),
      confirmText: l.delete,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final id = box.boxId.isNotEmpty ? box.boxId : box.identityKey;
    await _runAction(
      context,
      () => ref.read(lazyCatActionProvider.notifier).deleteBox(id),
      closeAfter: true,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final boxes = ref.watch(lazyCatRuntimeProvider.select((s) => s.boxes));
    final box = boxes.where((item) => item.identityKey == boxKey).firstOrNull;
    if (box == null) {
      return DetailSheet(
        title: l.lazyCatBoxes,
        child: Center(child: Text(l.lazyCatNoBoxes)),
      );
    }
    final name = _boxDisplayName(box);
    final id = box.boxId.isNotEmpty ? box.boxId : box.identityKey;
    final (statusLabel, _) = _boxStatusPresentation(box.status, l);
    final isDisabled = box.status == LazyCatBoxStatus.disabled;
    return DetailSheet(
      title: name,
      child: Builder(
        builder: (context) => SectionsView(
          children: [
            generateSection(
              items: [
                DetailRow.text(title: l.status, value: statusLabel),
                if (box.boxDomain.isNotEmpty)
                  DetailRow.text(
                    title: l.domain,
                    value: box.boxDomain,
                    copyable: true,
                  ),
                if (box.loginUser.isNotEmpty)
                  DetailRow.text(
                    title: l.lazyCatUsername,
                    value: box.loginUser,
                  ),
                if (box.boxVirtualIp.isNotEmpty)
                  DetailRow.text(
                    title: l.address,
                    value: box.boxVirtualIp,
                    copyable: true,
                  ),
                if (box.statusReason.isNotEmpty)
                  DetailRow.stacked(
                    title: l.errorDetails,
                    value: box.statusReason,
                  ),
              ],
            ),
            generateSection(
              last: true,
              items: [
                if (!box.isDefaultBox)
                  ListItem(
                    leading: const GlyphIcon(AppGlyphs.star),
                    title: Text(l.lazyCatSetDefault),
                    onTap: () => unawaited(
                      _runAction(
                        context,
                        () => ref
                            .read(lazyCatActionProvider.notifier)
                            .setDefaultBox(id),
                        closeAfter: true,
                      ),
                    ),
                  ),
                ListItem(
                  leading: GlyphIcon(
                    isDisabled ? AppGlyphs.toggleOn : AppGlyphs.toggle,
                  ),
                  title: Text(
                    isDisabled ? l.lazyCatEnableBox : l.lazyCatDisableBox,
                  ),
                  onTap: () => unawaited(
                    _runAction(
                      context,
                      () => ref
                          .read(lazyCatActionProvider.notifier)
                          .setBoxEnabled(id, isDisabled),
                      closeAfter: true,
                    ),
                  ),
                ),
                ListItem(
                  leading: GlyphIcon(
                    AppGlyphs.power,
                    color: context.colorScheme.error,
                  ),
                  title: Text(
                    l.lazyCatLogout,
                    style: AppTextStyle.body
                        .of(context)
                        .copyWith(color: context.colorScheme.error),
                  ),
                  onTap: () => unawaited(_confirmLogout(context, ref, box)),
                ),
                ListItem(
                  leading: GlyphIcon(
                    AppGlyphs.delete,
                    color: context.colorScheme.error,
                  ),
                  title: Text(
                    l.lazyCatDeleteBox,
                    style: AppTextStyle.body
                        .of(context)
                        .copyWith(color: context.colorScheme.error),
                  ),
                  onTap: () => unawaited(_confirmDelete(context, ref, box)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LazyCatLoginSheet extends ConsumerStatefulWidget {
  const _LazyCatLoginSheet();

  @override
  ConsumerState<_LazyCatLoginSheet> createState() => _LazyCatLoginSheetState();
}

class _LazyCatLoginSheetState extends ConsumerState<_LazyCatLoginSheet> {
  final _boxController = TextEditingController();
  final _userController = TextEditingController();
  final _passwordController = TextEditingController();

  var _submitting = false;
  String? _error;

  @override
  void dispose() {
    _boxController.dispose();
    _userController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validate(AppLocalizations l) {
    if (_boxController.text.trim().isEmpty) {
      return l.emptyTip(l.lazyCatBoxNameOrId);
    }
    if (_userController.text.trim().isEmpty) {
      return l.emptyTip(l.lazyCatUsername);
    }
    if (_passwordController.text.isEmpty) {
      return l.emptyTip(l.lazyCatPassword);
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final l = context.appLocalizations;
    final validationError = _validate(l);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final boxNameOrId = _boxController.text.trim();
    final userName = _userController.text.trim();
    final password = _passwordController.text;
    final action = ref.read(lazyCatActionProvider.notifier);

    try {
      var result = await action.login(
        boxNameOrId: boxNameOrId,
        userName: userName,
        password: password,
      );
      if (isLazyCatTfaRequiredStatus(result.failedStatus)) {
        if (!mounted) {
          return;
        }
        setState(() => _submitting = false);
        final code = await dialogs.showCommonDialog<String>(
          context: context,
          child: InputDialog(
            title: l.lazyCatTfaTitle,
            value: '',
            labelText: l.lazyCatTfaCode,
            hintText: l.lazyCatTfaHint,
            validator: (value) => value == null || value.trim().isEmpty
                ? l.emptyTip(l.lazyCatTfaCode)
                : null,
          ),
        );
        if (code == null || code.trim().isEmpty || !mounted) {
          return;
        }
        setState(() => _submitting = true);
        result = await action.login(
          boxNameOrId: boxNameOrId,
          userName: userName,
          password: password,
          tfaCode: code.trim(),
        );
      }
      if (!mounted) {
        return;
      }
      if (result.status == LazyCatBoxStatus.failed ||
          isLazyCatTfaRequiredStatus(result.failedStatus)) {
        setState(() {
          _error = result.statusReason.isNotEmpty
              ? result.statusReason
              : l.lazyCatLoginFailed;
        });
        return;
      }
      Navigator.of(context).pop(result);
    } catch (error) {
      if (mounted) {
        setState(() => _error = compactError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return FormPage(
      title: l.lazyCatLogin,
      saveLabel: l.lazyCatLogin,
      saving: _submitting,
      error: _error,
      onSave: () => unawaited(_submit()),
      children: [
        generateSection(
          last: true,
          items: [
            FormRow(
              title: l.lazyCatBoxNameOrId,
              trailing: FormRowTextField(
                controller: _boxController,
                hintText: l.required,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_error != null) {
                    setState(() => _error = null);
                  }
                },
              ),
            ),
            FormRow(
              title: l.lazyCatUsername,
              trailing: FormRowTextField(
                controller: _userController,
                hintText: l.required,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_error != null) {
                    setState(() => _error = null);
                  }
                },
              ),
            ),
            FormRow(
              title: l.lazyCatPassword,
              trailing: FormRowSecretTextField(
                controller: _passwordController,
                hintText: l.required,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_error != null) {
                    setState(() => _error = null);
                  }
                },
                onFieldSubmitted: (_) => unawaited(_submit()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DomainsSection extends ConsumerWidget {
  const _DomainsSection();

  List<String> _parseCustomDomains(String input) {
    final seen = <String>{};
    final result = <String>[];
    for (final part in input.split(RegExp(r'[\n,，;；]+'))) {
      final trimmed = part.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed.toLowerCase())) {
        result.add(trimmed);
      }
    }
    return result;
  }

  Future<void> _editCustomDomains(
    BuildContext context,
    WidgetRef ref,
    List<String> current,
  ) async {
    final l = context.appLocalizations;
    final result = await dialogs.showCommonDialog<String>(
      context: context,
      child: InputDialog(
        title: l.lazyCatCustomDomains,
        value: current.join('\n'),
        hintText: l.lazyCatCustomDomainsHint,
        keyboardType: TextInputType.multiline,
      ),
    );
    if (result == null || !context.mounted) {
      return;
    }
    final parsed = _parseCustomDomains(result);
    await globalState.safeRun(
      () => ref.read(lazyCatActionProvider.notifier).setCustomDomains(parsed),
      silence: false,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final snapshot = ref.watch(lazyCatRuntimeProvider);
    final customDomains = ref.watch(
      lazyCatSettingProvider.select((s) => s.customDomains),
    );
    final effectiveDomains = collectLazyCatDomains(
      snapshot.boxes,
      extraDomains: [...snapshot.domains, ...customDomains],
    );
    return generateSection(
      title: l.lazyCatDomains,
      last: true,
      items: [
        ListItem(
          leading: const GlyphIcon(AppGlyphs.edit),
          title: Text(l.lazyCatCustomDomains),
          subtitle: Text(
            customDomains.isEmpty ? l.none : customDomains.join(', '),
          ),
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onTap: () =>
              unawaited(_editCustomDomains(context, ref, customDomains)),
        ),
        for (final domain in effectiveDomains)
          ListItem(
            title: TooltipLabel(domain, maxLines: 1),
            trailing: const GlyphIcon(AppGlyphs.copy, size: listBadgeGlyphSize),
            onTap: () => unawaited(dialogs.copy(domain)),
          ),
      ],
    );
  }
}
