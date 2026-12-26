import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/state.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'app.dart';
import 'config.dart';
import 'core.dart';

part 'generated/lazycat.g.dart';

@Riverpod(keepAlive: true)
LazyCatRuntimeManager lazyCatRuntimeManager(Ref ref) {
  final LazyCatBridge bridge = system.isAndroid
      ? AndroidLazyCatBridge()
      : DesktopLazyCatBridge();
  final manager = LazyCatRuntimeManager(bridge: bridge);
  ref.onDispose(() {
    unawaited(manager.dispose());
  });
  return manager;
}

@Riverpod(keepAlive: true)
class LazyCatRuntime extends _$LazyCatRuntime {
  @override
  LazyCatRuntimeSnapshot build() {
    final manager = ref.watch(lazyCatRuntimeManagerProvider);
    void onSnapshot() {
      state = manager.snapshot;
    }

    manager.snapshotListenable.addListener(onSnapshot);
    ref.onDispose(() {
      manager.snapshotListenable.removeListener(onSnapshot);
    });
    return manager.snapshot;
  }
}

@riverpod
LazyCatPatchArg lazyCatPatchArg(Ref ref) {
  final setting = ref.watch(lazyCatSettingProvider);
  if (!setting.enable) {
    return const LazyCatPatchArg(enable: false);
  }
  final snapshot = ref.watch(lazyCatRuntimeProvider);
  final bridgeState = snapshot.state;
  final proxyAddr = bridgeState?.proxyAddr.trim() ?? '';
  if (snapshot.phase != LazyCatRuntimePhase.running || proxyAddr.isEmpty) {
    return const LazyCatPatchArg(enable: false);
  }
  final domains = collectLazyCatDomains(
    snapshot.boxes,
    extraDomains: [...snapshot.domains, ...setting.customDomains],
  );
  final cidrs = collectLazyCatAddresses(
    snapshot.boxes,
    extraAddresses: setting.customAddresses,
  );
  final bypassExecutable = system.isDesktop
      ? (snapshot.bypassExecutable ?? '')
      : '';
  return LazyCatPatchArg(
    enable: true,
    proxyAddr: proxyAddr,
    username: bridgeState!.proxyUser,
    password: bridgeState.proxyPass,
    domains: domains,
    cidrs: cidrs,
    bypassExecutable: bypassExecutable,
  );
}

@Riverpod(keepAlive: true)
class LazyCatUpdateStates extends _$LazyCatUpdateStates {
  @override
  Map<String, LazyCatSystemUpdateCheckResult> build() =>
      const <String, LazyCatSystemUpdateCheckResult>{};

  void setResult(String boxId, LazyCatSystemUpdateCheckResult result) {
    state = Map<String, LazyCatSystemUpdateCheckResult>.unmodifiable(
      <String, LazyCatSystemUpdateCheckResult>{...state, boxId: result},
    );
  }

  void updateInfo(String boxId, LazyCatSystemUpdateInfo info) {
    final existing = state[boxId];
    if (existing == null) {
      return;
    }
    setResult(
      boxId,
      LazyCatSystemUpdateCheckResult(
        info: info,
        update: existing.update,
        checkedAt: existing.checkedAt,
      ),
    );
  }

  void clear() {
    state = const <String, LazyCatSystemUpdateCheckResult>{};
  }
}

@Riverpod(keepAlive: true)
class LazyCatUnreadCount extends _$LazyCatUnreadCount {
  @override
  int build() => 0;

  void setCount(int count) {
    state = count < 0 ? 0 : count;
  }

  void decrement([int delta = 1]) {
    final next = state - delta;
    state = next < 0 ? 0 : next;
  }

  void reset() {
    state = 0;
  }
}

@Riverpod(keepAlive: true)
class LazyCatAction extends _$LazyCatAction {
  static const systemUpdateCheckInterval = Duration(hours: 6);

  CoreController get _core => ref.read(coreHandlerProvider);

  LazyCatPatchArg? _lastSyncedPatch;
  LazyCatPatchArg? _inFlightPatch;
  LazyCatRuntimeManager? _manager;

  LazyCatAuthService get _authService {
    final manager = _requireManager();
    return LazyCatAuthService(manager.shellApi, manager.bridgeEvents);
  }

  LazyCatMessageService get _messageService =>
      LazyCatMessageService(_requireManager().shellApi);

  LazyCatSystemUpdateService get _updateService =>
      LazyCatSystemUpdateService(_requireManager().shellApi);

  LazyCatLogUploadService get _logUploadService =>
      LazyCatLogUploadService(_requireManager().shellApi);

  LazyCatRuntimeManager _requireManager() {
    final existing = _manager;
    if (existing != null) {
      return existing;
    }
    final manager = ref.read(lazyCatRuntimeManagerProvider);
    _manager = manager;
    return manager;
  }

  LazyCatRuntimeManager? _activeManager() {
    if (_manager != null) {
      return _manager;
    }
    if (ref.read(lazyCatSettingProvider).enable) {
      return _requireManager();
    }
    return null;
  }

  @override
  void build() {
    ref.onDispose(() {
      _manager = null;
    });
    ref.listen(coreStatusProvider, (_, next) {
      if (next != CoreStatus.connected) {
        _lastSyncedPatch = null;
        _inFlightPatch = null;
      }
    });
  }

  List<int> _collectInboundExcludePorts() {
    final clash = ref.read(patchClashConfigProvider);
    final ports = <int>{};
    void addPort(int port) {
      if (port > 0 && port <= 65535) {
        ports.add(port);
      }
    }

    final controllerAddr = clash.externalController.value.trim();
    if (controllerAddr.isNotEmpty) {
      final colonIdx = controllerAddr.lastIndexOf(':');
      if (colonIdx > 0) {
        final parsed = int.tryParse(controllerAddr.substring(colonIdx + 1));
        if (parsed != null) {
          addPort(parsed);
        }
      }
    }
    if (!clash.allowLan) {
      addPort(clash.mixedPort);
      addPort(clash.port);
      addPort(clash.socksPort);
      addPort(clash.redirPort);
      addPort(clash.tproxyPort);
    }
    final sorted = ports.toList()..sort();
    return sorted;
  }

  Future<void> syncFromSetting() async {
    final setting = ref.read(lazyCatSettingProvider);
    final developerBuild = ref.read(isDeveloperBuildProvider);
    if (!setting.enable || developerBuild) {
      await _manager?.stop();
      return;
    }
    final manager = _requireManager();
    final configDir = p.join(await appPath.homeDirPath, 'lazycat');
    final inboundForward = !system.isAndroid && setting.inboundForward
        ? LazyCatInboundForwardConfig(
            enabled: true,
            excludePorts: _collectInboundExcludePorts(),
          )
        : null;
    final config = LazyCatStartConfig(
      appConfigDir: configDir,
      clientClass: system.isAndroid ? 'lfc-android' : 'lfc',
      inboundForward: inboundForward,
      modules: const LazyCatModuleConfig(notification: true),
      extraLogPaths: <String, String>{
        'lfc-client.log': p.join(configDir, 'lfc-client.log'),
      },
    );
    try {
      await manager.start(config);
    } catch (error) {
      commonPrint.log(
        '[lazycat] start failed: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
    }
  }

  Future<void> setEnabled(bool enable) async {
    ref
        .read(lazyCatSettingProvider.notifier)
        .update((state) => state.copyWith(enable: enable));
    await syncFromSetting();
    await syncToCore();
  }

  Future<void> setInboundForward(bool enabled) async {
    ref
        .read(lazyCatSettingProvider.notifier)
        .update((state) => state.copyWith(inboundForward: enabled));
    if (ref.read(lazyCatSettingProvider).enable) {
      await syncFromSetting();
      await syncToCore();
    }
  }

  Future<void> setCustomDomains(List<String> domains) async {
    final normalized = [
      for (final item in domains)
        if (item.trim().isNotEmpty) item.trim(),
    ];
    ref
        .read(lazyCatSettingProvider.notifier)
        .update((state) => state.copyWith(customDomains: normalized));
    await syncToCore();
  }

  Future<void> setCustomTargets({
    required List<String> domains,
    required List<String> addresses,
  }) async {
    final normalizedDomains = [
      for (final item in domains)
        if (item.trim().isNotEmpty) item.trim(),
    ];
    final seenAddresses = <String>{};
    final normalizedAddresses = <String>[];
    for (final item in addresses) {
      final normalized = normalizeLazyCatAddress(item);
      if (normalized.isNotEmpty && seenAddresses.add(normalized)) {
        normalizedAddresses.add(normalized);
      }
    }
    ref
        .read(lazyCatSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            customDomains: normalizedDomains,
            customAddresses: normalizedAddresses,
          ),
        );
    await syncToCore();
  }

  Future<String> loadBoxLogs(LazyCatBoxInfo box) {
    return _requireManager().readBoxDiagnosticLogs(box);
  }

  Future<void> syncToCore({bool force = false}) async {
    if (ref.read(coreStatusProvider) != CoreStatus.connected) {
      return;
    }
    final patch = ref.read(lazyCatPatchArgProvider);
    if (!force && (patch == _lastSyncedPatch || patch == _inFlightPatch)) {
      return;
    }
    _inFlightPatch = patch;
    try {
      await _core.api.patchConfig(ConfigPatch(lazycat: patch));
      _lastSyncedPatch = patch;
    } catch (error) {
      commonPrint.log(
        '[lazycat] patchConfig failed: ${compactError(error)}',
        logLevel: coreFailureLogLevel(error),
      );
    } finally {
      if (_inFlightPatch == patch) {
        _inFlightPatch = null;
      }
    }
  }

  Future<LazyCatBoxInfo> login({
    required String boxNameOrId,
    required String userName,
    required String password,
    String? tfaCode,
    bool asDefaultBox = true,
  }) {
    return _requireManager().login(
      boxNameOrId: boxNameOrId,
      userName: userName,
      userPasswd: password,
      tfaCode: tfaCode,
      asDefaultBox: asDefaultBox,
    );
  }

  Future<void> setDefaultBox(String boxId) {
    return _requireManager().setDefaultBox(boxId);
  }

  Future<void> setBoxEnabled(String boxId, bool enabled) {
    return _requireManager().setBoxEnabled(boxId, enabled);
  }

  Future<void> logoutBox(String boxNameOrId) {
    return _requireManager().logoutBox(boxNameOrId);
  }

  Future<void> deleteBox(String boxId) {
    return _requireManager().deleteBox(boxId);
  }

  Future<List<LazyCatBoxInfo>> refreshBoxes() {
    return _requireManager().refreshBoxes();
  }

  Future<LazyCatLogUploadResult> uploadLogs({
    String? boxPeerId,
    String issueContent = '',
    String contact = '',
    bool useInstallerUpload = false,
  }) async {
    final manager = _requireManager();
    final configDir =
        manager.activeConfigDir ?? p.join(await appPath.homeDirPath, 'lazycat');
    final logPath = p.join(configDir, 'lfc-client.log');
    final version = _readAppVersion();
    final summary = manager.buildDiagnosticSummary(appVersion: version);
    return _logUploadService.upload(
      version: version,
      issueContent: issueContent,
      contact: contact,
      boxPeerId: boxPeerId,
      useInstallerUpload: useInstallerUpload,
      diagnosticLogPath: logPath,
      diagnosticSummary: summary,
    );
  }

  Future<LazyCatMessagesSnapshot> loadMessages({
    String? acceptLanguage,
    bool includeTfa = true,
  }) async {
    final boxes = _requireManager().snapshot.boxes;
    final snapshot = await _messageService.listAllMessages(
      boxes,
      acceptLanguage: acceptLanguage,
      includeTfa: includeTfa,
    );
    ref
        .read(lazyCatUnreadCountProvider.notifier)
        .setCount(snapshot.unreadCount);
    return snapshot;
  }

  Future<bool> markMessageRead(String boxId, int msgId) async {
    final ok = await _messageService.markAsRead(boxId, msgId);
    if (ok) {
      ref.read(lazyCatUnreadCountProvider.notifier).decrement();
    }
    return ok;
  }

  Future<int> markAllMessagesRead(String boxId, List<int> unreadIds) async {
    final count = await _messageService.markAllAsRead(boxId, unreadIds);
    if (count > 0) {
      ref.read(lazyCatUnreadCountProvider.notifier).decrement(count);
    }
    return count;
  }

  Future<bool> deleteMessage(
    String boxId,
    int msgId, {
    bool wasUnread = false,
  }) async {
    final ok = await _messageService.deleteMessage(boxId, msgId);
    if (ok && wasUnread) {
      ref.read(lazyCatUnreadCountProvider.notifier).decrement();
    }
    return ok;
  }

  Future<bool> handleNoTrustDevice(
    String boxId,
    int msgId, {
    required bool accept,
  }) async {
    final ok = await _messageService.handleNoTrustDevice(
      boxId,
      msgId,
      accept: accept,
    );
    if (ok) {
      ref.read(lazyCatUnreadCountProvider.notifier).decrement();
    }
    return ok;
  }

  void dismissTfaPrompt(int dialogId) {
    _activeManager()?.dismissTfaPrompt(dialogId);
  }

  Future<LazyCatSystemUpdateCheckResult> checkBoxSystemUpdate(
    String boxId, {
    bool force = false,
    DateTime? now,
  }) async {
    final effectiveNow = now ?? DateTime.now().toUtc();
    if (!force) {
      final cached = ref.read(lazyCatUpdateStatesProvider)[boxId];
      if (cached != null &&
          effectiveNow.difference(cached.checkedAt) <
              systemUpdateCheckInterval) {
        return cached;
      }
    }
    final result = await _updateService.checkUpdate(boxId, now: effectiveNow);
    ref.read(lazyCatUpdateStatesProvider.notifier).setResult(boxId, result);
    return result;
  }

  Future<LazyCatSystemUpdateInfo> getBoxSystemUpdateInfo(String boxId) async {
    final info = await _updateService.getInfo(boxId);
    ref.read(lazyCatUpdateStatesProvider.notifier).updateInfo(boxId, info);
    return info;
  }

  Future<LazyCatSystemUpdateInfo> downloadBoxSystemUpdate(String boxId) async {
    final info = await _updateService.startDownload(boxId);
    ref.read(lazyCatUpdateStatesProvider.notifier).updateInfo(boxId, info);
    return info;
  }

  Future<LazyCatSystemUpdateInfo> pauseBoxSystemUpdate(String boxId) async {
    final info = await _updateService.pauseDownload(boxId);
    ref.read(lazyCatUpdateStatesProvider.notifier).updateInfo(boxId, info);
    return info;
  }

  Future<LazyCatSystemUpdateInfo?> installBoxSystemUpdate(String boxId) async {
    final info = await _updateService.installUpdate(boxId);
    if (info != null) {
      ref.read(lazyCatUpdateStatesProvider.notifier).updateInfo(boxId, info);
    }
    return info;
  }

  Future<bool> getBoxAutoDownload(String boxId) {
    return _updateService.getAutoDownload(boxId);
  }

  Future<bool> setBoxAutoDownload(String boxId, bool enabled) {
    return _updateService.setAutoDownload(boxId, enabled);
  }

  Future<LazyCatOsStatus> queryBoxOsStatus(String boxId) {
    return _updateService.queryOsStatus(boxId);
  }

  Future<LazyCatTrustDeviceResult> trustDeviceByPhone({
    required String boxId,
    required String user,
    required String password,
    required String phoneNumber,
    String? verificationCode,
  }) {
    return _authService.trustDevice(
      boxId: boxId,
      user: user,
      password: password,
      phoneNumber: phoneNumber,
      verificationCode: verificationCode,
    );
  }

  Future<LazyCatUserRole> queryBoxUserRole({
    required String boxId,
    required String uid,
    required String password,
  }) {
    return _authService.queryUserRole(
      boxId: boxId,
      uid: uid,
      password: password,
    );
  }

  Future<LazyCatNoTrustAdminStream> startNoTrustDeviceAdmin({
    required String boxId,
    required String uid,
    required String password,
  }) {
    return _authService.startNoTrustDeviceAdmin(
      boxId: boxId,
      uid: uid,
      password: password,
    );
  }

  Future<bool> cancelBoxStream(String streamId) {
    return _requireManager().shellApi.cancelStream(streamId);
  }

  Future<void> requestNoTrustDeviceUser({
    required String boxId,
    required String uid,
    required String password,
  }) {
    return _authService.requestNoTrustDeviceUser(
      boxId: boxId,
      uid: uid,
      password: password,
    );
  }

  String _readAppVersion() {
    try {
      return globalState.packageInfo.version;
    } catch (_) {
      return '0.0.0';
    }
  }

  Future<bool> dispatchNetworkChanged() async {
    final manager = _activeManager();
    if (manager == null ||
        manager.snapshot.phase != LazyCatRuntimePhase.running) {
      return false;
    }
    try {
      return await manager.dispatchNetworkChanged();
    } catch (error) {
      commonPrint.log(
        '[lazycat] dispatchNetworkChanged failed: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
      return false;
    }
  }

  Future<void> stopForExit() async {
    _lastSyncedPatch = null;
    _inFlightPatch = null;
    ref.read(lazyCatUnreadCountProvider.notifier).reset();
    ref.read(lazyCatUpdateStatesProvider.notifier).clear();
    await _activeManager()?.stop();
  }
}
