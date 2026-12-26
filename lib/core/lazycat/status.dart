enum LazyCatBoxStatus {
  unknown,
  disabled,
  enabled,
  connecting,
  ready,
  failed;

  static LazyCatBoxStatus parse(Object? value) {
    if (value == null) {
      return LazyCatBoxStatus.unknown;
    }
    if (value is num) {
      return switch (value.toInt()) {
        0 => LazyCatBoxStatus.disabled,
        1 => LazyCatBoxStatus.connecting,
        2 => LazyCatBoxStatus.ready,
        3 => LazyCatBoxStatus.failed,
        4 => LazyCatBoxStatus.enabled,
        _ => LazyCatBoxStatus.unknown,
      };
    }
    final normalized = value
        .toString()
        .trim()
        .toUpperCase()
        .replaceFirst('BOX_STATUS_', '')
        .replaceFirst('STATUS_', '');
    return switch (normalized) {
      'DISABLED' || '0' => LazyCatBoxStatus.disabled,
      'CONNECTING' || '1' => LazyCatBoxStatus.connecting,
      'READY' || '2' => LazyCatBoxStatus.ready,
      'FAILED' || '3' => LazyCatBoxStatus.failed,
      'ENABLED' || '4' => LazyCatBoxStatus.enabled,
      _ => LazyCatBoxStatus.unknown,
    };
  }
}

enum LazyCatFailedStatus {
  none(0),
  localDisabledBox(100),
  localNoSuchBox(101),
  localConnectingTimeout(102),
  localDeviceRemoved(103),
  loginHserverNotInit(200),
  loginInvalidPassword(201),
  loginTokenExpired(202),
  loginMismatchBoxVersion(203),
  loginTfaRequire(204),
  loginTfaFailed(205),
  loginTfaTimeout(206),
  loginNoTrustedDeviceOnline(207),
  boxsysUnknownException(301),
  boxsysWaitingDatadiskDecryption(302),
  boxsysDatadiskNotInit(303),
  unknown(-1);

  final int code;

  const LazyCatFailedStatus(this.code);

  bool get requiresTfa =>
      this == LazyCatFailedStatus.loginTfaRequire ||
      this == LazyCatFailedStatus.loginNoTrustedDeviceOnline;

  bool get needsTfaFlow => requiresTfa;

  bool get isNoTrustedDeviceOnline =>
      this == LazyCatFailedStatus.loginNoTrustedDeviceOnline;

  bool get isTfaCodeInvalid => this == LazyCatFailedStatus.loginTfaFailed;

  bool get isTfaTimeout => this == LazyCatFailedStatus.loginTfaTimeout;

  static LazyCatFailedStatus parse(Object? value) {
    if (value == null) {
      return LazyCatFailedStatus.none;
    }
    if (value is num) {
      return _fromCode(value.toInt());
    }
    final raw = value.toString().trim();
    if (raw.isEmpty) {
      return LazyCatFailedStatus.none;
    }
    final numeric = int.tryParse(raw);
    if (numeric != null) {
      return _fromCode(numeric);
    }
    final normalized = raw.toUpperCase();
    return switch (normalized) {
      'FAILED_UNKNOWN' || 'UNKNOWN' => LazyCatFailedStatus.none,
      'FAILED_LOCAL_DISABLED_BOX' => LazyCatFailedStatus.localDisabledBox,
      'FAILED_LOCAL_NO_SUCH_BOX_IN_THE_WORLD' =>
        LazyCatFailedStatus.localNoSuchBox,
      'FAILED_LOCAL_CONNECTING_TIMEOUT' =>
        LazyCatFailedStatus.localConnectingTimeout,
      'FAILED_LOCAL_DEVICE_HAS_BEEN_REMOVED' =>
        LazyCatFailedStatus.localDeviceRemoved,
      'FAILED_LOGIN_HSERVER_NOT_INIT' =>
        LazyCatFailedStatus.loginHserverNotInit,
      'FAILED_LOGIN_INVALID_PASSWORD' =>
        LazyCatFailedStatus.loginInvalidPassword,
      'FAILED_LOGIN_TOKEN_EXPIRED' => LazyCatFailedStatus.loginTokenExpired,
      'FAILED_LOGIN_MISMATCH_BOX_VERSION' =>
        LazyCatFailedStatus.loginMismatchBoxVersion,
      'FAILED_LOGIN_TFA_REQUIRE' => LazyCatFailedStatus.loginTfaRequire,
      'FAILED_LOGIN_TFA_FAILED' ||
      'FAILED_LOGIN_TFA_CODE_INVALID' => LazyCatFailedStatus.loginTfaFailed,
      'FAILED_LOGIN_TFA_TIMEOUT' => LazyCatFailedStatus.loginTfaTimeout,
      'FAILED_LOGIN_TFA_NO_TRUSTED_DEVICE_ONLINE' ||
      'FAILED_LOGIN_NO_TRUSTED_DEVICE_ONLINE' =>
        LazyCatFailedStatus.loginNoTrustedDeviceOnline,
      'FAILED_BOXSYS_UNKNOWN_EXCEPTION' =>
        LazyCatFailedStatus.boxsysUnknownException,
      'FAILED_BOXSYS_WAITING_DATADISK_DECRYPTION' =>
        LazyCatFailedStatus.boxsysWaitingDatadiskDecryption,
      'FAILED_BOXSYS_DATADISK_NOT_INIT' =>
        LazyCatFailedStatus.boxsysDatadiskNotInit,
      _ => LazyCatFailedStatus.unknown,
    };
  }

  static LazyCatFailedStatus _fromCode(int code) {
    return switch (code) {
      0 => LazyCatFailedStatus.none,
      100 => LazyCatFailedStatus.localDisabledBox,
      101 => LazyCatFailedStatus.localNoSuchBox,
      102 => LazyCatFailedStatus.localConnectingTimeout,
      103 => LazyCatFailedStatus.localDeviceRemoved,
      200 => LazyCatFailedStatus.loginHserverNotInit,
      201 => LazyCatFailedStatus.loginInvalidPassword,
      202 => LazyCatFailedStatus.loginTokenExpired,
      203 => LazyCatFailedStatus.loginMismatchBoxVersion,
      204 => LazyCatFailedStatus.loginTfaRequire,
      205 => LazyCatFailedStatus.loginTfaFailed,
      206 => LazyCatFailedStatus.loginTfaTimeout,
      207 => LazyCatFailedStatus.loginNoTrustedDeviceOnline,
      301 => LazyCatFailedStatus.boxsysUnknownException,
      302 => LazyCatFailedStatus.boxsysWaitingDatadiskDecryption,
      303 => LazyCatFailedStatus.boxsysDatadiskNotInit,
      _ => LazyCatFailedStatus.unknown,
    };
  }
}

bool isLazyCatTfaRequiredStatus(Object? failedStatus) {
  return LazyCatFailedStatus.parse(failedStatus) ==
      LazyCatFailedStatus.loginTfaRequire;
}

bool isLazyCatNeedsTfaFlow(Object? failedStatus) {
  return LazyCatFailedStatus.parse(failedStatus).needsTfaFlow;
}
