import 'package:flutter/widgets.dart';

import 'status.dart';

const _sep = '¦';

@immutable
final class LazyCatL10n {
  const LazyCatL10n._(this._lang);

  final int _lang;

  String _t(String key) {
    final parts = _catalog[key]!.split(_sep);
    return _lang < parts.length ? parts[_lang] : parts.first;
  }

  String get title => _t('title');
  String get settings => _t('settings');
  String get enable => _t('enable');
  String get tunOffNote => _t('tunOffNote');
  String get unavailable => _t('unavailable');
  String get statusStopped => _t('statusStopped');
  String get statusStarting => _t('statusStarting');
  String get statusRunning => _t('statusRunning');
  String get statusReconnecting => _t('statusReconnecting');
  String get statusError => _t('statusError');
  String get proxyAddress => _t('proxyAddress');
  String get deviceDomain => _t('deviceDomain');
  String get peerId => _t('peerId');
  String get inboundForward => _t('inboundForward');
  String get inboundForwardNote => _t('inboundForwardNote');
  String get addBox => _t('addBox');
  String get login => _t('login');
  String get boxNameOrId => _t('boxNameOrId');
  String get username => _t('username');
  String get password => _t('password');
  String get tfaTitle => _t('tfaTitle');
  String get tfaCode => _t('tfaCode');
  String get tfaHint => _t('tfaHint');
  String get loginFailed => _t('loginFailed');
  String get boxes => _t('boxes');
  String get noBoxes => _t('noBoxes');
  String get defaultBox => _t('defaultBox');
  String get setDefault => _t('setDefault');
  String get enableBox => _t('enableBox');
  String get disableBox => _t('disableBox');
  String get logout => _t('logout');
  String get deleteBox => _t('deleteBox');
  String get boxOnline => _t('boxOnline');
  String get boxConnecting => _t('boxConnecting');
  String get boxDisabled => _t('boxDisabled');
  String get boxFailed => _t('boxFailed');
  String get viewLogs => _t('viewLogs');
  String get boxLogs => _t('boxLogs');
  String get copyLogs => _t('copyLogs');
  String get noLogs => _t('noLogs');
  String get targets => _t('targets');
  String get customTargets => _t('customTargets');
  String get customTargetsHint => _t('customTargetsHint');
  String get refresh => _t('refresh');
  String get externalClientTitle => _t('externalClientTitle');
  String get externalClientNote => _t('externalClientNote');

  String get tfaActiveCodesTitle => _t('tfaActiveCodesTitle');
  String get tfaTapToCopy => _t('tfaTapToCopy');
  String get dismiss => _t('dismiss');
  String get messagesCenter => _t('messagesCenter');
  String get uploadLogs => _t('uploadLogs');
  String get uploadLogsShort => _t('uploadLogsShort');
  String get updateAvailableBadge => _t('updateAvailableBadge');
  String get retry => _t('retry');

  String get markAllRead => _t('markAllRead');
  String get markAsRead => _t('markAsRead');
  String get noMessages => _t('noMessages');
  String get unread => _t('unread');
  String get approve => _t('approve');
  String get reject => _t('reject');
  String get messageDelete => _t('messageDelete');
  String get messagesSection => _t('messagesSection');
  String get noTrustRequestHandled => _t('noTrustRequestHandled');

  String get systemUpdate => _t('systemUpdate');
  String get checkUpdate => _t('checkUpdate');
  String get currentVersion => _t('currentVersion');
  String get baseosVersion => _t('baseosVersion');
  String get boxOsStatus => _t('boxOsStatus');
  String get osStatusNormal => _t('osStatusNormal');
  String get osStatusUpgrading => _t('osStatusUpgrading');
  String get osStatusBooting => _t('osStatusBooting');
  String get osStatusException => _t('osStatusException');
  String get osStatusPending => _t('osStatusPending');
  String get osStatusUnknown => _t('osStatusUnknown');
  String get availableUpdate => _t('availableUpdate');
  String get targetVersion => _t('targetVersion');
  String get updateSize => _t('updateSize');
  String get changelog => _t('changelog');
  String get upToDate => _t('upToDate');
  String get updateProgress => _t('updateProgress');
  String get updateStateDownloading => _t('updateStateDownloading');
  String get updateStatePaused => _t('updateStatePaused');
  String get updateStateDownloaded => _t('updateStateDownloaded');
  String get updateStateInstalling => _t('updateStateInstalling');
  String get updateStateError => _t('updateStateError');
  String get downloadUpdate => _t('downloadUpdate');
  String get pauseDownload => _t('pauseDownload');
  String get installNow => _t('installNow');
  String get installConfirmTitle => _t('installConfirmTitle');
  String get installConfirmMessage => _t('installConfirmMessage');
  String get autoDownloadUpdate => _t('autoDownloadUpdate');
  String get adminOnlyNote => _t('adminOnlyNote');

  String get associatedBox => _t('associatedBox');
  String get adminBoxLogHint => _t('adminBoxLogHint');
  String get clientOnlyLogHint => _t('clientOnlyLogHint');
  String get issueDescription => _t('issueDescription');
  String get issueDescriptionHint => _t('issueDescriptionHint');
  String get contactInfo => _t('contactInfo');
  String get contactInfoHint => _t('contactInfoHint');
  String get uploadingLogs => _t('uploadingLogs');
  String get uploadSuccessTitle => _t('uploadSuccessTitle');
  String get clientLogId => _t('clientLogId');
  String get boxLogId => _t('boxLogId');
  String get localBackupPath => _t('localBackupPath');
  String get uploadFailedTitle => _t('uploadFailedTitle');

  String get tfaMethodCode => _t('tfaMethodCode');
  String get tfaMethodSms => _t('tfaMethodSms');
  String get tfaMethodNoTrust => _t('tfaMethodNoTrust');
  String get tfaNoTrustedBanner => _t('tfaNoTrustedBanner');
  String get phoneNumber => _t('phoneNumber');
  String get sendCode => _t('sendCode');
  String get smsCode => _t('smsCode');
  String get verifyAndLogin => _t('verifyAndLogin');
  String get smsCodeSent => _t('smsCodeSent');
  String get phoneInvalid => _t('phoneInvalid');
  String get userInfoInvalid => _t('userInfoInvalid');
  String get checkUserRole => _t('checkUserRole');
  String get checkingRole => _t('checkingRole');
  String get adminRoleNote => _t('adminRoleNote');
  String get pressBoxButtonWaiting => _t('pressBoxButtonWaiting');
  String get startButtonVerify => _t('startButtonVerify');
  String get cancelVerify => _t('cancelVerify');
  String get buttonVerifyTimeout => _t('buttonVerifyTimeout');
  String get buttonAuthFailed => _t('buttonAuthFailed');
  String get userRoleNote => _t('userRoleNote');
  String get requestAdminApproval => _t('requestAdminApproval');
  String get approvalRequestSent => _t('approvalRequestSent');
  String get unknownRoleError => _t('unknownRoleError');
  String get operationFailed => _t('operationFailed');

  String get failedLocalDisabledBox => _t('failedLocalDisabledBox');
  String get failedLocalNoSuchBox => _t('failedLocalNoSuchBox');
  String get failedLocalConnectingTimeout => _t('failedLocalConnectingTimeout');
  String get failedLocalDeviceRemoved => _t('failedLocalDeviceRemoved');
  String get failedLoginHserverNotInit => _t('failedLoginHserverNotInit');
  String get failedLoginInvalidPassword => _t('failedLoginInvalidPassword');
  String get failedLoginTokenExpired => _t('failedLoginTokenExpired');
  String get failedLoginMismatchBoxVersion =>
      _t('failedLoginMismatchBoxVersion');
  String get failedLoginTfaRequire => _t('failedLoginTfaRequire');
  String get failedLoginTfaFailed => _t('failedLoginTfaFailed');
  String get failedLoginTfaTimeout => _t('failedLoginTfaTimeout');
  String get failedLoginNoTrustedDevice => _t('failedLoginNoTrustedDevice');
  String get failedBoxsysUnknown => _t('failedBoxsysUnknown');
  String get failedBoxsysWaitingDecrypt => _t('failedBoxsysWaitingDecrypt');
  String get failedBoxsysDatadiskNotInit => _t('failedBoxsysDatadiskNotInit');

  String logoutConfirm(String name) =>
      _t('logoutConfirm').replaceAll('{name}', name);

  String deleteConfirm(String name) =>
      _t('deleteConfirm').replaceAll('{name}', name);

  String unreadCount(int count) =>
      _t('unreadCount').replaceAll('{count}', '$count');

  String resendIn(int seconds) =>
      _t('resendIn').replaceAll('{seconds}', '$seconds');

  static LazyCatL10n of(BuildContext context) =>
      forLocale(Localizations.maybeLocaleOf(context) ?? const Locale('en'));

  static LazyCatL10n forLocale(Locale locale) =>
      forLanguageCode(locale.languageCode);

  static LazyCatL10n forLanguageCode(String languageCode) {
    return switch (languageCode.toLowerCase()) {
      'zh' => const LazyCatL10n._(1),
      'ja' => const LazyCatL10n._(2),
      'ru' => const LazyCatL10n._(3),
      'fr' => const LazyCatL10n._(4),
      'es' => const LazyCatL10n._(5),
      'ko' => const LazyCatL10n._(6),
      _ => const LazyCatL10n._(0),
    };
  }
}

String formatLazyCatTfaCode(String code) {
  final compact = code.replaceAll(RegExp(r'\s+'), '');
  if (compact.length == 6) {
    return '${compact.substring(0, 3)} ${compact.substring(3)}';
  }
  return code.trim();
}

String? lazyCatFailedStatusMessage(LazyCatFailedStatus status, LazyCatL10n lc) {
  return switch (status) {
    LazyCatFailedStatus.none || LazyCatFailedStatus.unknown => null,
    LazyCatFailedStatus.localDisabledBox => lc.failedLocalDisabledBox,
    LazyCatFailedStatus.localNoSuchBox => lc.failedLocalNoSuchBox,
    LazyCatFailedStatus.localConnectingTimeout =>
      lc.failedLocalConnectingTimeout,
    LazyCatFailedStatus.localDeviceRemoved => lc.failedLocalDeviceRemoved,
    LazyCatFailedStatus.loginHserverNotInit => lc.failedLoginHserverNotInit,
    LazyCatFailedStatus.loginInvalidPassword => lc.failedLoginInvalidPassword,
    LazyCatFailedStatus.loginTokenExpired => lc.failedLoginTokenExpired,
    LazyCatFailedStatus.loginMismatchBoxVersion =>
      lc.failedLoginMismatchBoxVersion,
    LazyCatFailedStatus.loginTfaRequire => lc.failedLoginTfaRequire,
    LazyCatFailedStatus.loginTfaFailed => lc.failedLoginTfaFailed,
    LazyCatFailedStatus.loginTfaTimeout => lc.failedLoginTfaTimeout,
    LazyCatFailedStatus.loginNoTrustedDeviceOnline =>
      lc.failedLoginNoTrustedDevice,
    LazyCatFailedStatus.boxsysUnknownException => lc.failedBoxsysUnknown,
    LazyCatFailedStatus.boxsysWaitingDatadiskDecryption =>
      lc.failedBoxsysWaitingDecrypt,
    LazyCatFailedStatus.boxsysDatadiskNotInit => lc.failedBoxsysDatadiskNotInit,
  };
}

const _catalog = <String, String>{
  'title': 'LazyCat¦懒猫微服¦LazyCat¦LazyCat¦LazyCat¦LazyCat¦LazyCat',
  'settings':
      'LazyCat settings¦懒猫微服设置¦LazyCat 設定¦Настройки LazyCat¦Réglages LazyCat¦Ajustes de LazyCat¦LazyCat 설정',
  'enable':
      'Enable LazyCat¦启用懒猫微服¦LazyCat を有効にする¦Включить LazyCat¦Activer LazyCat¦Activar LazyCat¦LazyCat 사용',
  'tunOffNote':
      'TUN/VPN is off. Only traffic through FlClash’s proxy ports can reach LazyCat.¦未开启 TUN/VPN 时，仅经过 FlClash 代理端口的流量可访问懒猫微服。¦TUN/VPN がオフのため、FlClash のプロキシポート経由の通信のみ LazyCat に接続できます。¦TUN/VPN отключён. К LazyCat сможет подключаться только трафик через прокси-порты FlClash.¦TUN/VPN est désactivé. Seul le trafic passant par les ports proxy de FlClash peut joindre LazyCat.¦TUN/VPN está desactivado. Solo el tráfico que pasa por los puertos proxy de FlClash puede acceder a LazyCat.¦TUN/VPN이 꺼져 있습니다. FlClash 프록시 포트를 거치는 트래픽만 LazyCat에 연결할 수 있습니다.',
  'unavailable':
      'LazyCat is not available in this build.¦当前构建未包含懒猫微服组件。¦このビルドには LazyCat コンポーネントが含まれていません。¦Компонент LazyCat недоступен в этой сборке.¦LazyCat n’est pas disponible dans cette version.¦LazyCat no está disponible en esta compilación.¦이 빌드에는 LazyCat 구성 요소가 포함되어 있지 않습니다.',
  'statusStopped': 'Stopped¦已停止¦停止中¦Остановлено¦Arrêté¦Detenido¦중지됨',
  'statusStarting': 'Starting¦启动中¦起動中¦Запуск¦Démarrage¦Iniciando¦시작 중',
  'statusRunning': 'Running¦运行中¦実行中¦Работает¦En cours¦En ejecución¦실행 중',
  'statusReconnecting':
      'Reconnecting¦重连中¦再接続中¦Переподключение¦Reconnexion¦Reconectando¦다시 연결 중',
  'statusError': 'Error¦异常¦エラー¦Ошибка¦Erreur¦Error¦오류',
  'proxyAddress':
      'Proxy address¦代理地址¦プロキシアドレス¦Адрес прокси¦Adresse du proxy¦Dirección del proxy¦프록시 주소',
  'deviceDomain':
      'Device domain¦设备域名¦デバイスドメイン¦Домен устройства¦Domaine de l’appareil¦Dominio del dispositivo¦기기 도메인',
  'peerId': 'Peer ID¦节点 ID¦ピア ID¦ID узла¦Identifiant du pair¦ID de nodo¦피어 ID',
  'inboundForward':
      'Allow inbound local access¦允许入站访问本机服务¦ローカルサービスへの着信を許可¦Разрешить входящий доступ к локальным службам¦Autoriser l’accès entrant local¦Permitir acceso entrante local¦로컬 서비스 인바운드 접근 허용',
  'inboundForwardNote':
      'Allow peers in your box to reach local host ports (such as SSH) via this device domain.¦允许同微服其他设备通过本机设备域名访问本机监听的端口（如 SSH）。¦同じボックス内の他デバイスから、このデバイスドメイン経由で SSH などのローカルポートへ接続できるようにします。¦Позволяет другим устройствам вашего микросервера подключаться к локальным портам (например, SSH) по домену этого устройства.¦Permet aux autres appareils du boîtier d’accéder aux ports locaux (comme SSH) via ce domaine.¦Permite que otros dispositivos de tu servidor accedan a los puertos locales (como SSH) mediante este dominio.¦같은 박스의 다른 기기가 이 기기 도메인을 통해 SSH 등 로컬 포트에 접속할 수 있도록 허용합니다.',
  'addBox':
      'Add box¦添加微服¦ボックスを追加¦Добавить микросервер¦Ajouter un boîtier¦Añadir servidor¦박스 추가',
  'login':
      'Sign in to box¦登录微服¦ボックスにサインイン¦Войти в микросервер¦Se connecter au boîtier¦Iniciar sesión en servidor¦박스 로그인',
  'boxNameOrId':
      'Box name or ID¦微服名称或 ID¦ボックス名または ID¦Имя или ID микросервера¦Nom ou ID du boîtier¦Nombre o ID del servidor¦박스 이름 또는 ID',
  'username':
      'Username¦用户名¦ユーザー名¦Имя пользователя¦Nom d’utilisateur¦Usuario¦사용자 이름',
  'password': 'Password¦密码¦パスワード¦Пароль¦Mot de passe¦Contraseña¦비밀번호',
  'tfaTitle':
      'Two-factor authentication¦两步验证¦二要素認証¦Двухфакторная аутентификация¦Authentification à deux facteurs¦Autenticación en dos pasos¦2단계 인증',
  'tfaCode':
      'Verification code¦安全码¦認証コード¦Код подтверждения¦Code de vérification¦Código de verificación¦인증 코드',
  'tfaHint':
      'Enter the 6-digit security code shown on a trusted device.¦请输入受信任设备上显示的 6 位安全码。¦信頼済みデバイスに表示された 6 桁の認証コードを入力してください。¦Введите 6-значный код безопасности с доверенного устройства.¦Saisissez le code de sécurité à 6 chiffres affiché sur un appareil de confiance.¦Introduce el código de seguridad de 6 dígitos mostrado en un dispositivo de confianza.¦신뢰된 기기에 표시된 6자리 보안 코드를 입력하세요.',
  'loginFailed':
      'Sign-in failed¦登录失败¦サインインに失敗しました¦Ошибка входа¦Échec de la connexion¦Error al iniciar sesión¦로그인 실패',
  'boxes':
      'Configured boxes¦已配置微服¦構成済みボックス¦Настроенные микросерверы¦Boîtiers configurés¦Servidores configurados¦구성된 박스',
  'noBoxes':
      'No boxes configured¦暂无已配置微服¦構成済みのボックスはありません¦Нет настроенных микросерверов¦Aucun boîtier configuré¦No hay servidores configurados¦구성된 박스가 없습니다',
  'defaultBox': 'Default¦默认¦デフォルト¦По умолчанию¦Par défaut¦Predeterminado¦기본',
  'setDefault':
      'Set as default¦设为默认微服¦デフォルトに設定¦Сделать основным¦Définir par défaut¦Establecer como predeterminado¦기본 박스로 설정',
  'enableBox':
      'Enable box¦启用微服¦ボックスを有効にする¦Включить микросервер¦Activer le boîtier¦Activar servidor¦박스 사용',
  'disableBox':
      'Disable box¦停用微服¦ボックスを無効にする¦Отключить микросервер¦Désactiver le boîtier¦Desactivar servidor¦박스 사용 중지',
  'logout': 'Sign out¦退出登录¦サインアウト¦Выйти¦Se déconnecter¦Cerrar sesión¦로그아웃',
  'logoutConfirm':
      'Sign out of {name}?¦确定退出微服「{name}」的登录吗？¦{name} からサインアウトしますか？¦Выйти из {name}?¦Se déconnecter de {name} ?¦¿Cerrar sesión de {name}?¦{name}에서 로그아웃하시겠습니까?',
  'deleteBox':
      'Delete box¦删除配置¦ボックスを削除¦Удалить микросервер¦Supprimer le boîtier¦Eliminar servidor¦박스 삭제',
  'deleteConfirm':
      'Delete saved configuration for {name}?¦确定删除微服「{name}」的配置吗？¦{name} の保存済み設定を削除しますか？¦Удалить сохранённую конфигурацию для {name}?¦Supprimer la configuration enregistrée pour {name} ?¦¿Eliminar la configuración guardada de {name}?¦{name}의 저장된 구성을 삭제하시겠습니까?',
  'boxOnline': 'Online¦在线¦オンライン¦В сети¦En ligne¦En línea¦온라인',
  'boxConnecting': 'Connecting¦连接中¦接続中¦Подключение¦Connexion¦Conectando¦연결 중',
  'boxDisabled': 'Disabled¦已停用¦無効¦Отключён¦Désactivé¦Desactivado¦사용 중지됨',
  'boxFailed': 'Failed¦失败¦失敗¦Ошибка¦Échec¦Fallido¦실패',
  'viewLogs':
      'View logs¦查看日志¦ログを表示¦Просмотр логов¦Voir les journaux¦Ver registros¦로그 보기',
  'boxLogs':
      'Device logs¦设备日志¦デバイスログ¦Логи устройства¦Journaux de l’appareil¦Registros del dispositivo¦기기 로그',
  'copyLogs':
      'Copy logs¦复制日志¦ログをコピー¦Копировать логи¦Copier les journaux¦Copiar registros¦로그 복사',
  'noLogs':
      'No logs available¦暂无日志¦ログはありません¦Нет доступных логов¦Aucun journal disponible¦No hay registros disponibles¦사용 가능한 로그가 없습니다',
  'targets':
      'Takeover domains & addresses¦接管域名和地址¦対象ドメインとアドレス¦Перехватываемые домены и адреса¦Domaines et adresses interceptés¦Dominios y direcciones interceptados¦가로챌 도메인 및 주소',
  'customTargets':
      'Custom domains & addresses¦自定义域名和地址¦カスタムドメインとアドレス¦Пользовательские домены и адреса¦Domaines et adresses personnalisés¦Dominios y direcciones personalizados¦사용자 지정 도메인 및 주소',
  'customTargetsHint':
      'One per line or comma-separated (domains, IPv4, IPv6 & CIDR, e.g. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)¦每行一个或用逗号分隔（支持域名、IPv4/IPv6 及 CIDR，如 *.example.com, 10.0.0.0/8, fc03:1136:3800::/40）¦1行に1つ、またはカンマ区切り（ドメイン、IPv4/IPv6、CIDR に対応。例: *.example.com, 10.0.0.0/8, fc03:1136:3800::/40）¦По одному в строке или через запятую (домены, IPv4/IPv6 и CIDR, напр. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)¦Un par ligne ou séparés par des virgules (domaines, IPv4/IPv6 et CIDR, ex. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)¦Uno por línea o separados por comas (dominios, IPv4/IPv6 y CIDR, p. ej. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)¦한 줄에 하나씩 또는 쉼표로 구분하여 입력(도메인, IPv4/IPv6 및 CIDR 지원. 예: *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)',
  'refresh':
      'Refresh boxes¦刷新微服列表¦ボックスを更新¦Обновить список¦Actualiser les boîtiers¦Actualizar servidores¦박스 목록 새로고침',
  'externalClientTitle':
      'Another LazyCat client is running¦检测到其他懒猫微服客户端¦別の LazyCat クライアントが実行中です¦Запущен другой клиент LazyCat¦Un autre client LazyCat est en cours d’exécution¦Hay otro cliente de LazyCat en ejecución¦다른 LazyCat 클라이언트가 실행 중입니다',
  'externalClientNote':
      'Running multiple LazyCat clients increases power use and may cause web sessions to fail if bound to another device. Keep only one enabled.¦同时开启多个微服客户端会增加耗电，并可能导致网页登录态绑定到其他设备而加载异常，建议仅保留一个开启。¦複数の LazyCat クライアントを同時に有効にすると消費電力が増え、別デバイスに紐づいた Web セッションが読み込み失敗する場合があります。1 つだけ有効にすることをおすすめします。¦Одновременная работа нескольких клиентов LazyCat увеличивает расход заряда и может вызывать ошибки загрузки веб-сессий, привязанных к другому устройству. Рекомендуется оставить включённым только один.¦Exécuter plusieurs clients LazyCat augmente la consommation et peut bloquer les sessions web liées à un autre appareil. N’en laissez qu’un seul activé.¦Ejecutar varios clientes de LazyCat aumenta el consumo y puede hacer que las sesiones web fallen si están vinculadas a otro dispositivo. Mantén solo uno activado.¦여러 LazyCat 클라이언트를 동시에 켜면 배터리 소모가 늘고 다른 기기에 연결된 웹 세션이 로드되지 않을 수 있습니다. 하나만 켜 두는 것을 권장합니다.',
  'tfaActiveCodesTitle':
      'New device security codes¦新设备登录安全码¦新しいデバイスのセキュリティコード¦Коды входа для новых устройств¦Codes de sécurité pour nouvel appareil¦Códigos de seguridad para nuevo dispositivo¦새 기기 로그인 보안 코드',
  'tfaTapToCopy':
      'Tap to copy¦点击复制¦タップしてコピー¦Нажмите, чтобы скопировать¦Appuyer pour copier¦Toca para copiar¦눌러서 복사',
  'dismiss': 'Dismiss¦关闭¦閉じる¦Закрыть¦Fermer¦Descartar¦닫기',
  'messagesCenter': 'Messages¦消息中心¦メッセージ¦Сообщения¦Messages¦Mensajes¦메시지 센터',
  'uploadLogs':
      'Upload diagnostic logs¦上传诊断日志¦診断ログをアップロード¦Отправить диагностические логи¦Téléverser les journaux de diagnostic¦Subir registros de diagnóstico¦진단 로그 업로드',
  'uploadLogsShort':
      'Upload logs¦上传日志¦ログをアップロード¦Отправить логи¦Téléverser les journaux¦Subir registros¦로그 업로드',
  'updateAvailableBadge':
      'Update¦有更新¦更新あり¦Обновление¦Mise à jour¦Actualización¦업데이트',
  'unreadCount':
      '{count} unread¦{count} 条未读¦未読 {count} 件¦Непрочитано: {count}¦{count} non lus¦{count} sin leer¦읽지 않음 {count}',
  'retry': 'Retry¦重试¦再試行¦Повторить¦Réessayer¦Reintentar¦다시 시도',
  'markAllRead':
      'Mark all read¦全部已读¦すべて既読にする¦Прочитать все¦Tout marquer comme lu¦Marcar todo como leído¦모두 읽음으로 표시',
  'markAsRead':
      'Mark read¦标为已读¦既読にする¦Прочитать¦Marquer comme lu¦Marcar leído¦읽음 표시',
  'noMessages':
      'No messages¦暂无消息¦メッセージはありません¦Нет сообщений¦Aucun message¦No hay mensajes¦메시지가 없습니다',
  'unread': 'Unread¦未读¦未読¦Непрочитано¦Non lu¦Sin leer¦안 읽음',
  'approve': 'Approve¦同意¦承認¦Одобрить¦Approuver¦Aprobar¦승인',
  'reject': 'Reject¦拒绝¦拒否¦Отклонить¦Refuser¦Rechazar¦거절',
  'messageDelete': 'Delete¦删除¦削除¦Удалить¦Supprimer¦Eliminar¦삭제',
  'messagesSection':
      'Messages¦消息列表¦メッセージ一覧¦Список сообщений¦Messages¦Mensajes¦메시지 목록',
  'noTrustRequestHandled':
      'Request handled¦已处理设备信任申请¦リクエストを処理しました¦Запрос обработан¦Demande traitée¦Solicitud procesada¦요청이 처리되었습니다',
  'systemUpdate':
      'System update¦系统升级¦システムアップデート¦Обновление системы¦Mise à jour système¦Actualización del sistema¦시스템 업데이트',
  'checkUpdate':
      'Check for updates¦检查更新¦アップデートを確認¦Проверить обновления¦Vérifier les mises à jour¦Buscar actualizaciones¦업데이트 확인',
  'currentVersion':
      'Current version¦当前版本¦現在のバージョン¦Текущая версия¦Version actuelle¦Versión actual¦현재 버전',
  'baseosVersion':
      'BaseOS version¦BaseOS 版本¦BaseOS バージョン¦Версия BaseOS¦Version BaseOS¦Versión de BaseOS¦BaseOS 버전',
  'boxOsStatus':
      'System status¦系统状态¦システム状態¦Состояние системы¦État du système¦Estado del sistema¦시스템 상태',
  'osStatusNormal': 'Normal¦正常¦正常¦Нормально¦Normal¦Normal¦정상',
  'osStatusUpgrading':
      'Upgrading¦升级中¦アップグレード中¦Обновление¦Mise à niveau¦Actualizando¦업그레이드 중',
  'osStatusBooting': 'Booting¦启动中¦起動中¦Загрузка¦Démarrage¦Iniciando¦부팅 중',
  'osStatusException': 'Exception¦异常¦異常¦Сбой¦Anomalie¦Excepción¦이상',
  'osStatusPending': 'Pending¦等待中¦保留中¦Ожидание¦En attente¦Pendiente¦대기 중',
  'osStatusUnknown': 'Unknown¦未知¦不明¦Неизвестно¦Inconnu¦Desconocido¦알 수 없음',
  'availableUpdate':
      'Available update¦可用更新¦利用可能なアップデート¦Доступное обновление¦Mise à jour disponible¦Actualización disponible¦사용 가능한 업데이트',
  'targetVersion':
      'Target version¦目标版本¦対象バージョン¦Целевая версия¦Version cible¦Versión de destino¦대상 버전',
  'updateSize':
      'Package size¦更新大小¦サイズ¦Размер пакета¦Taille du paquet¦Tamaño del paquete¦패키지 크기',
  'changelog':
      'Changelog¦更新日志¦変更履歴¦Список изменений¦Notes de version¦Registro de cambios¦변경 사항',
  'upToDate':
      'Already up to date¦已是最新版本¦最新バージョンです¦Установлена последняя версия¦Déjà à jour¦Ya está actualizado¦최신 버전입니다',
  'updateProgress':
      'Update progress¦升级进度¦進捗状況¦Ход обновления¦Progression¦Progreso¦업데이트 진행률',
  'updateStateDownloading':
      'Downloading¦下载中¦ダウンロード中¦Загрузка¦Téléchargement¦Descargando¦다운로드 중',
  'updateStatePaused':
      'Paused¦已暂停¦一時停止¦Приостановлено¦En pause¦En pausa¦일시 정지됨',
  'updateStateDownloaded':
      'Downloaded¦已下载¦ダウンロード済み¦Загружено¦Téléchargé¦Descargado¦다운로드 완료',
  'updateStateInstalling':
      'Installing¦安装中¦インストール中¦Установка¦Installation¦Instalando¦설치 중',
  'updateStateError':
      'Update failed¦升级失败¦アップデート失敗¦Ошибка обновления¦Échec de mise à jour¦Error de actualización¦업데이트 실패',
  'downloadUpdate':
      'Download update¦下载更新¦アップデートをダウンロード¦Скачать обновление¦Télécharger la mise à jour¦Descargar actualización¦업데이트 다운로드',
  'pauseDownload':
      'Pause download¦暂停下载¦ダウンロードを一時停止¦Приостановить загрузку¦Mettre en pause¦Pausar descarga¦다운로드 일시 정지',
  'installNow':
      'Install now¦立即安装¦今すぐインストール¦Установить сейчас¦Installer maintenant¦Instalar ahora¦지금 설치',
  'installConfirmTitle':
      'Install system update¦安装系统更新¦システムアップデートをインストール¦Установить обновление системы¦Installer la mise à jour¦Instalar actualización del sistema¦시스템 업데이트 설치',
  'installConfirmMessage':
      'Your box will restart and temporarily disconnect during installation. Continue?¦安装更新期间微服将重启并暂时中断连接，确定继续吗？¦インストール中、ボックスは再起動され一時的に切断されます。続行しますか？¦Во время установки микросервер перезагрузится и временно отключится. Продолжить?¦Le boîtier va redémarrer et se déconnecter temporairement pendant l’installation. Continuer ?¦El servidor se reiniciará y se desconectará temporalmente durante la instalación. ¿Continuar?¦설치하는 동안 박스가 재부팅되어 일시적으로 연결이 끊어집니다. 계속하시겠습니까?',
  'autoDownloadUpdate':
      'Auto-download updates¦自动下载更新¦アップデートを自動ダウンロード¦Автозагрузка обновлений¦Téléchargement automatique¦Descarga automática¦업데이트 자동 다운로드',
  'adminOnlyNote':
      'Only box administrators can download or install updates.¦仅微服管理员可执行系统更新操作。¦アップデートのダウンロード・インストールは管理者のみ実行できます。¦Загружать и устанавливать обновления могут только администраторы.¦Seuls les administrateurs peuvent télécharger ou installer les mises à jour.¦Solo los administradores pueden descargar o instalar actualizaciones.¦박스 관리자만 업데이트를 다운로드하거나 설치할 수 있습니다.',
  'associatedBox':
      'Associated box¦关联微服¦対象ボックス¦Связанный микросервер¦Boîtier associé¦Servidor asociado¦연결된 박스',
  'adminBoxLogHint':
      'Administrator account will also upload box-side logs.¦管理员账号将同时触发微服端日志上传。¦管理者アカウントのためボックス側のログも同時にアップロードされます。¦Учётная запись администратора также отправит логи микросервера.¦Le compte administrateur enverra aussi les journaux du boîtier.¦La cuenta de administrador también subirá los registros del servidor.¦관리자 계정이므로 박스 측 로그도 함께 업로드됩니다.',
  'clientOnlyLogHint':
      'Only client diagnostic logs will be uploaded.¦仅上传本机客户端诊断日志。¦クライアント側の診断ログのみアップロードされます。¦Будут отправлены только диагностические логи клиента.¦Seuls les journaux de diagnostic du client seront envoyés.¦Solo se subirán los registros de diagnóstico del cliente.¦클라이언트 진단 로그만 업로드됩니다.',
  'issueDescription':
      'Issue description¦问题描述¦問題の内容¦Описание проблемы¦Description du problème¦Descripción del problema¦문제 설명',
  'issueDescriptionHint':
      'Optional description of the issue¦可选，描述遇到的问题¦任意：発生した問題を入力¦Необязательно: опишите проблему¦Facultatif : décrivez le problème¦Opcional: describe el problema¦선택 사항: 발생한 문제를 입력하세요',
  'contactInfo': 'Contact¦联系方式¦連絡先¦Контакты¦Contact¦Contacto¦연락처',
  'contactInfoHint':
      'Optional email or contact¦可选，邮箱或微信号¦任意：メールや連絡先¦Необязательно: email или контакт¦Facultatif : e-mail ou contact¦Opcional: correo o contacto¦선택 사항: 이메일 또는 연락처',
  'uploadingLogs':
      'Uploading logs…¦正在上传日志…¦ログをアップロード中…¦Отправка логов…¦Envoi des journaux…¦Subiendo registros…¦로그 업로드 중…',
  'uploadSuccessTitle':
      'Logs uploaded¦日志上传成功¦ログをアップロードしました¦Логи отправлены¦Journaux envoyés¦Registros subidos¦로그 업로드 완료',
  'clientLogId':
      'Client log ID¦客户端日志编号¦クライアントログ ID¦ID лога клиента¦ID du journal client¦ID de registro del cliente¦클라이언트 로그 ID',
  'boxLogId':
      'Box log ID¦微服日志编号¦ボックスログ ID¦ID лога микросервера¦ID du journal boîtier¦ID de registro del servidor¦박스 로그 ID',
  'localBackupPath':
      'Local backup path¦本地备份路径¦ローカル保存先¦Локальный путь копии¦Chemin de sauvegarde local¦Ruta de copia local¦로컬 백업 경로',
  'uploadFailedTitle':
      'Upload failed¦日志上传失败¦アップロードに失敗しました¦Ошибка отправки¦Échec de l’envoi¦Error al subir¦업로드 실패',
  'tfaMethodCode': 'Security code¦安全码¦認証コード¦Код¦Code¦Código¦보안 코드',
  'tfaMethodSms': 'SMS¦手机验证¦SMS 認証¦SMS¦SMS¦SMS¦문자 인증',
  'tfaMethodNoTrust':
      'No trusted device¦无受信任设备¦信頼済み端末なし¦Нет доверенных¦Sans appareil¦Sin confianza¦신뢰 기기 없음',
  'tfaNoTrustedBanner':
      'No trusted device is currently online. Use SMS verification or the no-trusted-device flow.¦当前没有受信任设备在线，请通过手机号验证或无受信任设备流程信任本设备。¦オンラインの信頼済みデバイスがありません。SMS 認証または信頼済み端末なしのフローをご利用ください。¦Нет доверенных устройств в сети. Используйте SMS или процедуру без доверенного устройства.¦Aucun appareil de confiance en ligne. Utilisez la vérification SMS ou le flux sans appareil de confiance.¦No hay dispositivos de confianza en línea. Usa verificación por SMS o el flujo sin dispositivo de confianza.¦온라인 상태인 신뢰된 기기가 없습니다. SMS 인증 또는 신뢰 기기 없음 절차를 사용하세요.',
  'phoneNumber':
      'Phone number¦手机号¦電話番号¦Номер телефона¦Numéro de téléphone¦Número de teléfono¦전화번호',
  'sendCode':
      'Send code¦发送验证码¦コードを送信¦Отправить код¦Envoyer le code¦Enviar código¦인증번호 발송',
  'resendIn':
      'Resend in {seconds}s¦{seconds}秒后重发¦{seconds}秒後に再送¦Повтор через {seconds} с¦Renvoyer dans {seconds} s¦Reenviar en {seconds} s¦{seconds}초 후 재전송',
  'smsCode': 'SMS code¦短信验证码¦SMS 認証コード¦Код из SMS¦Code SMS¦Código SMS¦SMS 인증번호',
  'verifyAndLogin':
      'Verify & sign in¦验证并登录¦認証してサインイン¦Подтвердить и войти¦Vérifier et se connecter¦Verificar e iniciar sesión¦인증 후 로그인',
  'smsCodeSent':
      'Verification code sent.¦验证码已发送，请查收短信。¦認証コードを送信しました。¦Код подтверждения отправлен.¦Code de vérification envoyé.¦Código de verificación enviado.¦인증번호를 발송했습니다.',
  'phoneInvalid':
      'Invalid or unbound phone number.¦手机号格式不正确或未绑定。¦電話番号が無効か、未登録です。¦Неверный или непривязанный номер телефона.¦Numéro de téléphone invalide ou non lié.¦Número de teléfono no válido o no vinculado.¦유효하지 않거나 등록되지 않은 전화번호입니다.',
  'userInfoInvalid':
      'Invalid account credentials.¦账号或密码验证失败。¦アカウント情報が無効です。¦Неверные учётные данные.¦Identifiants de compte invalides.¦Credenciales de cuenta no válidas.¦계정 정보가 올바르지 않습니다.',
  'checkUserRole':
      'Check account role¦检测账号角色¦アカウント権限を確認¦Проверить роль аккаунта¦Vérifier le rôle du compte¦Comprobar rol de la cuenta¦계정 역할 확인',
  'checkingRole':
      'Checking account role…¦正在检测账号角色…¦アカウント権限を確認中…¦Проверка роли аккаунта…¦Vérification du rôle…¦Comprobando rol…¦계정 역할 확인 중…',
  'adminRoleNote':
      'Administrator account detected. Press the function button on the back of your box to trust this device.¦检测到管理员账号，请按下微服背面功能键以信任当前设备。¦管理者アカウントです。ボックス背面の機能ボタンを押してこのデバイスを信頼してください。¦Обнаружена учётная запись администратора. Нажмите функциональную кнопку на задней панели микросервера.¦Compte administrateur détecté. Appuyez sur le bouton de fonction à l’arrière du boîtier.¦Cuenta de administrador detectada. Pulsa el botón de función en la parte trasera del servidor.¦관리자 계정이 확인되었습니다. 이 기기를 신뢰하려면 박스 뒷면의 기능 버튼을 누르세요.',
  'pressBoxButtonWaiting':
      'Press the function button on the back of your box…¦请按下微服背面功能键…¦ボックス背面の機能ボタンを押してください…¦Нажмите функциональную кнопку на задней панели микросервера…¦Appuyez sur le bouton de fonction à l’arrière du boîtier…¦Pulsa el botón de función en la parte trasera del servidor…¦박스 뒷면의 기능 버튼을 누르세요…',
  'startButtonVerify':
      'Start button verification¦重新开始按键验证¦ボタン認証を開始¦Начать проверку кнопкой¦Démarrer la vérification¦Iniciar verificación¦버튼 인증 시작',
  'cancelVerify':
      'Cancel verification¦取消验证¦認証をキャンセル¦Отменить проверку¦Annuler la vérification¦Cancelar verificación¦인증 취소',
  'buttonVerifyTimeout':
      'Timed out waiting for button press. Please try again.¦等待按键超时，请重试。¦ボタン押下の待機がタイムアウトしました。再試行してください。¦Время ожидания нажатия истекло. Попробуйте снова.¦Délai d’attente dépassé. Veuillez réessayer.¦Se agotó el tiempo de espera. Inténtalo de nuevo.¦버튼 입력 대기 시간이 초과되었습니다. 다시 시도하세요.',
  'buttonAuthFailed':
      'Administrator verification failed.¦管理员身份校验失败。¦管理者認証に失敗しました。¦Ошибка проверки администратора.¦Échec de la vérification administrateur.¦Error de verificación de administrador.¦관리자 인증에 실패했습니다.',
  'userRoleNote':
      'Member account detected. Send an approval request to a box administrator.¦检测到普通成员账号，可向微服管理员发送新设备登录审批请求。¦一般メンバーアカウントです。管理者に承認リクエストを送信してください。¦Обнаружен обычный участник. Отправьте запрос на одобрение администратору.¦Compte membre détecté. Envoyez une demande d’approbation à un administrateur.¦Cuenta de miembro detectada. Envía una solicitud de aprobación a un administrador.¦일반 구성원 계정입니다. 박스 관리자에게 승인 요청을 보내세요.',
  'requestAdminApproval':
      'Request admin approval¦向管理员发起审批¦管理者に承認を依頼¦Запросить одобрение администратора¦Demander l’approbation¦Solicitar aprobación¦관리자 승인 요청',
  'approvalRequestSent':
      'Approval request sent. Sign in again after an administrator approves it in Messages.¦已向管理员发起审批，请等待管理员在消息中心同意后再次登录。¦承認リクエストを送信しました。管理者がメッセージで承認した後に再度サインインしてください。¦Запрос отправлен. Повторите вход после одобрения администратором в сообщениях.¦Demande envoyée. Reconnectez-vous après approbation par un administrateur.¦Solicitud enviada. Inicia sesión de nuevo cuando un administrador la apruebe en Mensajes.¦승인 요청을 보냈습니다. 관리자가 메시지 센터에서 승인한 후 다시 로그인하세요.',
  'unknownRoleError':
      'Unable to determine account role. Please try again.¦无法识别当前账号角色，请稍后重试。¦アカウント権限を特定できませんでした。¦Не удалось определить роль аккаунта.¦Impossible de déterminer le rôle du compte.¦No se pudo determinar el rol de la cuenta.¦계정 역할을 확인할 수 없습니다.',
  'operationFailed':
      'Operation failed. Please try again.¦操作失败，请重试。¦操作に失敗しました。再試行してください。¦Операция не удалась. Попробуйте снова.¦Échec de l’opération. Veuillez réessayer.¦La operación falló. Inténtalo de nuevo.¦작업에 실패했습니다. 다시 시도하세요.',
  'failedLocalDisabledBox':
      'This box is disabled.¦该微服已停用。¦このボックスは無効です。¦Этот микросервер отключён.¦Ce boîtier est désactivé.¦Este servidor está desactivado.¦이 박스는 사용 중지되었습니다.',
  'failedLocalNoSuchBox':
      'Box not found. Check the box name or ID.¦未找到该微服，请检查名称或 ID。¦ボックスが見つかりません。名前または ID を確認してください。¦Микросервер не найден. Проверьте имя или ID.¦Boîtier introuvable. Vérifiez le nom ou l’ID.¦Servidor no encontrado. Comprueba el nombre o ID.¦박스를 찾을 수 없습니다. 이름 또는 ID를 확인하세요.',
  'failedLocalConnectingTimeout':
      'Timed out connecting to the box.¦连接微服超时，请检查网络。¦ボックスへの接続がタイムアウトしました。¦Время подключения к микросерверу истекло.¦Délai de connexion au boîtier dépassé.¦Tiempo de conexión agotado.¦박스 연결 시간이 초과되었습니다.',
  'failedLocalDeviceRemoved':
      'This device was removed from the box. Sign in again.¦当前设备已被移出信任列表，请重新登录。¦このデバイスはボックスから削除されました。再度サインインしてください。¦Это устройство удалено из списка доверенных. Войдите снова.¦Cet appareil a été retiré du boîtier. Reconnectez-vous.¦Este dispositivo se eliminó del servidor. Vuelve a iniciar sesión.¦이 기기가 박스에서 제거되었습니다. 다시 로그인하세요.',
  'failedLoginHserverNotInit':
      'The box has not finished initialization.¦微服尚未完成初始化。¦ボックスの初期化が完了していません。¦Микросервер ещё не завершил инициализацию.¦Le boîtier n’a pas terminé son initialisation.¦El servidor no ha terminado de inicializarse.¦박스 초기화가 아직 완료되지 않았습니다.',
  'failedLoginInvalidPassword':
      'Incorrect username or password.¦用户名或密码错误。¦ユーザー名またはパスワードが正しくありません。¦Неверное имя пользователя или пароль.¦Nom d’utilisateur ou mot de passe incorrect.¦Usuario o contraseña incorrectos.¦사용자 이름 또는 비밀번호가 올바르지 않습니다.',
  'failedLoginTokenExpired':
      'Sign-in session expired. Please sign in again.¦登录凭证已过期，请重新登录。¦サインインの有効期限が切れました。再度サインインしてください。¦Срок действия сеанса истёк. Войдите снова.¦Session expirée. Veuillez vous reconnecter.¦La sesión expiró. Vuelve a iniciar sesión.¦로그인 세션이 만료되었습니다. 다시 로그인하세요.',
  'failedLoginMismatchBoxVersion':
      'Client and box versions are incompatible.¦客户端与微服版本不兼容。¦クライアントとボックスのバージョンに互換性がありません。¦Несовместимые версии клиента и микросервера.¦Versions du client et du boîtier incompatibles.¦Versiones de cliente y servidor incompatibles.¦클라이언트와 박스 버전이 호환되지 않습니다.',
  'failedLoginTfaRequire':
      'Two-factor authentication is required.¦需要两步验证以信任当前设备。¦二要素認証が必要です。¦Требуется двухфакторная аутентификация.¦Une authentification à deux facteurs est requise.¦Se requiere autenticación en dos pasos.¦2단계 인증이 필요합니다.',
  'failedLoginTfaFailed':
      'Invalid verification code. Check and try again.¦安全码错误，请核对后重试。¦認証コードが正しくありません。確認して再試行してください。¦Неверный код подтверждения. Проверьте и повторите.¦Code de vérification invalide. Vérifiez et réessayez.¦Código de verificación no válido. Inténtalo de nuevo.¦인증 코드가 올바르지 않습니다. 확인 후 다시 시도하세요.',
  'failedLoginTfaTimeout':
      'Verification timed out. Please sign in again.¦验证已超时，请返回重新登录。¦認証がタイムアウトしました。再度サインインしてください。¦Время подтверждения истекло. Войдите снова.¦Délai de vérification dépassé. Reconnectez-vous.¦Se agotó el tiempo de verificación. Inicia sesión de nuevo.¦인증 시간이 초과되었습니다. 다시 로그인하세요.',
  'failedLoginNoTrustedDevice':
      'No trusted device is online. Use another verification method.¦没有在线的受信任设备，请使用其他验证方式。¦オンラインの信頼済みデバイスがありません。別の認証方法を使用してください。¦Нет доверенных устройств в сети. Используйте другой способ.¦Aucun appareil de confiance en ligne. Utilisez une autre méthode.¦No hay dispositivos de confianza en línea. Usa otro método.¦온라인 상태인 신뢰된 기기가 없습니다. 다른 인증 방법을 사용하세요.',
  'failedBoxsysUnknown':
      'The box encountered a system error.¦微服系统发生未知异常。¦ボックスで不明なシステムエラーが発生しました。¦Неизвестная системная ошибка микросервера.¦Le boîtier a rencontré une erreur système.¦El servidor encontró un error del sistema.¦박스에서 알 수 없는 시스템 오류가 발생했습니다.',
  'failedBoxsysWaitingDecrypt':
      'The box data disk is waiting for decryption.¦微服数据盘正在等待解密。¦ボックスのデータディスクが復号待ちです。¦Диск данных микросервера ожидает расшифровки.¦Le disque de données du boîtier attend le déchiffrement.¦El disco de datos del servidor espera descifrado.¦박스 데이터 디스크가 복호화를 기다리고 있습니다.',
  'failedBoxsysDatadiskNotInit':
      'The box data disk is not initialized.¦微服数据盘尚未初始化。¦ボックスのデータディスクが初期化されていません。¦Диск данных микросервера не инициализирован.¦Le disque de données du boîtier n’est pas initialisé.¦El disco de datos del servidor no está inicializado.¦박스 데이터 디스크가 초기화되지 않았습니다.',
};
