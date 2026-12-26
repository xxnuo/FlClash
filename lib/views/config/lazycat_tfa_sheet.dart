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

enum _TfaMethod { code, sms, noTrust }

class LazyCatTfaSheet extends ConsumerStatefulWidget {
  const LazyCatTfaSheet({
    required this.boxNameOrId,
    required this.boxId,
    required this.userName,
    required this.password,
    this.initialNoTrustedDevice = false,
    super.key,
  });

  final String boxNameOrId;
  final String boxId;
  final String userName;
  final String password;
  final bool initialNoTrustedDevice;

  @override
  ConsumerState<LazyCatTfaSheet> createState() => _LazyCatTfaSheetState();
}

class _LazyCatTfaSheetState extends ConsumerState<LazyCatTfaSheet> {
  final _codeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _smsCodeController = TextEditingController();

  late _TfaMethod _method;
  var _submitting = false;
  var _smsCodeSent = false;
  var _smsCooldown = 0;
  var _checkingRole = false;
  var _adminWaitingButton = false;
  var _approvalSent = false;
  String? _error;
  String? _notice;
  LazyCatUserRole? _role;
  Timer? _smsTimer;
  LazyCatNoTrustAdminStream? _adminStream;
  StreamSubscription<LazyCatNoTrustAdminEvent>? _adminSub;
  LazyCatAction? _cachedAction;

  String get _effectiveBoxId =>
      widget.boxId.isNotEmpty ? widget.boxId : widget.boxNameOrId;

  @override
  void initState() {
    super.initState();
    _method = widget.initialNoTrustedDevice ? _TfaMethod.sms : _TfaMethod.code;
  }

  @override
  void dispose() {
    _smsTimer?.cancel();
    _smsTimer = null;
    unawaited(_adminSub?.cancel());
    _adminSub = null;
    final stream = _adminStream;
    _adminStream = null;
    if (stream != null) {
      final action = _cachedAction;
      if (action != null) {
        unawaited(action.cancelBoxStream(stream.streamId));
      } else {
        unawaited(stream.cancel());
      }
    }
    _codeController.dispose();
    _phoneController.dispose();
    _smsCodeController.dispose();
    super.dispose();
  }

  Future<void> _stopAdminStream({required bool cancelRemote}) async {
    final sub = _adminSub;
    final stream = _adminStream;
    _adminSub = null;
    _adminStream = null;
    unawaited(sub?.cancel());
    if (stream != null && cancelRemote) {
      final action = _cachedAction;
      if (action != null) {
        try {
          await action.cancelBoxStream(stream.streamId);
        } catch (_) {}
      } else {
        await stream.cancel();
      }
    }
  }

  void _startSmsCooldown() {
    _smsTimer?.cancel();
    setState(() => _smsCooldown = 60);
    _smsTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_smsCooldown <= 1) {
        timer.cancel();
        _smsTimer = null;
        setState(() => _smsCooldown = 0);
      } else {
        setState(() => _smsCooldown -= 1);
      }
    });
  }

  String _resolveLoginError(LazyCatBoxInfo result, LazyCatL10n lc) {
    final mapped = lazyCatFailedStatusMessage(result.parsedFailedStatus, lc);
    if (mapped != null) {
      return mapped;
    }
    return result.statusReason.isNotEmpty
        ? result.statusReason
        : lc.loginFailed;
  }

  Future<void> _completeTrustedLogin() async {
    final lc = LazyCatL10n.of(context);
    final result = await ref
        .read(lazyCatActionProvider.notifier)
        .login(
          boxNameOrId: widget.boxNameOrId,
          userName: widget.userName,
          password: widget.password,
        );
    if (!mounted) {
      return;
    }
    if (result.status == LazyCatBoxStatus.failed || result.needsTfaFlow) {
      setState(() => _error = _resolveLoginError(result, lc));
      return;
    }
    Navigator.of(context).pop(result);
  }

  Future<void> _submitCode() async {
    if (_submitting) {
      return;
    }
    final l = context.appLocalizations;
    final lc = LazyCatL10n.of(context);
    final code = _codeController.text.replaceAll(RegExp(r'\s+'), '');
    if (code.isEmpty) {
      setState(() => _error = l.emptyTip(lc.tfaCode));
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(lazyCatActionProvider.notifier)
          .login(
            boxNameOrId: widget.boxNameOrId,
            userName: widget.userName,
            password: widget.password,
            tfaCode: code,
          );
      if (!mounted) {
        return;
      }
      if (result.isTfaCodeInvalid) {
        setState(() => _error = lc.failedLoginTfaFailed);
        return;
      }
      if (result.isTfaTimeout) {
        setState(() => _error = lc.failedLoginTfaTimeout);
        return;
      }
      if (result.status == LazyCatBoxStatus.failed || result.needsTfaFlow) {
        setState(() => _error = _resolveLoginError(result, lc));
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

  Future<void> _handlePhoneTrust({required bool verifyCode}) async {
    if (_submitting) {
      return;
    }
    final l = context.appLocalizations;
    final lc = LazyCatL10n.of(context);
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      setState(() => _error = l.emptyTip(lc.phoneNumber));
      return;
    }
    final smsCode = _smsCodeController.text.trim();
    if (verifyCode && smsCode.isEmpty) {
      setState(() => _error = l.emptyTip(lc.smsCode));
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      _notice = null;
    });
    try {
      final result = await ref
          .read(lazyCatActionProvider.notifier)
          .trustDeviceByPhone(
            boxId: _effectiveBoxId,
            user: widget.userName,
            password: widget.password,
            phoneNumber: phone,
            verificationCode: verifyCode ? smsCode : null,
          );
      if (!mounted) {
        return;
      }
      switch (result.status) {
        case LazyCatTrustDeviceStatus.waitVerifyCode:
          setState(() {
            _smsCodeSent = true;
            _notice = lc.smsCodeSent;
          });
          _startSmsCooldown();
        case LazyCatTrustDeviceStatus.deviceTrusted:
          await _completeTrustedLogin();
        case LazyCatTrustDeviceStatus.phoneNumberInvalid:
          setState(() => _error = lc.phoneInvalid);
        case LazyCatTrustDeviceStatus.userInfoInvalid:
          setState(() => _error = lc.userInfoInvalid);
        case LazyCatTrustDeviceStatus.operationFailed ||
            LazyCatTrustDeviceStatus.unknown:
          setState(
            () => _error = result.reason.isNotEmpty
                ? result.reason
                : lc.operationFailed,
          );
      }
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

  Future<void> _checkRole() async {
    if (_checkingRole || _submitting) {
      return;
    }
    final lc = LazyCatL10n.of(context);
    setState(() {
      _checkingRole = true;
      _error = null;
      _notice = null;
      _approvalSent = false;
    });
    try {
      final role = await ref
          .read(lazyCatActionProvider.notifier)
          .queryBoxUserRole(
            boxId: _effectiveBoxId,
            uid: widget.userName,
            password: widget.password,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _role = role;
        _checkingRole = false;
      });
      if (role == LazyCatUserRole.admin) {
        await _startAdminButtonFlow();
      } else if (role == LazyCatUserRole.unknown) {
        setState(() => _error = lc.unknownRoleError);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _checkingRole = false;
          _error = compactError(error);
        });
      }
    }
  }

  Future<void> _startAdminButtonFlow() async {
    await _stopAdminStream(cancelRemote: true);
    if (!mounted) {
      return;
    }
    setState(() {
      _adminWaitingButton = true;
      _error = null;
      _notice = null;
    });
    try {
      final action = ref.read(lazyCatActionProvider.notifier);
      _cachedAction = action;
      final stream = await action.startNoTrustDeviceAdmin(
        boxId: _effectiveBoxId,
        uid: widget.userName,
        password: widget.password,
      );
      if (!mounted) {
        unawaited(action.cancelBoxStream(stream.streamId));
        return;
      }
      _adminStream = stream;
      _adminSub = stream.events.listen(
        _onAdminEvent,
        onDone: () {
          if (mounted && _adminWaitingButton) {
            setState(() => _adminWaitingButton = false);
          }
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _adminWaitingButton = false;
          _error = compactError(error);
        });
      }
    }
  }

  void _onAdminEvent(LazyCatNoTrustAdminEvent event) {
    if (!mounted) {
      return;
    }
    final lc = LazyCatL10n.of(context);
    switch (event.status) {
      case LazyCatNoTrustAdminStatus.pendingButtonClick:
        setState(() {
          _adminWaitingButton = true;
          _error = null;
        });
      case LazyCatNoTrustAdminStatus.success:
        unawaited(_handleAdminSuccess());
      case LazyCatNoTrustAdminStatus.waitButtonTimeout:
        unawaited(_stopAdminStream(cancelRemote: false));
        setState(() {
          _adminWaitingButton = false;
          _error = lc.buttonVerifyTimeout;
        });
      case LazyCatNoTrustAdminStatus.authFailed:
        unawaited(_stopAdminStream(cancelRemote: false));
        setState(() {
          _adminWaitingButton = false;
          _error = lc.buttonAuthFailed;
        });
      case LazyCatNoTrustAdminStatus.operationFailed ||
          LazyCatNoTrustAdminStatus.unknown:
        unawaited(_stopAdminStream(cancelRemote: false));
        setState(() {
          _adminWaitingButton = false;
          _error = event.reason.isNotEmpty ? event.reason : lc.operationFailed;
        });
    }
  }

  Future<void> _handleAdminSuccess() async {
    await _stopAdminStream(cancelRemote: false);
    if (!mounted) {
      return;
    }
    setState(() {
      _adminWaitingButton = false;
      _submitting = true;
    });
    try {
      await _completeTrustedLogin();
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

  Future<void> _cancelAdminFlow() async {
    if (mounted) {
      setState(() => _adminWaitingButton = false);
    }
    await _stopAdminStream(cancelRemote: true);
  }

  Future<void> _requestUserApproval() async {
    if (_submitting) {
      return;
    }
    final lc = LazyCatL10n.of(context);
    setState(() {
      _submitting = true;
      _error = null;
      _notice = null;
    });
    try {
      await ref
          .read(lazyCatActionProvider.notifier)
          .requestNoTrustDeviceUser(
            boxId: _effectiveBoxId,
            uid: widget.userName,
            password: widget.password,
          );
      if (mounted) {
        setState(() {
          _approvalSent = true;
          _notice = lc.approvalRequestSent;
        });
      }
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

  void _onMethodChanged(_TfaMethod next) {
    if (_method == next) {
      return;
    }
    if (_method == _TfaMethod.noTrust && _adminWaitingButton) {
      unawaited(_cancelAdminFlow());
    }
    setState(() {
      _method = next;
      _error = null;
      _notice = null;
    });
  }

  List<Widget> _buildCodeMethod(BuildContext context, LazyCatL10n lc) {
    return [
      generateSection(
        footer: lc.tfaHint,
        items: [
          FormRow(
            title: lc.tfaCode,
            trailing: FormRowTextField(
              controller: _codeController,
              hintText: '000 000',
              keyboardType: TextInputType.number,
              autocorrect: false,
              enableIMEPersonalizedLearning: false,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              onFieldSubmitted: (_) => unawaited(_submitCode()),
            ),
          ),
        ],
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
        child: FilledButton(
          onPressed: _submitting ? null : () => unawaited(_submitCode()),
          child: Text(lc.verifyAndLogin),
        ),
      ),
    ];
  }

  List<Widget> _buildSmsMethod(BuildContext context, LazyCatL10n lc) {
    final l = context.appLocalizations;
    final canSend = !_submitting && _smsCooldown == 0;
    return [
      generateSection(
        footer: _notice,
        items: [
          FormRow(
            title: lc.phoneNumber,
            trailing: FormRowTextField(
              controller: _phoneController,
              hintText: l.required,
              keyboardType: TextInputType.phone,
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
          if (_smsCodeSent)
            FormRow(
              title: lc.smsCode,
              trailing: FormRowTextField(
                controller: _smsCodeController,
                hintText: l.required,
                keyboardType: TextInputType.number,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_error != null) {
                    setState(() => _error = null);
                  }
                },
                onFieldSubmitted: (_) =>
                    unawaited(_handlePhoneTrust(verifyCode: true)),
              ),
            ),
        ],
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: infoSectionContentGap,
          children: [
            TonalButton(
              size: TonalButtonSize.bar,
              label: _smsCooldown > 0 ? lc.resendIn(_smsCooldown) : lc.sendCode,
              onPressed: canSend
                  ? () => unawaited(_handlePhoneTrust(verifyCode: false))
                  : null,
            ),
            if (_smsCodeSent)
              FilledButton(
                onPressed: _submitting
                    ? null
                    : () => unawaited(_handlePhoneTrust(verifyCode: true)),
                child: Text(lc.verifyAndLogin),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildNoTrustMethod(BuildContext context, LazyCatL10n lc) {
    final role = _role;
    return [
      generateSection(
        footer: _notice,
        items: [
          if (role == null)
            ListItem(
              leading: const GlyphIcon(AppGlyphs.account),
              title: Text(_checkingRole ? lc.checkingRole : lc.checkUserRole),
              trailing: _checkingRole
                  ? const ActivityIndicator()
                  : const GlyphIcon(AppGlyphs.chevronForward),
              onTap: _checkingRole ? null : () => unawaited(_checkRole()),
            )
          else if (role == LazyCatUserRole.admin) ...[
            ListItem(
              leading: const GlyphIcon(AppGlyphs.key),
              title: Text(
                _adminWaitingButton
                    ? lc.pressBoxButtonWaiting
                    : lc.adminRoleNote,
              ),
              trailing: _adminWaitingButton ? const ActivityIndicator() : null,
            ),
          ] else if (role == LazyCatUserRole.user)
            ListItem(
              leading: const GlyphIcon(AppGlyphs.account),
              title: Text(lc.userRoleNote),
            )
          else
            ListItem(
              leading: const GlyphIcon(AppGlyphs.info),
              title: Text(lc.unknownRoleError),
            ),
        ],
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: infoSectionContentGap,
          children: [
            if (role == LazyCatUserRole.admin && _adminWaitingButton)
              TonalButton(
                size: TonalButtonSize.bar,
                label: lc.cancelVerify,
                onPressed: () => unawaited(_cancelAdminFlow()),
              )
            else if (role == LazyCatUserRole.admin)
              FilledButton(
                onPressed: _submitting
                    ? null
                    : () => unawaited(_startAdminButtonFlow()),
                child: Text(lc.startButtonVerify),
              )
            else if (role == LazyCatUserRole.user)
              FilledButton(
                onPressed: _submitting || _approvalSent
                    ? null
                    : () => unawaited(_requestUserApproval()),
                child: Text(lc.requestAdminApproval),
              )
            else if (role == LazyCatUserRole.unknown)
              TonalButton(
                size: TonalButtonSize.bar,
                label: lc.retry,
                onPressed: _checkingRole ? null : () => unawaited(_checkRole()),
              ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final lc = LazyCatL10n.of(context);
    return Scaffold(
      title: lc.tfaTitle,
      body: SectionsView(
        shrinkWrap: true,
        bottom: 20,
        banner: ErrorBanner(message: _error),
        children: [
          if (widget.initialNoTrustedDevice)
            generateSection(
              items: [
                ListItem(
                  leading: GlyphIcon(
                    AppGlyphs.warning,
                    color: context.colorScheme.warning,
                  ),
                  title: Text(lc.tfaNoTrustedBanner),
                ),
              ],
            ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.listInsets.margin,
              vertical: segmentedControlOverhangY,
            ),
            child: SegmentedControl<_TfaMethod>(
              segments: [
                (_TfaMethod.code, lc.tfaMethodCode),
                (_TfaMethod.sms, lc.tfaMethodSms),
                (_TfaMethod.noTrust, lc.tfaMethodNoTrust),
              ],
              value: _method,
              onChanged: _onMethodChanged,
            ),
          ),
          ...switch (_method) {
            _TfaMethod.code => _buildCodeMethod(context, lc),
            _TfaMethod.sms => _buildSmsMethod(context, lc),
            _TfaMethod.noTrust => _buildNoTrustMethod(context, lc),
          },
        ],
      ),
    );
  }
}
