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

class _TfaDisplayItem {
  const _TfaDisplayItem({
    required this.code,
    required this.boxName,
    this.deviceDetail = '',
    this.dialogId,
  });

  final String code;
  final String boxName;
  final String deviceDetail;
  final int? dialogId;
}

class LazyCatMessagesSheet extends ConsumerStatefulWidget {
  const LazyCatMessagesSheet({super.key});

  @override
  ConsumerState<LazyCatMessagesSheet> createState() =>
      _LazyCatMessagesSheetState();
}

class _LazyCatMessagesSheetState extends ConsumerState<LazyCatMessagesSheet> {
  LazyCatMessagesSnapshot? _snapshot;
  var _loading = true;
  var _markingAll = false;
  var _initialized = false;
  final _busyMessageIds = <String>{};
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      unawaited(_load());
    }
  }

  String _acceptLanguage() {
    final locale = Localizations.maybeLocaleOf(context);
    if (locale == null) {
      return 'en';
    }
    final country = locale.countryCode;
    return country == null || country.isEmpty
        ? locale.languageCode
        : '${locale.languageCode}-$country';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snapshot = await ref
          .read(lazyCatActionProvider.notifier)
          .loadMessages(acceptLanguage: _acceptLanguage());
      if (mounted) {
        setState(() {
          _snapshot = snapshot;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = compactError(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _markAllRead() async {
    final snapshot = _snapshot;
    if (snapshot == null || _markingAll) {
      return;
    }
    final byBox = <String, List<int>>{};
    for (final msg in snapshot.messages) {
      if (msg.isUnread && msg.boxId.isNotEmpty) {
        byBox.putIfAbsent(msg.boxId, () => <int>[]).add(msg.id);
      }
    }
    if (byBox.isEmpty) {
      return;
    }
    setState(() => _markingAll = true);
    try {
      final action = ref.read(lazyCatActionProvider.notifier);
      for (final entry in byBox.entries) {
        await action.markAllMessagesRead(entry.key, entry.value);
      }
      if (mounted) {
        await _load();
      }
    } catch (error) {
      if (mounted) {
        dialogs.showBanner(compactError(error), level: BannerLevel.error);
      }
    } finally {
      if (mounted) {
        setState(() => _markingAll = false);
      }
    }
  }

  Future<void> _runMessageAction(
    LazyCatMessage msg,
    Future<void> Function() action,
  ) async {
    final key = '${msg.boxId}:${msg.id}';
    if (!_busyMessageIds.add(key)) {
      return;
    }
    setState(() {});
    try {
      await globalState.safeRun(action, silence: false);
      if (mounted) {
        await _load();
      }
    } finally {
      _busyMessageIds.remove(key);
      if (mounted) {
        setState(() {});
      }
    }
  }

  List<_TfaDisplayItem> _mergeTfaItems(
    List<LazyCatIncomingTfaPrompt> runtimePrompts,
    List<LazyCatTfaEntry> apiCodes,
  ) {
    final items = <_TfaDisplayItem>[];
    final indexByKey = <String, int>{};

    for (final entry in apiCodes) {
      final raw = entry.code.trim();
      if (raw.isEmpty) {
        continue;
      }
      final detail = <String>[
        if (entry.deviceName.isNotEmpty) entry.deviceName,
        if (entry.deviceOs.isNotEmpty) entry.deviceOs,
        if (entry.ip.isNotEmpty) entry.ip,
      ].join(' · ');
      final key = '${entry.boxName.trim()}|$raw';
      if (indexByKey.containsKey(key)) {
        continue;
      }
      indexByKey[key] = items.length;
      items.add(
        _TfaDisplayItem(
          code: raw,
          boxName: entry.boxName,
          deviceDetail: detail,
        ),
      );
    }

    for (final prompt in runtimePrompts) {
      final raw = prompt.tfaCode.trim();
      if (raw.isEmpty) {
        continue;
      }
      final exactKey = '${prompt.boxName.trim()}|$raw';
      final existingIndex =
          indexByKey[exactKey] ??
          items.indexWhere((item) => item.code == raw && item.dialogId == null);
      if (existingIndex >= 0) {
        final existing = items[existingIndex];
        items[existingIndex] = _TfaDisplayItem(
          code: existing.code,
          boxName: existing.boxName.isNotEmpty
              ? existing.boxName
              : prompt.boxName,
          deviceDetail: existing.deviceDetail,
          dialogId: prompt.dialogId,
        );
      } else {
        indexByKey[exactKey] = items.length;
        items.add(
          _TfaDisplayItem(
            code: raw,
            boxName: prompt.boxName,
            dialogId: prompt.dialogId,
          ),
        );
      }
    }
    return items;
  }

  String _formatTime(DateTime? time) {
    if (time == null) {
      return '';
    }
    final local = time.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildTfaItem(BuildContext context, _TfaDisplayItem item) {
    final lc = LazyCatL10n.of(context);
    final subtitleParts = <String>[
      if (item.boxName.isNotEmpty) item.boxName,
      if (item.deviceDetail.isNotEmpty) item.deviceDetail,
    ];
    return ListItem(
      leading: const GlyphIcon(AppGlyphs.key),
      title: Text(
        formatLazyCatTfaCode(item.code),
        style: AppTextStyle.headline.of(context, emphasized: true).toTabular,
      ),
      subtitle: subtitleParts.isEmpty ? null : Text(subtitleParts.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: infoSectionContentGap,
        children: [
          const GlyphIcon(AppGlyphs.copy, size: listBadgeGlyphSize),
          if (item.dialogId != null)
            IconButton(
              tooltip: lc.dismiss,
              onPressed: () {
                ref
                    .read(lazyCatActionProvider.notifier)
                    .dismissTfaPrompt(item.dialogId!);
              },
              icon: const GlyphIcon(AppGlyphs.close, size: listBadgeGlyphSize),
            ),
        ],
      ),
      onTap: () => unawaited(dialogs.copy(item.code)),
    );
  }

  Widget _buildMessageActions(
    LazyCatMessage msg,
    LazyCatMessagesSnapshot snapshot,
    LazyCatL10n lc,
    bool busy,
  ) {
    return Wrap(
      spacing: infoSectionContentGap,
      runSpacing: infoSectionContentGap,
      children: [
        if (msg.canApproveNoTrustDevice) ...[
          FilledButton(
            onPressed: busy
                ? null
                : () => unawaited(
                    _runMessageAction(
                      msg,
                      () => ref
                          .read(lazyCatActionProvider.notifier)
                          .handleNoTrustDevice(msg.boxId, msg.id, accept: true),
                    ),
                  ),
            child: Text(lc.approve),
          ),
          TonalButton(
            size: TonalButtonSize.section,
            label: lc.reject,
            onPressed: busy
                ? null
                : () => unawaited(
                    _runMessageAction(
                      msg,
                      () => ref
                          .read(lazyCatActionProvider.notifier)
                          .handleNoTrustDevice(
                            msg.boxId,
                            msg.id,
                            accept: false,
                          ),
                    ),
                  ),
          ),
        ] else if (snapshot.supportsMarkRead && msg.isUnread)
          TonalButton(
            size: TonalButtonSize.section,
            label: lc.markAsRead,
            onPressed: busy
                ? null
                : () => unawaited(
                    _runMessageAction(
                      msg,
                      () => ref
                          .read(lazyCatActionProvider.notifier)
                          .markMessageRead(msg.boxId, msg.id),
                    ),
                  ),
          ),
        if (snapshot.supportsDelete)
          TextButton(
            onPressed: busy
                ? null
                : () => unawaited(
                    _runMessageAction(
                      msg,
                      () => ref
                          .read(lazyCatActionProvider.notifier)
                          .deleteMessage(
                            msg.boxId,
                            msg.id,
                            wasUnread: msg.isUnread,
                          ),
                    ),
                  ),
            child: Text(lc.messageDelete),
          ),
      ],
    );
  }

  Widget _buildMessageCard(
    BuildContext context,
    LazyCatMessage msg,
    LazyCatMessagesSnapshot snapshot,
  ) {
    final lc = LazyCatL10n.of(context);
    final busy = _busyMessageIds.contains('${msg.boxId}:${msg.id}');
    final metaParts = <String>[
      if (msg.boxName.isNotEmpty) msg.boxName,
      if (msg.createTime != null) _formatTime(msg.createTime),
    ];
    final hasActions =
        msg.canApproveNoTrustDevice ||
        (snapshot.supportsMarkRead && msg.isUnread) ||
        snapshot.supportsDelete;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
      child: Card(
        shape: AppShape.all(AppCorner.lg),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: infoSectionContentGap,
            children: [
              Row(
                spacing: infoSectionContentGap,
                children: [
                  Expanded(
                    child: Text(
                      msg.title.isNotEmpty ? msg.title : lc.messagesCenter,
                      style: AppTextStyle.subheadline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                  ),
                  if (msg.isUnread)
                    RecordLabel(label: lc.unread, tone: RecordTone.warning),
                ],
              ),
              if (msg.content.isNotEmpty)
                Text(msg.content, style: AppTextStyle.body.of(context)),
              if (metaParts.isNotEmpty)
                Text(
                  metaParts.join(' · '),
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: context.colorScheme.onSurfaceVariant),
                ),
              if (hasActions) _buildMessageActions(msg, snapshot, lc, busy),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lc = LazyCatL10n.of(context);
    final runtimePrompts = ref.watch(
      lazyCatRuntimeProvider.select((s) => s.activeTfaPrompts),
    );
    final snapshot = _snapshot;
    final tfaItems = _mergeTfaItems(
      runtimePrompts,
      snapshot?.activeTfaCodes ?? const <LazyCatTfaEntry>[],
    );
    final hasUnread =
        snapshot != null &&
        snapshot.supportsMarkRead &&
        snapshot.messages.any((m) => m.isUnread);
    return Scaffold(
      title: lc.messagesCenter,
      iconActions: [
        if (hasUnread)
          IconButtonData(
            glyph: AppGlyphs.checkDouble,
            tooltip: lc.markAllRead,
            isLoading: _markingAll,
            onPressed: _markingAll ? null : () => unawaited(_markAllRead()),
          ),
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: lc.refresh,
          isLoading: _loading,
          onPressed: _loading ? null : () => unawaited(_load()),
        ),
      ],
      body: NullStatusSwitcher(
        isLoading: _loading && snapshot == null && tfaItems.isEmpty,
        child: SectionsView(
          bottom: context.listInsets.margin,
          children: [
            if (_error != null)
              generateSection(
                items: [
                  ListItem(
                    leading: GlyphIcon(
                      AppGlyphs.error,
                      color: context.colorScheme.error,
                    ),
                    title: Text(_error!),
                    trailing: Text(lc.retry, style: context.listValueStyle),
                    onTap: () => unawaited(_load()),
                  ),
                ],
              ),
            if (tfaItems.isNotEmpty)
              generateSection(
                title: lc.tfaActiveCodesTitle,
                items: [
                  for (final item in tfaItems) _buildTfaItem(context, item),
                ],
              ),
            if (snapshot == null || snapshot.messages.isEmpty)
              generateSection(
                title: lc.messagesSection,
                last: true,
                items: [ListItem(title: Text(lc.noMessages))],
              )
            else ...[
              generateSection(title: lc.messagesSection, items: const []),
              for (final msg in snapshot.messages)
                Padding(
                  padding: const EdgeInsets.only(bottom: infoSectionContentGap),
                  child: _buildMessageCard(context, msg, snapshot),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
