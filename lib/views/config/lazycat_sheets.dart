import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'lazycat_tfa_sheet.dart';
import 'lazycat_update_sheet.dart';
import 'lazycat_upload_log_sheet.dart';

String lazyCatBoxDisplayName(LazyCatBoxInfo box) {
  if (box.boxName.isNotEmpty) {
    return box.boxName;
  }
  return box.identityKey;
}

(String, RecordTone) lazyCatBoxStatusPresentation(
  LazyCatBoxStatus status,
  LazyCatL10n lc,
) {
  return switch (status) {
    LazyCatBoxStatus.ready => (lc.boxOnline, RecordTone.success),
    LazyCatBoxStatus.connecting ||
    LazyCatBoxStatus.enabled => (lc.boxConnecting, RecordTone.warning),
    LazyCatBoxStatus.disabled => (lc.boxDisabled, RecordTone.neutral),
    LazyCatBoxStatus.failed => (lc.boxFailed, RecordTone.error),
    LazyCatBoxStatus.unknown => (lc.boxDisabled, RecordTone.neutral),
  };
}

class LazyCatBoxActionSheet extends ConsumerWidget {
  const LazyCatBoxActionSheet({required this.boxKey, super.key});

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
    final lc = LazyCatL10n.of(context);
    final name = lazyCatBoxDisplayName(box);
    final confirmed = await dialogs.showMessage(
      context: context,
      title: lc.logout,
      message: TextSpan(text: lc.logoutConfirm(name)),
      confirmText: lc.logout,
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
    final lc = LazyCatL10n.of(context);
    final name = lazyCatBoxDisplayName(box);
    final confirmed = await dialogs.showMessage(
      context: context,
      title: lc.deleteBox,
      message: TextSpan(text: lc.deleteConfirm(name)),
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

  Widget _buildActionsSection(
    BuildContext context,
    WidgetRef ref,
    LazyCatBoxInfo box,
    LazyCatL10n lc,
  ) {
    final id = box.boxId.isNotEmpty ? box.boxId : box.identityKey;
    final isDisabled = box.status == LazyCatBoxStatus.disabled;
    final updateState = ref.watch(
      lazyCatUpdateStatesProvider.select(
        (states) => box.boxId.isNotEmpty ? states[box.boxId] : null,
      ),
    );
    final hasUpdate = updateState?.hasUpdate ?? false;
    final updateBadge = (updateState?.update?.targetVersion.isNotEmpty ?? false)
        ? updateState!.update!.targetVersion
        : lc.updateAvailableBadge;
    return generateSection(
      last: true,
      items: [
        ListItem(
          leading: const GlyphIcon(AppGlyphs.autoCheckUpdate),
          title: Text(lc.systemUpdate),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: infoSectionContentGap,
            children: [
              if (hasUpdate)
                RecordLabel(label: updateBadge, tone: RecordTone.warning),
              const GlyphIcon(AppGlyphs.chevronForward),
            ],
          ),
          onTap: () => unawaited(
            showNestedSheet<void>(
              context,
              builder: (_) => LazyCatSystemUpdateSheet(box: box),
            ),
          ),
        ),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.logs),
          title: Text(lc.viewLogs),
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onTap: () => unawaited(
            showNestedSheet<void>(
              context,
              builder: (_) => LazyCatBoxLogsSheet(box: box),
            ),
          ),
        ),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.upload),
          title: Text(lc.uploadLogsShort),
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onTap: () => unawaited(
            showFormSheet<void>(
              context: context,
              builder: (_) => LazyCatUploadLogSheet(box: box),
            ),
          ),
        ),
        if (!box.isDefaultBox)
          ListItem(
            leading: const GlyphIcon(AppGlyphs.star),
            title: Text(lc.setDefault),
            onTap: () => unawaited(
              _runAction(
                context,
                () =>
                    ref.read(lazyCatActionProvider.notifier).setDefaultBox(id),
                closeAfter: true,
              ),
            ),
          ),
        ListItem(
          leading: GlyphIcon(
            isDisabled ? AppGlyphs.toggleOn : AppGlyphs.toggle,
          ),
          title: Text(isDisabled ? lc.enableBox : lc.disableBox),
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
          leading: GlyphIcon(AppGlyphs.power, color: context.colorScheme.error),
          title: Text(
            lc.logout,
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
            lc.deleteBox,
            style: AppTextStyle.body
                .of(context)
                .copyWith(color: context.colorScheme.error),
          ),
          onTap: () => unawaited(_confirmDelete(context, ref, box)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final lc = LazyCatL10n.of(context);
    final boxes = ref.watch(lazyCatRuntimeProvider.select((s) => s.boxes));
    final box = boxes.where((item) => item.identityKey == boxKey).firstOrNull;
    if (box == null) {
      return DetailSheet(
        title: lc.boxes,
        child: Center(child: Text(lc.noBoxes)),
      );
    }
    final name = lazyCatBoxDisplayName(box);
    final (statusLabel, _) = lazyCatBoxStatusPresentation(box.status, lc);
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
                  DetailRow.text(title: lc.username, value: box.loginUser),
                if (box.boxVirtualIp.isNotEmpty)
                  DetailRow.text(
                    title: l.address,
                    value: box.boxVirtualIp,
                    copyable: true,
                  ),
              ],
            ),
            _buildActionsSection(context, ref, box, lc),
          ],
        ),
      ),
    );
  }
}

class LazyCatBoxLogsSheet extends ConsumerStatefulWidget {
  const LazyCatBoxLogsSheet({required this.box, super.key});

  final LazyCatBoxInfo box;

  @override
  ConsumerState<LazyCatBoxLogsSheet> createState() =>
      _LazyCatBoxLogsSheetState();
}

class _LazyCatBoxLogsSheetState extends ConsumerState<LazyCatBoxLogsSheet> {
  String _logs = '';
  var _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final content = await ref
          .read(lazyCatActionProvider.notifier)
          .loadBoxLogs(widget.box);
      if (mounted) {
        setState(() {
          _logs = content;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _logs = compactError(error);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lc = LazyCatL10n.of(context);
    final hasLogs = !_loading && _logs.trim().isNotEmpty;
    return DetailSheet(
      title: lc.boxLogs,
      menu: AppBarActionButton(
        data: IconButtonData(
          glyph: AppGlyphs.copy,
          tooltip: lc.copyLogs,
          onPressed: hasLogs ? () => unawaited(dialogs.copy(_logs)) : null,
        ),
      ),
      child: NullStatusSwitcher(
        isLoading: _loading,
        child: !hasLogs
            ? Builder(
                builder: (context) => SectionsView(
                  bottom: context.listInsets.margin,
                  children: [
                    generateSection(
                      last: true,
                      items: [
                        ListItem(title: Text(lc.noLogs)),
                        ListItem(
                          leading: const GlyphIcon(AppGlyphs.upload),
                          title: Text(lc.uploadLogsShort),
                          trailing: const GlyphIcon(AppGlyphs.chevronForward),
                          onTap: () => unawaited(
                            showFormSheet<void>(
                              context: context,
                              builder: (_) =>
                                  LazyCatUploadLogSheet(box: widget.box),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            : Builder(
                builder: (context) => SectionsView(
                  bottom: context.listInsets.margin,
                  children: [
                    generateSection(
                      items: [
                        ListItem(
                          leading: const GlyphIcon(AppGlyphs.copy),
                          title: Text(lc.copyLogs),
                          onTap: () => unawaited(dialogs.copy(_logs)),
                        ),
                        ListItem(
                          leading: const GlyphIcon(AppGlyphs.upload),
                          title: Text(lc.uploadLogsShort),
                          trailing: const GlyphIcon(AppGlyphs.chevronForward),
                          onTap: () => unawaited(
                            showFormSheet<void>(
                              context: context,
                              builder: (_) =>
                                  LazyCatUploadLogSheet(box: widget.box),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.listInsets.margin,
                      ),
                      child: Card(
                        shape: AppShape.all(AppCorner.lg),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: SelectableText(
                            _logs,
                            style: AppTextStyle.footnote
                                .of(context)
                                .toJetBrainsMono,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class LazyCatLoginSheet extends ConsumerStatefulWidget {
  const LazyCatLoginSheet({super.key});

  @override
  ConsumerState<LazyCatLoginSheet> createState() => _LazyCatLoginSheetState();
}

class _LazyCatLoginSheetState extends ConsumerState<LazyCatLoginSheet> {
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

  String? _validate(BuildContext context) {
    final l = context.appLocalizations;
    final lc = LazyCatL10n.of(context);
    if (_boxController.text.trim().isEmpty) {
      return l.emptyTip(lc.boxNameOrId);
    }
    if (_userController.text.trim().isEmpty) {
      return l.emptyTip(lc.username);
    }
    if (_passwordController.text.isEmpty) {
      return l.emptyTip(lc.password);
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final lc = LazyCatL10n.of(context);
    final validationError = _validate(context);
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
      final result = await action.login(
        boxNameOrId: boxNameOrId,
        userName: userName,
        password: password,
      );
      if (!mounted) {
        return;
      }
      if (result.needsTfaFlow) {
        setState(() => _submitting = false);
        final tfaResult = await showFormSheet<LazyCatBoxInfo>(
          context: context,
          builder: (_) => LazyCatTfaSheet(
            boxNameOrId: boxNameOrId,
            boxId: result.boxId.isNotEmpty ? result.boxId : boxNameOrId,
            userName: userName,
            password: password,
            initialNoTrustedDevice: result.isNoTrustedDeviceOnline,
          ),
        );
        if (tfaResult != null && mounted) {
          Navigator.of(context).pop(tfaResult);
        }
        return;
      }
      if (result.status == LazyCatBoxStatus.failed) {
        final mapped = lazyCatFailedStatusMessage(
          result.parsedFailedStatus,
          lc,
        );
        setState(() {
          _error =
              mapped ??
              (result.statusReason.isNotEmpty
                  ? result.statusReason
                  : lc.loginFailed);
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
    final lc = LazyCatL10n.of(context);
    return FormPage(
      title: lc.login,
      saveLabel: lc.login,
      saving: _submitting,
      error: _error,
      onSave: () => unawaited(_submit()),
      children: [
        generateSection(
          last: true,
          items: [
            FormRow(
              title: lc.boxNameOrId,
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
              title: lc.username,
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
              title: lc.password,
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
