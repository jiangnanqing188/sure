// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Sure 记账';

  @override
  String get commonCancel => '取消';

  @override
  String get commonSave => '保存';

  @override
  String get commonTryAgain => '重试';

  @override
  String get commonDelete => '删除';

  @override
  String get commonAll => '全部';

  @override
  String get commonRefresh => '刷新';

  @override
  String get commonClose => '关闭';

  @override
  String get commonUndo => '撤销';

  @override
  String get chatSuggestionNetWorth => '我现在的净资产是多少？';

  @override
  String get chatSuggestionSpending => '我这个月的支出有什么变化？';

  @override
  String get chatSuggestionSavings => '我怎么提高储蓄率？';

  @override
  String get chatSuggestionExpenses => '最近我最大的支出有哪些？';

  @override
  String get loginEmailLabel => '邮箱';

  @override
  String get loginEmailRequired => '请输入邮箱';

  @override
  String get loginEmailInvalid => '请输入有效的邮箱地址';

  @override
  String get loginPasswordLabel => '密码';

  @override
  String get loginPasswordRequired => '请输入密码';

  @override
  String get loginSignIn => '登录';

  @override
  String get loginSignInWithGoogle => '使用 Google 登录';

  @override
  String get loginMfaLabel => '验证码';

  @override
  String get loginApiKeyLabel => 'API 密钥';

  @override
  String get navHome => '总览';

  @override
  String get navIntro => '引导';

  @override
  String get navAssistant => '助手';

  @override
  String get navMore => '更多';

  @override
  String get dashboardSyncError => '同步失败';

  @override
  String get dashboardSyncFailed => '同步失败，请重试。';

  @override
  String get dashboardRefreshing => '正在刷新账户…';

  @override
  String get dashboardAccountsUpdated => '账户已更新';

  @override
  String get dashboardSyncing => '正在从服务器同步数据…';

  @override
  String get dashboardSynced => '已同步';

  @override
  String get dashboardErrorLoadingAccounts => '账户加载失败';

  @override
  String get dashboardNoAccounts => '还没有账户';

  @override
  String get dashboardNoAccountsSubtitle => '在网页端添加账户后即可在这里看到。';

  @override
  String get dashboardFilterEmpty => '当前筛选下没有账户';

  @override
  String get chatListTitle => '对话';

  @override
  String get chatListNewChat => '新建对话';

  @override
  String get chatListEmpty => '还没有对话';

  @override
  String get chatListEmptySubtitle => '和你的 AI 助手聊一聊';

  @override
  String get chatListDeleteTitle => '删除对话';

  @override
  String get chatConversationNewTitle => '新对话';

  @override
  String get chatConversationMessageHint => '问点关于你财务的问题…';

  @override
  String chatConversationGreetingWithName(String firstName) {
    return '你好 $firstName，需要我做什么？';
  }

  @override
  String get chatConversationGreetingNoName => '你好，需要我做什么？';

  @override
  String get transactionFormNewTitle => '新建账单';

  @override
  String get transactionFormTypeLabel => '类型';

  @override
  String get transactionFormTypeExpense => '支出';

  @override
  String get transactionFormTypeIncome => '收入';

  @override
  String get transactionFormAmountLabel => '金额';

  @override
  String get transactionFormAmountRequired => '请输入金额';

  @override
  String get transactionFormAmountInvalid => '请输入有效金额';

  @override
  String get transactionFormDateLabel => '日期';

  @override
  String get transactionFormNameLabel => '名称';

  @override
  String get transactionFormCategoryLabel => '分类';

  @override
  String get transactionEditTitle => '编辑账单';

  @override
  String get transactionEditNameLabel => '名称';

  @override
  String get transactionEditNameRequired => '请输入名称';

  @override
  String get transactionEditNotesLabel => '备注';

  @override
  String get transactionEditCategoryLabel => '分类';

  @override
  String get transactionEditMerchantLabel => '商户';

  @override
  String get transactionEditTagsLabel => '标签';

  @override
  String get transactionEditSaving => '保存中…';

  @override
  String get transactionsListDeleteTitle => '删除账单';

  @override
  String transactionsListDeleteSingleContent(String name) {
    return '确定删除「$name」？';
  }

  @override
  String get transactionsListDeleteMultiTitle => '删除账单';

  @override
  String get transactionsListDeleteMultiContent => '确定删除选中的账单？';

  @override
  String get transactionsListEmpty => '没有账单';

  @override
  String get transactionsListAuthFailed => '认证失败，请重新登录';

  @override
  String get transactionsListNoTransactionsYet => '还没有账单';

  @override
  String get transactionsListEmptyAddFirst => '点击 + 添加第一笔账单';

  @override
  String get transactionsListNoCategoryMatch => '该分类下没有账单';

  @override
  String get transactionsListRetry => '重试';

  @override
  String get transactionsListDeletedSuccess => '账单已删除';

  @override
  String get transactionsListSingleDeleteFailed => '删除账单失败';

  @override
  String transactionsListDeletedMulti(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已删除 $count 笔账单',
    );
    return '$_temp0';
  }

  @override
  String get transactionsListDeleteFailed => '删除账单失败';

  @override
  String get transactionsListDeleteNoToken => '删除失败：缺少访问令牌';

  @override
  String get transactionsListUndoTitle => '撤销账单';

  @override
  String get transactionsListUndoRemovePending => '移除这笔待同步账单？';

  @override
  String get transactionsListUndoRestoreConfirm => '恢复这笔账单？';

  @override
  String get transactionsListUndoPendingRemoved => '待同步账单已移除';

  @override
  String get transactionsListUndoRestored => '账单已恢复';

  @override
  String get transactionsListUndoFailed => '撤销账单失败';

  @override
  String get settingsSectionDisplay => '显示';

  @override
  String get settingsSectionConnection => '连接';

  @override
  String get settingsSectionDataManagement => '数据管理';

  @override
  String get settingsSectionSecurity => '安全';

  @override
  String get settingsSectionDangerZone => '危险操作';

  @override
  String get settingsThemeLabel => '主题';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsProxyHeadersLabel => '自定义代理请求头';

  @override
  String get settingsPrivacyHideAmountsLabel => '隐藏金额';

  @override
  String get settingsPrivacyHideAmountsContent => '在应用内遮盖所有金额';

  @override
  String get settingsBiometricLabel => '生物识别锁';

  @override
  String get settingsBiometricEnable => '启用生物识别锁？';

  @override
  String get settingsBiometricEnableContent => '恢复应用时需要生物识别验证。';

  @override
  String get settingsCheckForUpdates => '检查更新';

  @override
  String get settingsUpdateAvailableTitle => '有可用更新';

  @override
  String settingsUpdateAvailableContent(String version) {
    return '版本 $version 已可用，现在更新？';
  }

  @override
  String get settingsUpdateNewerVersionFallback => '更新版本';

  @override
  String get settingsUpdateNow => '立即更新';

  @override
  String get settingsNoUpdateAvailable => '已是最新版本。';

  @override
  String get settingsUpdateError => '检查更新失败。';

  @override
  String get settingsClearDataTitle => '清除所有数据';

  @override
  String get settingsClearDataContent => '将移除本机缓存的所有数据，服务器上的数据不受影响。';

  @override
  String get settingsClearData => '清除数据';

  @override
  String get settingsClearDataSuccess => '本机数据已清除';

  @override
  String get settingsDeleteAccountTitle => '删除账户';

  @override
  String get settingsDeleteAccount => '删除账户';

  @override
  String get settingsSignOutTitle => '退出登录';

  @override
  String get settingsSignOutContent => '确定退出登录？';

  @override
  String get settingsSignOut => '退出登录';

  @override
  String get settingsDebugLogs => '调试日志';

  @override
  String get ssoOnboardingTitle => '关联你的账户';

  @override
  String get ssoOnboardingTabLink => '关联已有账户';

  @override
  String get ssoOnboardingTabCreate => '新建账户';

  @override
  String get ssoOnboardingFirstNameLabel => '名';

  @override
  String get ssoOnboardingLastNameLabel => '姓';

  @override
  String get ssoOnboardingLinkButton => '关联账户';

  @override
  String get ssoOnboardingCreateButton => '创建账户';

  @override
  String get ssoOnboardingAcceptInvitation => '接受邀请';

  @override
  String get calendarTitle => '账户日历';

  @override
  String get calendarAccountTypeSection => '账户类型';

  @override
  String get calendarSegmentAssets => '资产';

  @override
  String get calendarSegmentLiabilities => '负债';

  @override
  String get calendarSelectAccount => '选择账户';

  @override
  String get calendarMonthlyChange => '本月变动';

  @override
  String get calendarNoTransactions => '这一天没有账单';

  @override
  String get moreCalendar => '账户日历';

  @override
  String get moreCalendarSubtitle => '按月查看各账户余额变动';

  @override
  String get moreRecentTransactions => '最近账单';

  @override
  String get moreRecentTransactionsSubtitle => '查看所有账户的最近账单';

  @override
  String get biometricTitle => '应用已锁定';

  @override
  String get biometricSubtitle => '验证后继续';

  @override
  String get biometricUnlock => '解锁';

  @override
  String get biometricAuthenticating => '验证中…';

  @override
  String get biometricLogOut => '退出登录';

  @override
  String get backendConfigTitle => '服务器配置';

  @override
  String get backendConfigSubtitle => '修改 Sure 服务器地址';

  @override
  String get backendConfigExampleUrlsLabel => '示例地址';

  @override
  String get backendConfigUrlLabel => 'Sure 服务器地址';

  @override
  String get backendConfigUrlHint => 'https://app.sure.am';

  @override
  String get backendConfigProxyHeadersLabel => '自定义代理请求头';

  @override
  String get backendConfigProxyHeadersSubtitle => '反向代理或鉴权网关的可选请求头';

  @override
  String backendConfigProxyHeadersCount(int count) {
    return '已配置 $count 个';
  }

  @override
  String get backendConfigTesting => '测试中…';

  @override
  String get backendConfigTestButton => '测试连接';

  @override
  String get backendConfigContinueButton => '继续';

  @override
  String get backendConfigChangeHint => '之后可以随时在设置里修改。';

  @override
  String get recentTransactionsTitle => '最近账单';

  @override
  String get recentTransactionsEmpty => '没有账单';

  @override
  String get recentTransactionsDisplayLimit => '显示条数';

  @override
  String recentTransactionsShowN(int count) {
    return '显示 $count 条';
  }

  @override
  String get recentTransactionsPullToRefresh => '下拉刷新';

  @override
  String get logViewerTitle => '调试日志';

  @override
  String get logViewerFilterAll => '全部';

  @override
  String get logViewerFilterInfo => '信息';

  @override
  String get logViewerFilterWarning => '警告';

  @override
  String get logViewerFilterError => '错误';

  @override
  String get logViewerFilterDebug => '调试';

  @override
  String get logViewerAutoScrollEnable => '开启自动滚动';

  @override
  String get logViewerAutoScrollDisable => '关闭自动滚动';

  @override
  String get logViewerCopyLogs => '复制日志';

  @override
  String get logViewerClearLogs => '清空日志';

  @override
  String get logViewerLogsCopied => '日志已复制';

  @override
  String get logViewerEmpty => '暂无日志';

  @override
  String get connectivityOffline => '当前离线';

  @override
  String connectivityPendingSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 笔账单待同步',
    );
    return '$_temp0';
  }

  @override
  String get connectivitySyncNow => '立即同步';

  @override
  String get proxyHeadersAddHeader => '添加请求头';

  @override
  String get proxyHeadersNameLabel => '请求头名称';

  @override
  String get proxyHeadersNameHint => 'X-Auth-Token';

  @override
  String get proxyHeadersValueLabel => '请求头值';

  @override
  String get proxyHeadersRemove => '移除请求头';

  @override
  String get accountDetailRefreshTooltip => '刷新账户详情';

  @override
  String get accountDetailRecentBalanceHistory => '近期余额变动';

  @override
  String get accountDetailTopHoldings => '主要持仓';

  @override
  String get accountDetailHoldingFallback => '持仓';

  @override
  String accountDetailCashChip(String amount) {
    return '现金 $amount';
  }

  @override
  String get biometricLockFailedRetry => '验证失败，点击解锁重试。';

  @override
  String get settingsBiometricVerifyReason => '验证生物识别以启用应用锁';

  @override
  String get settingsBiometricFailed => '生物识别验证失败。';

  @override
  String get settingsUpdateOpenStoreError => '无法打开商店链接';

  @override
  String get settingsClearDataFailed => '清除本机数据失败。';

  @override
  String get settingsClearDataSuccessDetailed => '本机数据已清除，下拉刷新可从服务器重新同步。';

  @override
  String get settingsContactOpenLinkError => '无法打开链接';

  @override
  String get settingsResetAccountContent =>
      '重置账户会删除你的全部账户、分类、商户、标签等数据，但保留用户账户本身。\n\n此操作不可撤销，确定继续？';

  @override
  String get settingsResetAccount => '重置账户';

  @override
  String get settingsResetAccountInitiated => '账户重置已开始，可能需要一点时间。';

  @override
  String get settingsResetAccountFailed => '重置账户失败';

  @override
  String get settingsDeleteAccountConfirmContent =>
      '删除账户会永久移除你的所有数据且不可撤销。\n\n确定删除账户？';

  @override
  String get settingsDeleteAccountFailed => '删除账户失败';

  @override
  String get settingsProxyHeadersNote =>
      '请求头由应用随 API 请求发送，外部浏览器中的 SSO 页面可能收不到。';

  @override
  String get settingsProxyHeadersSaved => '自定义请求头已保存';

  @override
  String get settingsProxyHeadersSaveFailed => '保存自定义请求头失败。';

  @override
  String settingsAppVersion(String version) {
    return '应用版本：$version';
  }

  @override
  String get settingsCheckForUpdatesSubtitle => '查看是否有新版本';

  @override
  String get settingsContactUs => '联系我们';

  @override
  String get settingsDebugLogsSemantics => '打开调试日志';

  @override
  String get settingsDebugLogsSubtitle => '查看应用诊断日志';

  @override
  String get settingsGroupByAccountType => '按账户类型分组';

  @override
  String get settingsGroupByAccountTypeSubtitle => '按类型（加密货币、银行等）分组显示账户';

  @override
  String get settingsProxyHeadersTileTitle => '自定义代理请求头';

  @override
  String get settingsProxyHeadersTileSubtitleEmpty => '反向代理或鉴权网关的可选请求头';

  @override
  String settingsProxyHeadersTileSubtitleCount(int count) {
    return '已配置 $count 个';
  }

  @override
  String get settingsClearDataTileSubtitle => '移除所有缓存的账单与账户';

  @override
  String get settingsResetAccountTileSubtitle => '删除全部账户、分类、商户和标签，但保留用户账户';

  @override
  String get settingsDeleteAccountTileSubtitle => '永久移除你的所有数据，不可撤销。';

  @override
  String get settingsUserFallback => '用户';

  @override
  String chatListDeleteMultiContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '删除 $count 个对话？此操作不可撤销。',
    );
    return '$_temp0';
  }

  @override
  String get chatListDeletedSuccess => '对话已删除';

  @override
  String get chatListDeleteFailed => '删除对话失败';

  @override
  String get chatListIncomplete => '部分对话可能缺失，列表未加载完成。';

  @override
  String get chatListError => '加载对话失败';

  @override
  String get chatListJustNow => '刚刚';

  @override
  String chatListDeleteSingleContent(String title) {
    return '确定删除「$title」？';
  }

  @override
  String get loginSignUpOpenError => '无法打开注册页面';

  @override
  String get loginApiKeyDialogTitle => 'API 密钥登录';

  @override
  String get loginApiKeyDialogBody => '输入 API 密钥以登录。';

  @override
  String get loginApiKeyInvalid => 'API 密钥无效';

  @override
  String get loginApiKeySignIn => '登录';

  @override
  String get loginDemoOrSignUpPrefix => '演示账户或';

  @override
  String get loginSignUpLink => '注册';

  @override
  String get loginSignUpSuffix => '！';

  @override
  String get loginMfaInfo => '已启用两步验证，请输入验证码。';

  @override
  String get loginMfaCodeRequired => '请输入验证码';

  @override
  String get loginOrDivider => '或';

  @override
  String get loginServerUrlHeading => 'Sure 服务器地址：';

  @override
  String get loginApiKeyLoginButton => 'API 密钥登录';

  @override
  String get loginBackendSettingsTooltip => '服务器设置';

  @override
  String get transactionEditSessionExpired => '会话已过期，请重新登录。';

  @override
  String get transactionEditUpdated => '账单已更新';

  @override
  String get transactionEditUpdateFailed => '更新账单失败';

  @override
  String transactionEditNameMaxLength(int max) {
    return '名称不能超过 $max 个字符';
  }

  @override
  String get transactionEditNameInvalidChars => '名称包含不支持的字符';

  @override
  String transactionEditNotesMaxLength(int max) {
    return '备注不能超过 $max 个字符';
  }

  @override
  String get transactionEditNotesInvalidChars => '备注包含不支持的字符';

  @override
  String get transactionEditNoCategory => '无分类';

  @override
  String get transactionEditCurrentCategory => '当前分类';

  @override
  String get transactionEditNoMerchant => '无商户';

  @override
  String get transactionEditCurrentMerchant => '当前商户';

  @override
  String get transactionEditNoTags => '暂无标签';

  @override
  String get transactionEditUnknownTag => '未知标签';

  @override
  String get transactionEditSyncedOnly => '只能在移动端编辑已同步的账单。';

  @override
  String get transactionEditCategoryHelper => '选择替换的分类';

  @override
  String get transactionEditMerchantHelper => '选择替换的商户';

  @override
  String get transactionFormSessionExpired => '会话已过期，请重新登录。';

  @override
  String get transactionFormAmountRequiredPrompt => '请输入金额';

  @override
  String get transactionFormAmountInvalidNumber => '请输入有效数字';

  @override
  String get transactionFormAmountTooSmall => '金额必须大于 0';

  @override
  String get transactionFormCreateSuccessOnline => '账单创建成功';

  @override
  String get transactionFormCreateSuccessOffline => '账单已保存（联网后同步）';

  @override
  String get transactionFormCreateFailed => '创建账单失败';

  @override
  String transactionFormGenericError(String error) {
    return '错误：$error';
  }

  @override
  String get transactionFormLess => '收起';

  @override
  String get transactionFormMore => '展开';

  @override
  String get transactionFormDateHelper => '可选（默认今天）';

  @override
  String get transactionFormNameHelper => '可选（默认 SureApp）';

  @override
  String get transactionFormCategoryLoading => '正在加载分类…';

  @override
  String get transactionFormCategoryHelper => '可选';

  @override
  String get transactionFormNoCategory => '无分类';

  @override
  String get transactionFormCreateButton => '创建账单';

  @override
  String get transactionFormAmountHelper => '必填';

  @override
  String get logViewerClearConfirm => '确定清空所有日志？';

  @override
  String get logViewerClear => '清空';

  @override
  String get chatConversationEditTitle => '编辑标题';

  @override
  String get chatConversationTitleLabel => '对话标题';

  @override
  String get chatConversationRefreshTooltip => '刷新';

  @override
  String get chatConversationLoadError => '加载对话失败';

  @override
  String get navEnableAiChatTitle => '开启 AI 对话？';

  @override
  String get navEnableAiChatContent => '你的账户设置中已关闭 AI 对话，现在开启吗？';

  @override
  String get navEnableAiChatNotNow => '暂不开启';

  @override
  String get navEnableAiChatConfirm => '开启 AI';

  @override
  String get navEnableAiChatFailed => '暂时无法开启 AI。';

  @override
  String get transactionsListEditTooltip => '编辑账单';

  @override
  String get connectivitySignInToSync => '请登录后同步账单';

  @override
  String get connectivitySyncSuccess => '账单同步成功';

  @override
  String get connectivitySyncFailed => '同步账单失败，请重试。';

  @override
  String get connectivityAuthFailed => '认证失败，请重试。';

  @override
  String ssoOnboardingSignedInAs(String email) {
    return '已登录为 $email';
  }

  @override
  String get ssoOnboardingGoogleVerified => 'Google 账户已验证';

  @override
  String get ssoOnboardingLinkCredentialsNote => '输入已有账户的登录信息以关联 Google 登录。';

  @override
  String get ssoOnboardingPendingInvitationNote => '你有一个待处理的邀请，接受后即可加入现有家庭。';

  @override
  String get ssoOnboardingCreateIdentityNote => '使用你的 Google 身份创建一个新账户。';

  @override
  String get ssoOnboardingFirstNameRequired => '请输入名';

  @override
  String get ssoOnboardingLastNameRequired => '请输入姓';

  @override
  String get backendConfigTimeout => '连接超时，请检查地址后重试。';

  @override
  String get backendConfigSuccess => '连接成功！';

  @override
  String backendConfigServerError(int code) {
    return '服务器返回状态 $code，请确认这是 Sure 后端。';
  }

  @override
  String backendConfigConnectionFailed(String error) {
    return '连接失败：$error';
  }

  @override
  String backendConfigSaveFailed(String error) {
    return '保存地址失败：$error';
  }

  @override
  String get backendConfigUrlRequired => '请输入后端地址';

  @override
  String get backendConfigUrlScheme => '地址必须以 http:// 或 https:// 开头';

  @override
  String get backendConfigUrlInvalid => '请输入有效地址';

  @override
  String get backendConfigHeadersHelp =>
      '请求头由应用随 API 请求发送，外部浏览器中的 SSO 页面可能收不到。';

  @override
  String get recentTransactionsUnknownAccount => '未知账户';

  @override
  String get accountDetailUnavailable => '账户详情暂时不可用';

  @override
  String chatListMinutesAgo(int minutes) {
    return '$minutes 分钟前';
  }

  @override
  String chatListHoursAgo(int hours) {
    return '$hours 小时前';
  }

  @override
  String chatListDaysAgo(int days) {
    return '$days 天前';
  }

  @override
  String get chatConversationStartFailed => '创建对话失败，请重试。';

  @override
  String get moreBudgets => '预算';

  @override
  String get moreBudgetsSubtitle => '按分类对比预算与实际支出';

  @override
  String get budgetsTitle => '预算';

  @override
  String get budgetsPreviousMonth => '上个月';

  @override
  String get budgetsNextMonth => '下个月';

  @override
  String get budgetsBudgeted => '预算';

  @override
  String get budgetsActual => '实际';

  @override
  String get budgetsRemaining => '剩余';

  @override
  String get budgetsIncome => '收入';

  @override
  String budgetsExpectedIncome(String amount) {
    return '预计 $amount';
  }

  @override
  String budgetsOfAmount(String amount) {
    return '共 $amount';
  }

  @override
  String budgetsAmountLeft(String amount) {
    return '剩余 $amount';
  }

  @override
  String budgetsOverBy(String amount) {
    return '超出 $amount';
  }

  @override
  String budgetsRolledOver(String amount) {
    return '结转 +$amount';
  }

  @override
  String get budgetsSharedBudget => '共享预算';

  @override
  String get budgetsNoLimit => '未设预算';

  @override
  String get budgetsCategoriesTitle => '分类';

  @override
  String budgetsFilterOverBudget(int count) {
    return '超预算（$count）';
  }

  @override
  String get budgetsOverBudget => '已超预算';

  @override
  String get budgetsNearLimit => '接近上限';

  @override
  String budgetsBudgetNumber(int number) {
    return '预算 $number';
  }

  @override
  String budgetsNoBudgetTitle(String month) {
    return '$month没有预算';
  }

  @override
  String get budgetsNoBudgetMessage => '预算需要在 Sure 网页端创建，请在那里为本月设置预算。';

  @override
  String get budgetsNotSetUpMessage => '本月还没有设置支出上限，请在 Sure 网页端设置。';

  @override
  String get budgetsNoCategories => '本月没有预算分类或支出。';

  @override
  String get budgetsOfflineTitle => '当前离线';

  @override
  String get budgetsOfflineMessage => '联网后才能加载本月预算。';

  @override
  String get budgetsOfflineCached => '离线状态，显示的是之前加载的数据。';

  @override
  String get budgetsRefreshFailed => '刷新失败，显示的是之前加载的数据。';

  @override
  String get budgetsLoadFailed => '预算加载失败';

  @override
  String get budgetsSessionExpired => '会话已过期，请重新登录。';

  @override
  String budgetCategoryTransactionsEmpty(String month) {
    return '$month该分类下没有账单。';
  }

  @override
  String get budgetCategoryTransactionsLoadMore => '加载更多';

  @override
  String get budgetCategoryTransactionsLoadFailed => '账单加载失败';

  @override
  String get moreCashFlow => '收支统计';

  @override
  String get moreCashFlowSubtitle => '按分类查看收入、支出与结余';

  @override
  String get cashFlowTitle => '收支统计';

  @override
  String get cashFlowPeriodCurrentMonth => '本月';

  @override
  String get cashFlowPeriodLastMonth => '上月';

  @override
  String get cashFlowPeriodLast30Days => '近30天';

  @override
  String get cashFlowPeriodLast90Days => '近90天';

  @override
  String get cashFlowPeriodCurrentYear => '今年';

  @override
  String get cashFlowPeriodLast365Days => '近365天';

  @override
  String get cashFlowIncome => '收入';

  @override
  String get cashFlowExpenses => '支出';

  @override
  String get cashFlowNetSavings => '净结余';

  @override
  String cashFlowSavingsRate(String rate) {
    return '储蓄率 $rate';
  }

  @override
  String get cashFlowExpensesByCategory => '各分类支出';

  @override
  String get cashFlowIncomeByCategory => '各分类收入';

  @override
  String cashFlowShareOfExpenses(String percent) {
    return '占支出 $percent';
  }

  @override
  String cashFlowShareOfIncome(String percent) {
    return '占收入 $percent';
  }

  @override
  String get cashFlowEmpty => '本期没有收入或支出';

  @override
  String get cashFlowEmptySubtitle => '换个时间范围，或下拉刷新。';

  @override
  String get cashFlowNoExpenses => '本期没有支出';

  @override
  String get cashFlowNoIncome => '本期没有收入';

  @override
  String get cashFlowLoadFailed => '收支加载失败';

  @override
  String get cashFlowOffline => '当前离线。收支由 Sure 服务器计算，需要联网。';

  @override
  String get cashFlowOutdated => '数据过期';

  @override
  String get cashFlowTransactionsEmpty => '本期没有账单';

  @override
  String get cashFlowTransactionsLoadFailed => '账单加载失败';

  @override
  String get splitBadge => '拆分';

  @override
  String get splitSectionTitle => '拆分明细';

  @override
  String get splitSectionDescription => '这笔账单已拆分为以下多条。';

  @override
  String get splitChildTitle => '拆分的一部分';

  @override
  String get splitChildDescription => '该条目属于一笔拆分账单，修改请编辑拆分。';

  @override
  String get splitChildEditLocked => '拆分条目不能直接编辑，请使用下方「编辑拆分」。';

  @override
  String get splitStatusUnknownLocked => '正在检查该账单是否已拆分，检查完成前字段保持锁定。';

  @override
  String get splitUncategorized => '（未分类）';

  @override
  String get splitTransactionButton => '拆分账单';

  @override
  String get splitTransactionDescription => '把这笔账单拆成多条，可分别设置分类与金额。';

  @override
  String get splitEditButton => '编辑拆分';

  @override
  String get splitUnsplitButton => '取消拆分';

  @override
  String get splitUnsplitTitle => '取消拆分';

  @override
  String get splitUnsplitConfirm => '将删除所有拆分条目并恢复原始账单。';

  @override
  String get splitUnsplitSuccess => '已取消拆分';

  @override
  String get splitUnsplitFailed => '取消拆分失败';

  @override
  String get splitOfflineNotice => '联网后才能加载或编辑拆分。';

  @override
  String get splitLoadFailed => '拆分详情加载失败。';

  @override
  String get splitEditorNewTitle => '拆分账单';

  @override
  String get splitEditorEditTitle => '编辑拆分';

  @override
  String get splitEditorOriginalAmount => '原始金额';

  @override
  String splitEditorRowLabel(int number) {
    return '拆分 #$number';
  }

  @override
  String get splitEditorNameLabel => '名称';

  @override
  String get splitEditorNamePlaceholder => '拆分名称';

  @override
  String get splitEditorNameRequired => '请输入名称';

  @override
  String get splitEditorAmountLabel => '金额';

  @override
  String get splitEditorAmountHelper => '金额方向与原账单一致，反向部分请用负号。';

  @override
  String get splitEditorAmountRequired => '请输入金额';

  @override
  String get splitEditorAmountInvalid => '请输入有效金额';

  @override
  String get splitEditorAmountZero => '金额不能为 0';

  @override
  String splitEditorAmountTooPrecise(int decimals) {
    return '最多保留 $decimals 位小数';
  }

  @override
  String get splitEditorCategoryLabel => '分类';

  @override
  String get splitEditorAddRow => '添加拆分';

  @override
  String get splitEditorRemoveRow => '删除拆分';

  @override
  String get splitEditorRemaining => '待分配';

  @override
  String get splitEditorAmountsMustMatch => '拆分金额之和必须等于原账单金额。';

  @override
  String get splitEditorSubmitNew => '拆分账单';

  @override
  String get splitEditorSubmitEdit => '更新拆分';

  @override
  String get splitEditorSaved => '拆分成功';

  @override
  String get splitEditorUpdated => '拆分已更新';

  @override
  String get splitEditorSaveFailed => '保存拆分失败';

  @override
  String get splitEditorOffline => '当前离线，拆分只能在联网时保存。';

  @override
  String get transactionsListSplitDeleteBlocked => '请先取消拆分再删除该账单。';

  @override
  String get transactionsListSplitStatusUnknown => '无法确认该账单是否已拆分，请重试。';

  @override
  String get localModeEntryTitle => 'Sure 个人自动记账';

  @override
  String get localModeEntrySubtitle => '纯本机离线记账，微信账单查重与消费分类一目了然';

  @override
  String get localModeRecommendedBadge => '推荐';

  @override
  String get localModeRecommendedTitle => '本机独立记账';

  @override
  String get localModeFeatureImport => '导入微信账单（CSV / XLSX）';

  @override
  String get localModeFeatureDedup => '入账前自动查重，重复导入不覆盖手工修改';

  @override
  String get localModeFeatureCategory => '吃饭购物自动分类，按月看真实收支';

  @override
  String get localModeEnterButton => '立即进入本机记账';

  @override
  String get localModeContinueButton => '继续使用本机记账';

  @override
  String get localModeConnectServerTitle => '连接自建 Sure 服务器';

  @override
  String get localModeConnectServerSubtitle => '已有服务器地址与账号时，可同步多端数据';

  @override
  String get localModeConnectServerButton => '配置服务器并登录';

  @override
  String get localModePrivacyFooter => '零遥测 · 零外呼 · 账单数据仅保存在您的手机本地';

  @override
  String get localModeInitFailed => '本机数据库初始化失败，请检查手机剩余存储空间后重试。';

  @override
  String get localModeBadge => '本机模式';

  @override
  String get localModeSwitchToServer => '连接 Sure 服务器';

  @override
  String get localModeSwitchToLocal => '切换到本机模式';

  @override
  String get navLocalOverview => '总览';

  @override
  String get navLocalImport => '导入';

  @override
  String get wechatImportTitle => '导入微信账单';

  @override
  String get wechatImportSelectFile => '选择微信账单文件（CSV / XLSX）';

  @override
  String get wechatImportSelectFileHint =>
      '支持微信导出的 .csv / .xlsx，自动识别 UTF-8 与 GBK/GB18030 编码。';

  @override
  String get wechatImportTargetAccount => '入账账户';

  @override
  String get wechatImportAccountSwitch => '切换';

  @override
  String get wechatImportGuideTitle => '如何从微信导出账单？';

  @override
  String get wechatImportGuideStep1 => '1. 微信 → 我 → 服务 → 钱包 → 账单';

  @override
  String get wechatImportGuideStep2 => '2. 右上角「常见问题」→ 下载账单';

  @override
  String get wechatImportGuideStep3 => '3. 选择「用于个人对账」，下载到手机';

  @override
  String get wechatImportHistoryHeader => '导入历史与批次撤销';

  @override
  String wechatImportBatchSummary(int inserted, int skipped, int refunds) {
    return '新增 $inserted 笔 · 跳过 $skipped 笔 · 退款 $refunds 笔';
  }

  @override
  String get wechatImportBatchRevert => '撤销';

  @override
  String get wechatImportBatchReverted => '已撤销';

  @override
  String get wechatImportBatchRevertTitle => '撤销这次导入？';

  @override
  String wechatImportBatchRevertConfirm(int count) {
    return '将删除本批新增的 $count 笔记录，不会影响历史批次及手工新建的账单。撤销后可重新导入同一文件。';
  }

  @override
  String wechatImportBatchRevertConfirmWithModified(
      int count, int modifiedCount) {
    return '将删除本批新增的 $count 笔记录（其中包含 $modifiedCount 笔您已手工修改过的记录），不会影响历史批次及手工新建的账单。撤销后可重新导入同一文件。';
  }

  @override
  String wechatImportBatchRevertModifiedWarning(int count) {
    return '其中 $count 笔您已修改的分类/备注也会一并删除（已记住的商户规则仍会保留）。';
  }

  @override
  String get wechatImportBatchRevertAction => '确认撤销本批';

  @override
  String wechatImportBatchRevertDone(int count) {
    return '已撤销 $count 笔记录';
  }

  @override
  String get wechatImportBatchRevertFailed => '撤销失败，未删除任何记录。';

  @override
  String get wechatImportHistoryEmpty => '还没有导入过微信账单';

  @override
  String get wechatImportHistoryEmptySubtitle =>
      '点击上方按钮选择从微信下载的 CSV 或 XLSX 文件，导入前可先预览查重结果。';

  @override
  String get wechatImportErrorHeaderNotFound =>
      '未识别到微信账单表头（需包含交易时间、交易类型、交易对方等字段），请确认文件未损坏或重新从微信导出。';

  @override
  String get wechatImportErrorLegacyXls =>
      '该文件受密码保护或为旧版 .xls 格式，请使用微信导出的原始 CSV 或未加密 XLSX 文件。';

  @override
  String get wechatImportErrorPermission => '未获得文件读取权限，请在系统弹窗中允许访问文档后重试。';

  @override
  String get wechatImportErrorGeneric => '无法读取该文件，请换一份微信导出的账单重试。';

  @override
  String get wechatImportParsing => '正在解析并查重…';

  @override
  String get wechatImportPreviewTitle => '导入前查重预览';

  @override
  String get wechatImportPreviewNetExpense => '预计支出(净)';

  @override
  String get wechatImportPreviewIncome => '预计收入';

  @override
  String get wechatImportPreviewNetSavings => '净结余';

  @override
  String wechatImportPreviewRefundCount(int count) {
    return '含退款冲抵 $count 笔';
  }

  @override
  String wechatImportPreviewRefundExcess(String amount) {
    return '本期退款超额净回流 $amount（原消费在更早周期）';
  }

  @override
  String wechatImportPreviewTransferCount(int count) {
    return '中性/内部互转 $count 笔不计入消费支出';
  }

  @override
  String wechatImportPreviewErrorBanner(int count) {
    return '发现 $count 行异常数据，点击查看明细';
  }

  @override
  String wechatImportPreviewDuplicateFileWarning(String date) {
    return '该文件已于 $date 导入过，相同交易单号的记录将被跳过。';
  }

  @override
  String wechatImportFilterNew(int count) {
    return '新增 ($count)';
  }

  @override
  String wechatImportFilterSkipped(int count) {
    return '跳过/忽略 ($count)';
  }

  @override
  String wechatImportFilterRefund(int count) {
    return '退款 ($count)';
  }

  @override
  String wechatImportFilterError(int count) {
    return '异常 ($count)';
  }

  @override
  String wechatImportConfirmCommit(int count) {
    return '确认入账（$count 笔）';
  }

  @override
  String get wechatImportConfirmNothing => '无可入账记录（0 笔）';

  @override
  String wechatImportCommitFooter(int count, int refunds, int skipped) {
    return '将新增 $count 笔（含退款 $refunds 笔，跳过/忽略 $skipped 笔）';
  }

  @override
  String get wechatImportCommitting => '正在写入本地账本…';

  @override
  String wechatImportCommitDone(int count) {
    return '已入账 $count 笔';
  }

  @override
  String get wechatImportCommitFailed => '写入本机账本失败，未保存任何数据，请重试。';

  @override
  String get wechatImportDuplicateReason => '库内已存在相同单号，已保留原有分类不覆盖';

  @override
  String get wechatImportDuplicateProtectedReason =>
      '库内已存在相同单号，已保留您手工修改过的分类与备注';

  @override
  String get wechatImportZeroAmountIgnored => '忽略（零元交易）：交易金额为 ¥0.00，已自动忽略不入账';

  @override
  String get wechatImportInTransitReason => '交易尚未完成，已跳过';

  @override
  String get wechatImportStatusSkipped => '跳过';

  @override
  String get wechatImportStatusZero => '忽略（零元交易）';

  @override
  String get wechatImportStatusInTransit => '未完成';

  @override
  String get wechatImportStatusRefund => '退款冲抵';

  @override
  String get wechatImportStatusError => '无法识别';

  @override
  String get wechatImportStatusMerchantRule => '商户记忆命中';

  @override
  String wechatImportRowErrorTitle(int row) {
    return '第 $row 行 · 解析跳过';
  }

  @override
  String wechatImportRowRawSummary(String summary) {
    return '原文：$summary';
  }

  @override
  String get wechatImportEmptyFilterNew => '没有可新增的记录';

  @override
  String get wechatImportEmptyFilterSkipped => '没有发现重复或忽略的记录';

  @override
  String get wechatImportEmptyFilterRefund => '该文件中没有退款记录';

  @override
  String get wechatImportEmptyFilterError => '全部行均已正常解析，无异常数据';

  @override
  String get wechatImportAllErrors => '未能解析出有效账单，请核对下方异常行原因';

  @override
  String get localCashFlowTitle => '月度收支';

  @override
  String get localCashFlowNetBalance => '净结余';

  @override
  String get localCashFlowTotalIncome => '总收入';

  @override
  String get localCashFlowTotalExpenses => '总支出';

  @override
  String localCashFlowRefundOffsetNotice(String amount, int count) {
    return '含退款冲抵 $amount，已自动抵扣对应支出；内部互转 $count 笔不计入收支';
  }

  @override
  String localCashFlowRefundExcessNotice(String amount) {
    return '本期退款超额净回流 $amount（原消费在更早周期）';
  }

  @override
  String get localCashFlowNoNetExpense => '本期无净支出，可切换查看「收入」或查看明细核对退款记录';

  @override
  String localCashFlowEmptyTitle(String month) {
    return '$month暂无收支记录';
  }

  @override
  String get localCashFlowEmptySubtitle => '导入微信账单后，即可自动统计真实收支与各分类占比';

  @override
  String get localCashFlowLoadFailed => '统计数据加载失败';

  @override
  String localCashFlowCategoryTransactions(int count) {
    return '$count 笔';
  }

  @override
  String localCashFlowDrillDownTitle(String category) {
    return '$category';
  }

  @override
  String get localCashFlowDrillDownEmpty => '该分类下没有账单';

  @override
  String get localLedgerTitle => '全部账单';

  @override
  String get localLedgerSearchHint => '搜索商户、备注或交易单号';

  @override
  String get localLedgerEmpty => '还没有账单';

  @override
  String get localLedgerLoadFailed => '账单加载失败';

  @override
  String get localLedgerLoadMore => '加载更多';

  @override
  String get localMoreImportRules => '商户规则';

  @override
  String get localMoreImportRulesSubtitle => '按商户记住的分类';

  @override
  String get localMoreServer => '连接 Sure 服务器';

  @override
  String get localMoreServerSubtitle => '用自建服务器在多端同步';

  @override
  String get txDetailTitle => '账单明细与分类';

  @override
  String get txDetailCurrentCategory => '当前分类';

  @override
  String get txDetailChangeCategory => '切换';

  @override
  String get txDetailTime => '交易时间';

  @override
  String get txDetailProduct => '商品说明';

  @override
  String get txDetailPaymentMethod => '支付方式';

  @override
  String get txDetailType => '交易类型';

  @override
  String get txDetailStatus => '当前状态';

  @override
  String get txDetailExternalId => '微信交易单号';

  @override
  String get txDetailNotes => '备注';

  @override
  String get txDetailEditNotes => '编辑';

  @override
  String get txDetailCopyId => '复制交易单号';

  @override
  String get txDetailIdCopied => '已复制交易单号';

  @override
  String get txDetailModifyCategory => '修改分类';

  @override
  String get txDetailRememberMerchant => '记住该商户，以后自动归为此类';

  @override
  String txDetailRememberMerchantHint(String merchant, String category) {
    return '后续导入「$merchant」将自动归为「$category」';
  }

  @override
  String get txDetailRememberUnavailable => '该笔无有效商户名称，暂无法建立自动记忆';

  @override
  String get txDetailTransferNotice => '归为「内部转账」后，该笔金额将不计入月度总支出与总收入统计';

  @override
  String get txDetailSaveCategory => '保存分类修改';

  @override
  String txDetailSaved(String category) {
    return '已更新为「$category」，下次导入同类商户将自动归类';
  }

  @override
  String get txDetailSaveFailed => '保存失败，请重试';

  @override
  String get txDetailStatusManualLocked => '已手工修改';

  @override
  String get txDetailStatusMerchantRule => '商户记忆命中';

  @override
  String get txDetailStatusKeywordRule => '关键词自动分类';

  @override
  String get txDetailStatusUnclassified => '待确认/未分类';

  @override
  String get txDetailEmptyValue => '—';

  @override
  String get wechatImportSelectFileButton => '选择账单文件';

  @override
  String get wechatImportPickerTitle => '选择本地微信账单文件';

  @override
  String get localCashFlowCategoryTotal => '分类合计';

  @override
  String localCashFlowUnattributedRefund(String amount) {
    return '$amount 退款未关联到原消费，已从总支出抵扣，未计入分类';
  }

  @override
  String get aiMoreSectionTitle => 'AI 智能辅助（可选）';

  @override
  String get aiMoreSettingsTitle => 'AI 辅助分类（可选）';

  @override
  String get aiMoreSettingsSubtitle => '脱敏商户建议与模型配置';

  @override
  String get aiMoreReviewTitle => '待确认 AI 分类建议';

  @override
  String get aiMoreReviewSubtitle => '浏览未分类账单并批量确认';

  @override
  String aiMoreReviewCountBadge(int count) {
    return '$count 笔';
  }

  @override
  String get aiMoreScanTitle => '账单截图识账';

  @override
  String get aiMoreScanSubtitle => '拍照或选图识别非标小票';

  @override
  String get aiStatusOffOffline => '未开启 · 纯离线';

  @override
  String aiStatusOnModel(String model) {
    return '已开启 · $model';
  }

  @override
  String get aiImportCardTitle => '拍照/选图识账（可选 AI）';

  @override
  String get aiImportCardSubtitle =>
      '支持微信/银行截图、餐饮购物小票，需配置本机视觉模型 Key，仅发送当前选中图片。';

  @override
  String get aiImportCardButton => '选择账单或小票截图';

  @override
  String get aiGateDialogTitle => '需要先配置 AI 模型密钥';

  @override
  String get aiGateDialogBody =>
      '账单截图识账为可选功能，默认关闭以保障纯离线运行。开启后仅在你主动选图时，将单张图片发送至你自配的视觉模型，不会上传完整账单或云端留存。';

  @override
  String get aiGateDialogVisionMissing =>
      '尚未填写视觉模型名（如 qwen-vl-plus / gpt-4o-mini），请前往 AI 设置页补充后再使用截图识账。';

  @override
  String get aiGateDialogStayOffline => '暂不开启，继续离线';

  @override
  String get aiGateDialogGoSettings => '去配置 AI 密钥';

  @override
  String get aiGateDialogGoVisionModel => '去补充模型名';

  @override
  String get aiSettingsTitle => 'AI 辅助分类设置';

  @override
  String get aiSettingsPrivacyBannerTitle => '纯本机隐私优先';

  @override
  String get aiSettingsPrivacyBannerBody =>
      '默认关闭且零网络外发。仅在您主动触发时发送脱敏商户摘要，绝不上传微信/银行交易单号、卡号、手机号或完整账单明细。';

  @override
  String get aiSettingsMasterToggle => '启用 AI 辅助分类与识账（可选）';

  @override
  String get aiSettingsMasterToggleSubtitle => '关闭时 100% 离线，仅使用本地规则分类';

  @override
  String get aiSettingsProviderPresets => '模型服务预设（点击自动填充）';

  @override
  String get aiSettingsPresetCustom => '自定义';

  @override
  String get aiSettingsBaseUrlLabel => '接口地址 (Base URL)';

  @override
  String get aiSettingsBaseUrlHint => 'https://api.deepseek.com/v1';

  @override
  String get aiSettingsTextModelLabel => '文本模型名（用于分类建议）';

  @override
  String get aiSettingsVisionModelLabel => '视觉模型名（可选，用于截图识账）';

  @override
  String get aiSettingsVisionModelHint => '留空则仅启用文字分类建议';

  @override
  String get aiSettingsApiKeyLabel => 'API Key（仅本机加密存储）';

  @override
  String get aiSettingsApiKeyHelper => '密钥通过 Android Keystore 加密保存，不上传任何第三方';

  @override
  String get aiSettingsApiKeyClear => '清除';

  @override
  String get aiSettingsRedactSection => '脱敏与外发控制';

  @override
  String get aiSettingsHideExactAmount => '外发时不附带精确金额（仅发金额区间）';

  @override
  String get aiSettingsHideExactAmountSubtitle => '例如将 ¥38.50 脱敏为「10-50 元」';

  @override
  String get aiSettingsPreviewTitle => '脱敏外发预览';

  @override
  String get aiSettingsPreviewExcluded => '已自动剥离：交易单号、卡号、手机号、账户 ID';

  @override
  String get aiSettingsTestConnection => '测试连接';

  @override
  String get aiSettingsTesting => '测试中…';

  @override
  String aiSettingsTestSuccess(int ms) {
    return '连接成功：模型响应正常（耗时 $ms ms）';
  }

  @override
  String aiSettingsTestFailedAuth(int code) {
    return '连接失败：API Key 无效或权限不足（HTTP $code）';
  }

  @override
  String get aiSettingsTestFailedNetwork => '连接超时：请检查网络连接或接口地址是否可达';

  @override
  String get aiSettingsSave => '保存设置';

  @override
  String get aiSettingsSaved => 'AI 设置已保存';

  @override
  String get aiSettingsSavedOffline => '已保存（当前为关闭状态，保持纯离线）';

  @override
  String get aiDetailRequestButton => 'AI 建议分类';

  @override
  String get aiDetailPendingBadge => 'AI 建议 · 待确认';

  @override
  String aiDetailConfidence(int percent) {
    return '置信度 $percent%';
  }

  @override
  String aiDetailRecommendedCategory(String category) {
    return '推荐分类：$category';
  }

  @override
  String get aiDetailAdoptAndRemember => '采纳并记住商户';

  @override
  String get aiDetailAdoptOnce => '仅采纳';

  @override
  String get aiDetailDismiss => '忽略';

  @override
  String get aiDetailLoading => '正在向自配模型请求脱敏建议…';

  @override
  String aiDetailAdoptedSnack(String category, String merchant) {
    return '已采纳「$category」并记住商户「$merchant」';
  }

  @override
  String get aiReviewTitle => '待确认 AI 分类建议';

  @override
  String aiReviewSummaryHeader(int count) {
    return '$count 笔陌生商户待分类';
  }

  @override
  String get aiReviewPrivacyHint => '仅发送归一化商户名、商品摘要与金额区间';

  @override
  String get aiReviewFetchAllButton => '一键获取 AI 分类建议';

  @override
  String aiReviewFetchingProgress(int done, int total) {
    return '正在分析（$done/$total）…';
  }

  @override
  String aiReviewRedactedKey(String key) {
    return '脱敏键：$key';
  }

  @override
  String aiPreviewCategoriesCount(int count) {
    return '$count 个本机分类';
  }

  @override
  String get aiReviewChangeCategory => '改选';

  @override
  String get aiReviewSkip => '跳过';

  @override
  String aiReviewAdoptAll(int count) {
    return '全部采纳（记住商户 · $count 笔）';
  }

  @override
  String get aiReviewAdoptAllConfirmTitle => '确认全部采纳？';

  @override
  String aiReviewAdoptAllConfirmBody(int count) {
    return '将采纳当前 $count 条 AI 建议分类，并为对应商户建立本地记忆规则（不会影响已手工修改过的账单）。';
  }

  @override
  String get aiReviewEmptyTitle => '太棒了，当前没有待分类的陌生商户账单';

  @override
  String get aiScanTitle => '账单截图识账';

  @override
  String get aiScanPrivacyTitle => '仅单图直连自配视觉模型';

  @override
  String get aiScanPrivacyBody => '将仅发送当前选中图片至你自配的视觉模型，不经第三方中转，不在云端保存任何图片。';

  @override
  String get aiScanPickHint => '点击选择单张账单截图或小票照片（PNG / JPG / WEBP ≤ 4 MB）';

  @override
  String get aiScanPickFromGallery => '从相册选图';

  @override
  String get aiScanPickFromFiles => '系统文件';

  @override
  String aiScanSizeExceeded(String size) {
    return '图片体积（$size）超出 4 MB 限制，请裁剪或压缩后重试';
  }

  @override
  String get aiScanStartParse => '开始识账解析';

  @override
  String get aiScanReselect => '重选';

  @override
  String get aiScanReparse => '重新识别';

  @override
  String get aiScanParsing => '正在识别截图中的金额、商户与时间…';

  @override
  String get aiScanDraftTitle => '识别草稿核对（可逐项修改）';

  @override
  String get aiScanDirectionExpense => '支出';

  @override
  String get aiScanDirectionIncome => '收入';

  @override
  String get aiScanAmountLabel => '金额 (元)';

  @override
  String get aiScanTimeLabel => '交易时间';

  @override
  String get aiScanMerchantLabel => '商户 / 交易对方';

  @override
  String get aiScanProductLabel => '商品说明 / 备注';

  @override
  String get aiScanCategoryLabel => '建议分类';

  @override
  String get aiScanReasonTitle => 'AI 识图依据';

  @override
  String get aiScanConfirmCommit => '确认入账';

  @override
  String aiScanCommitDone(String merchant, String amount) {
    return '已入账：$merchant $amount';
  }

  @override
  String get aiScanDuplicateTitle => '检测到疑似重复账单';

  @override
  String get aiScanDuplicateSkip => '跳过不入账';

  @override
  String get aiScanDuplicateForce => '仍作为新消费入账';

  @override
  String aiReviewReadyHint(int count) {
    return '已就绪 $count 条建议（采纳将同步记住商户）';
  }

  @override
  String aiReviewAdoptAllDone(int count) {
    return '已采纳 $count 笔分类并新增商户记忆';
  }

  @override
  String get aiSettingsVisionUnsupportedDeepseek =>
      'DeepSeek 暂不支持图片识账，可仅用于分类或另填视觉模型';

  @override
  String get aiSettingsModelNameMissing => '尚未配置文本模型名称';

  @override
  String get aiSettingsKeyMissing => '尚未配置 API Key，请先填写密钥';

  @override
  String get aiReviewNoSuggestionYet => '尚未获取建议';

  @override
  String get aiReviewFetchFailed => '获取建议失败，可点击重试';

  @override
  String get aiDetailFetchFailed => '获取建议失败，可点击重试或直接在下方手动选择分类';

  @override
  String get aiScanAmountInvalid => '请输入大于 0 的有效金额';

  @override
  String get aiScanCommitFailed => '写入本地账本失败，未保存任何记录';

  @override
  String get aiScanParseFailed => '识账解析失败，请重试或改用手动导入';

  @override
  String aiScanCurrentModel(String model) {
    return '当前模型：$model';
  }

  @override
  String aiScanExistingRecord(String date, String merchant, String amount) {
    return '已有记录：$date · $merchant · $amount';
  }

  @override
  String aiScanDraftRecord(String date, String merchant, String amount) {
    return '当前草稿：$date · $merchant · $amount';
  }

  @override
  String aiScanExistingRecordSource(
      String source, String date, String merchant, String amount) {
    return '已有记录（$source）：$date · $merchant · $amount';
  }

  @override
  String get aiSourceWechat => '微信账单';

  @override
  String get aiSourceBank => '银行卡流水';

  @override
  String get aiSourceWechatNotify => '微信通知';

  @override
  String get aiSourceBankNotify => '银行通知';

  @override
  String get aiSourceReceipt => '截图识账';

  @override
  String get aiSourceManual => '手动记账';

  @override
  String get aiSourceSeed => '示例数据';

  @override
  String get aiSourceImported => '导入';

  @override
  String get aiSourceServer => '云端同步';

  @override
  String get aiSourceOther => '其他来源';
}
