import 'package:flutter/widgets.dart';

@immutable
final class LazyCatL10n {
  const LazyCatL10n({
    required this.title,
    required this.settings,
    required this.enable,
    required this.tunOffNote,
    required this.unavailable,
    required this.statusStopped,
    required this.statusStarting,
    required this.statusRunning,
    required this.statusReconnecting,
    required this.statusError,
    required this.proxyAddress,
    required this.deviceDomain,
    required this.peerId,
    required this.inboundForward,
    required this.inboundForwardNote,
    required this.addBox,
    required this.login,
    required this.boxNameOrId,
    required this.username,
    required this.password,
    required this.tfaTitle,
    required this.tfaCode,
    required this.tfaHint,
    required this.loginFailed,
    required this.boxes,
    required this.noBoxes,
    required this.defaultBox,
    required this.setDefault,
    required this.enableBox,
    required this.disableBox,
    required this.logout,
    required String logoutConfirmTemplate,
    required this.deleteBox,
    required String deleteConfirmTemplate,
    required this.boxOnline,
    required this.boxConnecting,
    required this.boxDisabled,
    required this.boxFailed,
    required this.viewLogs,
    required this.boxLogs,
    required this.copyLogs,
    required this.noLogs,
    required this.targets,
    required this.customTargets,
    required this.customTargetsHint,
    required this.refresh,
    required this.externalClientTitle,
    required this.externalClientNote,
  }) : _logoutConfirmTemplate = logoutConfirmTemplate,
       _deleteConfirmTemplate = deleteConfirmTemplate;

  final String title;
  final String settings;
  final String enable;
  final String tunOffNote;
  final String unavailable;
  final String statusStopped;
  final String statusStarting;
  final String statusRunning;
  final String statusReconnecting;
  final String statusError;
  final String proxyAddress;
  final String deviceDomain;
  final String peerId;
  final String inboundForward;
  final String inboundForwardNote;
  final String addBox;
  final String login;
  final String boxNameOrId;
  final String username;
  final String password;
  final String tfaTitle;
  final String tfaCode;
  final String tfaHint;
  final String loginFailed;
  final String boxes;
  final String noBoxes;
  final String defaultBox;
  final String setDefault;
  final String enableBox;
  final String disableBox;
  final String logout;
  final String _logoutConfirmTemplate;
  final String deleteBox;
  final String _deleteConfirmTemplate;
  final String boxOnline;
  final String boxConnecting;
  final String boxDisabled;
  final String boxFailed;
  final String viewLogs;
  final String boxLogs;
  final String copyLogs;
  final String noLogs;
  final String targets;
  final String customTargets;
  final String customTargetsHint;
  final String refresh;
  final String externalClientTitle;
  final String externalClientNote;

  String logoutConfirm(String name) =>
      _logoutConfirmTemplate.replaceAll('{name}', name);

  String deleteConfirm(String name) =>
      _deleteConfirmTemplate.replaceAll('{name}', name);

  static LazyCatL10n of(BuildContext context) =>
      forLocale(Localizations.maybeLocaleOf(context) ?? const Locale('en'));

  static LazyCatL10n forLocale(Locale locale) =>
      forLanguageCode(locale.languageCode);

  static LazyCatL10n forLanguageCode(String languageCode) {
    return switch (languageCode.toLowerCase()) {
      'zh' => _zh,
      'ja' => _ja,
      'ru' => _ru,
      'fr' => _fr,
      'es' => _es,
      'ko' => _ko,
      _ => _en,
    };
  }
}

const _en = LazyCatL10n(
  title: 'LazyCat',
  settings: 'LazyCat settings',
  enable: 'Enable LazyCat',
  tunOffNote:
      'TUN/VPN is off. Only traffic through FlClash’s proxy ports can reach LazyCat.',
  unavailable: 'LazyCat is not available in this build.',
  statusStopped: 'Stopped',
  statusStarting: 'Starting',
  statusRunning: 'Running',
  statusReconnecting: 'Reconnecting',
  statusError: 'Error',
  proxyAddress: 'Proxy address',
  deviceDomain: 'Device domain',
  peerId: 'Peer ID',
  inboundForward: 'Allow inbound local access',
  inboundForwardNote:
      'Allow peers in your box to reach local host ports (such as SSH) via this device domain.',
  addBox: 'Add box',
  login: 'Sign in to box',
  boxNameOrId: 'Box name or ID',
  username: 'Username',
  password: 'Password',
  tfaTitle: 'Two-factor authentication',
  tfaCode: 'Verification code',
  tfaHint: 'Enter the two-factor verification code to complete sign-in.',
  loginFailed: 'Sign-in failed',
  boxes: 'Configured boxes',
  noBoxes: 'No boxes configured',
  defaultBox: 'Default',
  setDefault: 'Set as default',
  enableBox: 'Enable box',
  disableBox: 'Disable box',
  logout: 'Sign out',
  logoutConfirmTemplate: 'Sign out of {name}?',
  deleteBox: 'Delete box',
  deleteConfirmTemplate: 'Delete saved configuration for {name}?',
  boxOnline: 'Online',
  boxConnecting: 'Connecting',
  boxDisabled: 'Disabled',
  boxFailed: 'Failed',
  viewLogs: 'View logs',
  boxLogs: 'Device logs',
  copyLogs: 'Copy logs',
  noLogs: 'No logs available',
  targets: 'Takeover domains & addresses',
  customTargets: 'Custom domains & addresses',
  customTargetsHint:
      'One per line or comma-separated (domains, IPv4, IPv6 & CIDR, e.g. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)',
  refresh: 'Refresh boxes',
  externalClientTitle: 'Another LazyCat client is running',
  externalClientNote:
      'Running multiple LazyCat clients increases power use and may cause web sessions to fail if bound to another device. Keep only one enabled.',
);

const _zh = LazyCatL10n(
  title: '懒猫微服',
  settings: '懒猫微服设置',
  enable: '启用懒猫微服',
  tunOffNote: '未开启 TUN/VPN 时，仅经过 FlClash 代理端口的流量可访问懒猫微服。',
  unavailable: '当前构建未包含懒猫微服组件。',
  statusStopped: '已停止',
  statusStarting: '启动中',
  statusRunning: '运行中',
  statusReconnecting: '重连中',
  statusError: '异常',
  proxyAddress: '代理地址',
  deviceDomain: '设备域名',
  peerId: '节点 ID',
  inboundForward: '允许入站访问本机服务',
  inboundForwardNote: '允许同微服其他设备通过本机设备域名访问本机监听的端口（如 SSH）。',
  addBox: '添加微服',
  login: '登录微服',
  boxNameOrId: '微服名称或 ID',
  username: '用户名',
  password: '密码',
  tfaTitle: '两步验证',
  tfaCode: '验证码',
  tfaHint: '请输入两步验证码以完成登录。',
  loginFailed: '登录失败',
  boxes: '已配置微服',
  noBoxes: '暂无已配置微服',
  defaultBox: '默认',
  setDefault: '设为默认微服',
  enableBox: '启用微服',
  disableBox: '停用微服',
  logout: '退出登录',
  logoutConfirmTemplate: '确定退出微服「{name}」的登录吗？',
  deleteBox: '删除配置',
  deleteConfirmTemplate: '确定删除微服「{name}」的配置吗？',
  boxOnline: '在线',
  boxConnecting: '连接中',
  boxDisabled: '已停用',
  boxFailed: '失败',
  viewLogs: '查看日志',
  boxLogs: '设备日志',
  copyLogs: '复制日志',
  noLogs: '暂无日志',
  targets: '接管域名和地址',
  customTargets: '自定义域名和地址',
  customTargetsHint:
      '每行一个或用逗号分隔（支持域名、IPv4/IPv6 及 CIDR，如 *.example.com, 10.0.0.0/8, fc03:1136:3800::/40）',
  refresh: '刷新微服列表',
  externalClientTitle: '检测到其他懒猫微服客户端',
  externalClientNote: '同时开启多个微服客户端会增加耗电，并可能导致网页登录态绑定到其他设备而加载异常，建议仅保留一个开启。',
);

const _ja = LazyCatL10n(
  title: 'LazyCat',
  settings: 'LazyCat 設定',
  enable: 'LazyCat を有効にする',
  tunOffNote: 'TUN/VPN がオフのため、FlClash のプロキシポート経由の通信のみ LazyCat に接続できます。',
  unavailable: 'このビルドには LazyCat コンポーネントが含まれていません。',
  statusStopped: '停止中',
  statusStarting: '起動中',
  statusRunning: '実行中',
  statusReconnecting: '再接続中',
  statusError: 'エラー',
  proxyAddress: 'プロキシアドレス',
  deviceDomain: 'デバイスドメイン',
  peerId: 'ピア ID',
  inboundForward: 'ローカルサービスへの着信を許可',
  inboundForwardNote:
      '同じボックス内の他デバイスから、このデバイスドメイン経由で SSH などのローカルポートへ接続できるようにします。',
  addBox: 'ボックスを追加',
  login: 'ボックスにサインイン',
  boxNameOrId: 'ボックス名または ID',
  username: 'ユーザー名',
  password: 'パスワード',
  tfaTitle: '二要素認証',
  tfaCode: '認証コード',
  tfaHint: 'サインインを完了するには二要素認証コードを入力してください。',
  loginFailed: 'サインインに失敗しました',
  boxes: '構成済みボックス',
  noBoxes: '構成済みのボックスはありません',
  defaultBox: 'デフォルト',
  setDefault: 'デフォルトに設定',
  enableBox: 'ボックスを有効にする',
  disableBox: 'ボックスを無効にする',
  logout: 'サインアウト',
  logoutConfirmTemplate: '{name} からサインアウトしますか？',
  deleteBox: 'ボックスを削除',
  deleteConfirmTemplate: '{name} の保存済み設定を削除しますか？',
  boxOnline: 'オンライン',
  boxConnecting: '接続中',
  boxDisabled: '無効',
  boxFailed: '失敗',
  viewLogs: 'ログを表示',
  boxLogs: 'デバイスログ',
  copyLogs: 'ログをコピー',
  noLogs: 'ログはありません',
  targets: '対象ドメインとアドレス',
  customTargets: 'カスタムドメインとアドレス',
  customTargetsHint:
      '1行に1つ、またはカンマ区切り（ドメイン、IPv4/IPv6、CIDR に対応。例: *.example.com, 10.0.0.0/8, fc03:1136:3800::/40）',
  refresh: 'ボックスを更新',
  externalClientTitle: '別の LazyCat クライアントが実行中です',
  externalClientNote:
      '複数の LazyCat クライアントを同時に有効にすると消費電力が増え、別デバイスに紐づいた Web セッションが読み込み失敗する場合があります。1 つだけ有効にすることをおすすめします。',
);

const _ru = LazyCatL10n(
  title: 'LazyCat',
  settings: 'Настройки LazyCat',
  enable: 'Включить LazyCat',
  tunOffNote:
      'TUN/VPN отключён. К LazyCat сможет подключаться только трафик через прокси-порты FlClash.',
  unavailable: 'Компонент LazyCat недоступен в этой сборке.',
  statusStopped: 'Остановлено',
  statusStarting: 'Запуск',
  statusRunning: 'Работает',
  statusReconnecting: 'Переподключение',
  statusError: 'Ошибка',
  proxyAddress: 'Адрес прокси',
  deviceDomain: 'Домен устройства',
  peerId: 'ID узла',
  inboundForward: 'Разрешить входящий доступ к локальным службам',
  inboundForwardNote:
      'Позволяет другим устройствам вашего микросервера подключаться к локальным портам (например, SSH) по домену этого устройства.',
  addBox: 'Добавить микросервер',
  login: 'Войти в микросервер',
  boxNameOrId: 'Имя или ID микросервера',
  username: 'Имя пользователя',
  password: 'Пароль',
  tfaTitle: 'Двухфакторная аутентификация',
  tfaCode: 'Код подтверждения',
  tfaHint: 'Введите код двухфакторной аутентификации для завершения входа.',
  loginFailed: 'Ошибка входа',
  boxes: 'Настроенные микросерверы',
  noBoxes: 'Нет настроенных микросерверов',
  defaultBox: 'По умолчанию',
  setDefault: 'Сделать основным',
  enableBox: 'Включить микросервер',
  disableBox: 'Отключить микросервер',
  logout: 'Выйти',
  logoutConfirmTemplate: 'Выйти из {name}?',
  deleteBox: 'Удалить микросервер',
  deleteConfirmTemplate: 'Удалить сохранённую конфигурацию для {name}?',
  boxOnline: 'В сети',
  boxConnecting: 'Подключение',
  boxDisabled: 'Отключён',
  boxFailed: 'Ошибка',
  viewLogs: 'Просмотр логов',
  boxLogs: 'Логи устройства',
  copyLogs: 'Копировать логи',
  noLogs: 'Нет доступных логов',
  targets: 'Перехватываемые домены и адреса',
  customTargets: 'Пользовательские домены и адреса',
  customTargetsHint:
      'По одному в строке или через запятую (домены, IPv4/IPv6 и CIDR, напр. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)',
  refresh: 'Обновить список',
  externalClientTitle: 'Запущен другой клиент LazyCat',
  externalClientNote:
      'Одновременная работа нескольких клиентов LazyCat увеличивает расход заряда и может вызывать ошибки загрузки веб-сессий, привязанных к другому устройству. Рекомендуется оставить включённым только один.',
);

const _fr = LazyCatL10n(
  title: 'LazyCat',
  settings: 'Réglages LazyCat',
  enable: 'Activer LazyCat',
  tunOffNote:
      'TUN/VPN est désactivé. Seul le trafic passant par les ports proxy de FlClash peut joindre LazyCat.',
  unavailable: 'LazyCat n’est pas disponible dans cette version.',
  statusStopped: 'Arrêté',
  statusStarting: 'Démarrage',
  statusRunning: 'En cours',
  statusReconnecting: 'Reconnexion',
  statusError: 'Erreur',
  proxyAddress: 'Adresse du proxy',
  deviceDomain: 'Domaine de l’appareil',
  peerId: 'Identifiant du pair',
  inboundForward: 'Autoriser l’accès entrant local',
  inboundForwardNote:
      'Permet aux autres appareils du boîtier d’accéder aux ports locaux (comme SSH) via ce domaine.',
  addBox: 'Ajouter un boîtier',
  login: 'Se connecter au boîtier',
  boxNameOrId: 'Nom ou ID du boîtier',
  username: 'Nom d’utilisateur',
  password: 'Mot de passe',
  tfaTitle: 'Authentification à deux facteurs',
  tfaCode: 'Code de vérification',
  tfaHint:
      'Saisissez le code de vérification à deux facteurs pour terminer la connexion.',
  loginFailed: 'Échec de la connexion',
  boxes: 'Boîtiers configurés',
  noBoxes: 'Aucun boîtier configuré',
  defaultBox: 'Par défaut',
  setDefault: 'Définir par défaut',
  enableBox: 'Activer le boîtier',
  disableBox: 'Désactiver le boîtier',
  logout: 'Se déconnecter',
  logoutConfirmTemplate: 'Se déconnecter de {name} ?',
  deleteBox: 'Supprimer le boîtier',
  deleteConfirmTemplate: 'Supprimer la configuration enregistrée pour {name} ?',
  boxOnline: 'En ligne',
  boxConnecting: 'Connexion',
  boxDisabled: 'Désactivé',
  boxFailed: 'Échec',
  viewLogs: 'Voir les journaux',
  boxLogs: 'Journaux de l’appareil',
  copyLogs: 'Copier les journaux',
  noLogs: 'Aucun journal disponible',
  targets: 'Domaines et adresses interceptés',
  customTargets: 'Domaines et adresses personnalisés',
  customTargetsHint:
      'Un par ligne ou séparés par des virgules (domaines, IPv4/IPv6 et CIDR, ex. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)',
  refresh: 'Actualiser les boîtiers',
  externalClientTitle: "Un autre client LazyCat est en cours d'exécution",
  externalClientNote:
      "Exécuter plusieurs clients LazyCat augmente la consommation et peut bloquer les sessions web liées à un autre appareil. N'en laissez qu'un seul activé.",
);

const _es = LazyCatL10n(
  title: 'LazyCat',
  settings: 'Ajustes de LazyCat',
  enable: 'Activar LazyCat',
  tunOffNote:
      'TUN/VPN está desactivado. Solo el tráfico que pasa por los puertos proxy de FlClash puede acceder a LazyCat.',
  unavailable: 'LazyCat no está disponible en esta compilación.',
  statusStopped: 'Detenido',
  statusStarting: 'Iniciando',
  statusRunning: 'En ejecución',
  statusReconnecting: 'Reconectando',
  statusError: 'Error',
  proxyAddress: 'Dirección del proxy',
  deviceDomain: 'Dominio del dispositivo',
  peerId: 'ID de nodo',
  inboundForward: 'Permitir acceso entrante local',
  inboundForwardNote:
      'Permite que otros dispositivos de tu servidor accedan a los puertos locales (como SSH) mediante este dominio.',
  addBox: 'Añadir servidor',
  login: 'Iniciar sesión en servidor',
  boxNameOrId: 'Nombre o ID del servidor',
  username: 'Usuario',
  password: 'Contraseña',
  tfaTitle: 'Autenticación en dos pasos',
  tfaCode: 'Código de verificación',
  tfaHint:
      'Introduce el código de verificación en dos pasos para completar el inicio de sesión.',
  loginFailed: 'Error al iniciar sesión',
  boxes: 'Servidores configurados',
  noBoxes: 'No hay servidores configurados',
  defaultBox: 'Predeterminado',
  setDefault: 'Establecer como predeterminado',
  enableBox: 'Activar servidor',
  disableBox: 'Desactivar servidor',
  logout: 'Cerrar sesión',
  logoutConfirmTemplate: '¿Cerrar sesión de {name}?',
  deleteBox: 'Eliminar servidor',
  deleteConfirmTemplate: '¿Eliminar la configuración guardada de {name}?',
  boxOnline: 'En línea',
  boxConnecting: 'Conectando',
  boxDisabled: 'Desactivado',
  boxFailed: 'Fallido',
  viewLogs: 'Ver registros',
  boxLogs: 'Registros del dispositivo',
  copyLogs: 'Copiar registros',
  noLogs: 'No hay registros disponibles',
  targets: 'Dominios y direcciones interceptados',
  customTargets: 'Dominios y direcciones personalizados',
  customTargetsHint:
      'Uno por línea o separados por comas (dominios, IPv4/IPv6 y CIDR, p. ej. *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)',
  refresh: 'Actualizar servidores',
  externalClientTitle: 'Hay otro cliente de LazyCat en ejecución',
  externalClientNote:
      'Ejecutar varios clientes de LazyCat aumenta el consumo y puede hacer que las sesiones web fallen si están vinculadas a otro dispositivo. Mantén solo uno activado.',
);

const _ko = LazyCatL10n(
  title: 'LazyCat',
  settings: 'LazyCat 설정',
  enable: 'LazyCat 사용',
  tunOffNote: 'TUN/VPN이 꺼져 있습니다. FlClash 프록시 포트를 거치는 트래픽만 LazyCat에 연결할 수 있습니다.',
  unavailable: '이 빌드에는 LazyCat 구성 요소가 포함되어 있지 않습니다.',
  statusStopped: '중지됨',
  statusStarting: '시작 중',
  statusRunning: '실행 중',
  statusReconnecting: '다시 연결 중',
  statusError: '오류',
  proxyAddress: '프록시 주소',
  deviceDomain: '기기 도메인',
  peerId: '피어 ID',
  inboundForward: '로컬 서비스 인바운드 접근 허용',
  inboundForwardNote:
      '같은 박스의 다른 기기가 이 기기 도메인을 통해 SSH 등 로컬 포트에 접속할 수 있도록 허용합니다.',
  addBox: '박스 추가',
  login: '박스 로그인',
  boxNameOrId: '박스 이름 또는 ID',
  username: '사용자 이름',
  password: '비밀번호',
  tfaTitle: '2단계 인증',
  tfaCode: '인증 코드',
  tfaHint: '로그인을 완료하려면 2단계 인증 코드를 입력하세요.',
  loginFailed: '로그인 실패',
  boxes: '구성된 박스',
  noBoxes: '구성된 박스가 없습니다',
  defaultBox: '기본',
  setDefault: '기본 박스로 설정',
  enableBox: '박스 사용',
  disableBox: '박스 사용 중지',
  logout: '로그아웃',
  logoutConfirmTemplate: '{name}에서 로그아웃하시겠습니까?',
  deleteBox: '박스 삭제',
  deleteConfirmTemplate: '{name}의 저장된 구성을 삭제하시겠습니까?',
  boxOnline: '온라인',
  boxConnecting: '연결 중',
  boxDisabled: '사용 중지됨',
  boxFailed: '실패',
  viewLogs: '로그 보기',
  boxLogs: '기기 로그',
  copyLogs: '로그 복사',
  noLogs: '사용 가능한 로그가 없습니다',
  targets: '가로챌 도메인 및 주소',
  customTargets: '사용자 지정 도메인 및 주소',
  customTargetsHint:
      '한 줄에 하나씩 또는 쉼표로 구분하여 입력(도메인, IPv4/IPv6 및 CIDR 지원. 예: *.example.com, 10.0.0.0/8, fc03:1136:3800::/40)',
  refresh: '박스 목록 새로고침',
  externalClientTitle: '다른 LazyCat 클라이언트가 실행 중입니다',
  externalClientNote:
      '여러 LazyCat 클라이언트를 동시에 켜면 배터리 소모가 늘고 다른 기기에 연결된 웹 세션이 로드되지 않을 수 있습니다. 하나만 켜 두는 것을 권장합니다.',
);
