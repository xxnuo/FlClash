import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LazyCatUploadLogSheet extends ConsumerStatefulWidget {
  const LazyCatUploadLogSheet({this.box, super.key});

  final LazyCatBoxInfo? box;

  @override
  ConsumerState<LazyCatUploadLogSheet> createState() =>
      _LazyCatUploadLogSheetState();
}

class _LazyCatUploadLogSheetState extends ConsumerState<LazyCatUploadLogSheet> {
  final _issueController = TextEditingController();
  final _contactController = TextEditingController();

  var _uploading = false;
  LazyCatLogUploadResult? _result;
  String? _error;
  String? _backupPath;

  @override
  void dispose() {
    _issueController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  String _boxLabel(LazyCatBoxInfo box) {
    if (box.boxName.isNotEmpty) {
      return box.boxName;
    }
    return box.identityKey;
  }

  String? _extractBackupPath(Object error) {
    if (error is LazyCatBridgeException && error.details is Map) {
      final details = error.details! as Map;
      final value = (details['appLogPath'] ?? details['app_log_path'])
          ?.toString()
          .trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_uploading) {
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
      _backupPath = null;
    });
    final box = widget.box;
    final boxPeerId = box != null && box.boxId.isNotEmpty ? box.boxId : null;
    try {
      final result = await ref
          .read(lazyCatActionProvider.notifier)
          .uploadLogs(
            boxPeerId: boxPeerId,
            issueContent: _issueController.text.trim(),
            contact: _contactController.text.trim(),
          );
      if (mounted) {
        setState(() => _result = result);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = compactError(error);
          _backupPath = _extractBackupPath(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  Widget _copyRow(BuildContext context, String title, String value) {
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
  Widget build(BuildContext context) {
    final lc = LazyCatL10n.of(context);
    final box = widget.box;
    final result = _result;
    final backupPath = _backupPath ?? result?.appLogPath ?? '';
    return Scaffold(
      title: lc.uploadLogs,
      body: SectionsView(
        shrinkWrap: true,
        bottom: 20,
        banner: ErrorBanner(message: _error),
        children: [
          if (box != null)
            generateSection(
              footer: box.isAdminLogin
                  ? lc.adminBoxLogHint
                  : lc.clientOnlyLogHint,
              items: [
                DetailRow.text(title: lc.associatedBox, value: _boxLabel(box)),
              ],
            )
          else
            generateSection(
              items: [
                ListItem(
                  leading: const GlyphIcon(AppGlyphs.info),
                  title: Text(lc.clientOnlyLogHint),
                ),
              ],
            ),
          generateSection(
            items: [
              FormRow(
                title: lc.issueDescription,
                trailing: FormRowTextField(
                  controller: _issueController,
                  hintText: lc.issueDescriptionHint,
                  textInputAction: TextInputAction.next,
                ),
              ),
              FormRow(
                title: lc.contactInfo,
                trailing: FormRowTextField(
                  controller: _contactController,
                  hintText: lc.contactInfoHint,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => unawaited(_submit()),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.listInsets.margin,
              0,
              context.listInsets.margin,
              infoSectionSpacing,
            ),
            child: FilledButton.icon(
              onPressed: _uploading ? null : () => unawaited(_submit()),
              icon: _uploading
                  ? const ActivityIndicator()
                  : const GlyphIcon(AppGlyphs.upload, fill: 1),
              label: Text(_uploading ? lc.uploadingLogs : lc.uploadLogsShort),
            ),
          ),
          if (result != null)
            generateSection(
              title: lc.uploadSuccessTitle,
              last: backupPath.isEmpty,
              items: [
                if (result.id.isNotEmpty)
                  _copyRow(context, lc.clientLogId, result.id),
                if (result.boxId.isNotEmpty)
                  _copyRow(context, lc.boxLogId, result.boxId),
              ],
            ),
          if (backupPath.isNotEmpty)
            generateSection(
              last: true,
              items: [
                DetailRow.stacked(
                  title: lc.localBackupPath,
                  value: backupPath,
                  copyable: true,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
