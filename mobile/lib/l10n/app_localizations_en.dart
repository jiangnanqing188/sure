// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Sure Finances';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonTryAgain => 'Try Again';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonAll => 'All';

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get commonClose => 'Close';

  @override
  String get commonUndo => 'Undo';

  @override
  String get chatSuggestionNetWorth => 'What is my current net worth?';

  @override
  String get chatSuggestionSpending =>
      'How has my spending changed this month?';

  @override
  String get chatSuggestionSavings => 'How can I improve my savings rate?';

  @override
  String get chatSuggestionExpenses => 'What are my biggest expenses lately?';

  @override
  String get loginEmailLabel => 'Email';

  @override
  String get loginEmailRequired => 'Email is required';

  @override
  String get loginEmailInvalid => 'Please enter a valid email';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginPasswordRequired => 'Password is required';

  @override
  String get loginSignIn => 'Sign in';

  @override
  String get loginSignInWithGoogle => 'Sign in with Google';

  @override
  String get loginMfaLabel => 'Authentication Code';

  @override
  String get loginApiKeyLabel => 'API Key';

  @override
  String get navHome => 'Home';

  @override
  String get navIntro => 'Intro';

  @override
  String get navAssistant => 'Assistant';

  @override
  String get navMore => 'More';

  @override
  String get dashboardSyncError => 'Sync failed';

  @override
  String get dashboardSyncFailed => 'Sync failed. Please try again.';

  @override
  String get dashboardRefreshing => 'Refreshing accounts…';

  @override
  String get dashboardAccountsUpdated => 'Accounts updated';

  @override
  String get dashboardSyncing => 'Syncing data from server…';

  @override
  String get dashboardSynced => 'Synced';

  @override
  String get dashboardErrorLoadingAccounts => 'Failed to load accounts';

  @override
  String get dashboardNoAccounts => 'No accounts yet';

  @override
  String get dashboardNoAccountsSubtitle =>
      'Add accounts in the web app to see them here.';

  @override
  String get dashboardFilterEmpty => 'No accounts match the current filter';

  @override
  String get chatListTitle => 'Chats';

  @override
  String get chatListNewChat => 'New chat';

  @override
  String get chatListEmpty => 'No chats yet';

  @override
  String get chatListEmptySubtitle =>
      'Start a conversation with your AI assistant';

  @override
  String get chatListDeleteTitle => 'Delete Chat';

  @override
  String get chatConversationNewTitle => 'New Conversation';

  @override
  String get chatConversationMessageHint => 'Ask anything about your finances…';

  @override
  String chatConversationGreetingWithName(String firstName) {
    return 'Hi $firstName, how can I help?';
  }

  @override
  String get chatConversationGreetingNoName => 'Hi there, how can I help?';

  @override
  String get transactionFormNewTitle => 'New Transaction';

  @override
  String get transactionFormTypeLabel => 'Type';

  @override
  String get transactionFormTypeExpense => 'Expense';

  @override
  String get transactionFormTypeIncome => 'Income';

  @override
  String get transactionFormAmountLabel => 'Amount';

  @override
  String get transactionFormAmountRequired => 'Amount is required';

  @override
  String get transactionFormAmountInvalid => 'Please enter a valid amount';

  @override
  String get transactionFormDateLabel => 'Date';

  @override
  String get transactionFormNameLabel => 'Name';

  @override
  String get transactionFormCategoryLabel => 'Category';

  @override
  String get transactionEditTitle => 'Edit Transaction';

  @override
  String get transactionEditNameLabel => 'Name';

  @override
  String get transactionEditNameRequired => 'Name is required';

  @override
  String get transactionEditNotesLabel => 'Notes';

  @override
  String get transactionEditCategoryLabel => 'Category';

  @override
  String get transactionEditMerchantLabel => 'Merchant';

  @override
  String get transactionEditTagsLabel => 'Tags';

  @override
  String get transactionEditSaving => 'Saving…';

  @override
  String get transactionsListDeleteTitle => 'Delete Transaction';

  @override
  String transactionsListDeleteSingleContent(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String get transactionsListDeleteMultiTitle => 'Delete Transactions';

  @override
  String get transactionsListDeleteMultiContent =>
      'Are you sure you want to delete the selected transactions?';

  @override
  String get transactionsListEmpty => 'No transactions';

  @override
  String get transactionsListAuthFailed =>
      'Authentication failed: Please log in again';

  @override
  String get transactionsListNoTransactionsYet => 'No transactions yet';

  @override
  String get transactionsListEmptyAddFirst =>
      'Tap + to add your first transaction';

  @override
  String get transactionsListNoCategoryMatch =>
      'No transactions match this category';

  @override
  String get transactionsListRetry => 'Retry';

  @override
  String get transactionsListDeletedSuccess => 'Transaction deleted';

  @override
  String get transactionsListSingleDeleteFailed =>
      'Failed to delete transaction';

  @override
  String transactionsListDeletedMulti(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count transactions',
      one: 'Deleted $count transaction',
    );
    return '$_temp0';
  }

  @override
  String get transactionsListDeleteFailed => 'Failed to delete transactions';

  @override
  String get transactionsListDeleteNoToken =>
      'Failed to delete: No access token';

  @override
  String get transactionsListUndoTitle => 'Undo Transaction';

  @override
  String get transactionsListUndoRemovePending =>
      'Remove this pending transaction?';

  @override
  String get transactionsListUndoRestoreConfirm => 'Restore this transaction?';

  @override
  String get transactionsListUndoPendingRemoved =>
      'Pending transaction removed';

  @override
  String get transactionsListUndoRestored => 'Transaction restored';

  @override
  String get transactionsListUndoFailed => 'Failed to undo transaction';

  @override
  String get settingsSectionDisplay => 'Display';

  @override
  String get settingsSectionConnection => 'Connection';

  @override
  String get settingsSectionDataManagement => 'Data Management';

  @override
  String get settingsSectionSecurity => 'Security';

  @override
  String get settingsSectionDangerZone => 'Danger Zone';

  @override
  String get settingsThemeLabel => 'Theme';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsProxyHeadersLabel => 'Custom Proxy Headers';

  @override
  String get settingsPrivacyHideAmountsLabel => 'Hide amounts';

  @override
  String get settingsPrivacyHideAmountsContent =>
      'Mask money values across the app';

  @override
  String get settingsBiometricLabel => 'Biometric Lock';

  @override
  String get settingsBiometricEnable => 'Enable biometric lock?';

  @override
  String get settingsBiometricEnableContent =>
      'Require biometric authentication when resuming the app.';

  @override
  String get settingsCheckForUpdates => 'Check for Updates';

  @override
  String get settingsUpdateAvailableTitle => 'Update Available';

  @override
  String settingsUpdateAvailableContent(String version) {
    return 'Version $version is available. Update now?';
  }

  @override
  String get settingsUpdateNewerVersionFallback => 'a newer version';

  @override
  String get settingsUpdateNow => 'Update Now';

  @override
  String get settingsNoUpdateAvailable => 'You\'re on the latest version.';

  @override
  String get settingsUpdateError => 'Could not check for updates.';

  @override
  String get settingsClearDataTitle => 'Clear All Data';

  @override
  String get settingsClearDataContent =>
      'This will remove all locally cached data. Your data on the server will not be affected.';

  @override
  String get settingsClearData => 'Clear Data';

  @override
  String get settingsClearDataSuccess => 'Local data cleared';

  @override
  String get settingsDeleteAccountTitle => 'Delete Account';

  @override
  String get settingsDeleteAccount => 'Delete Account';

  @override
  String get settingsSignOutTitle => 'Sign Out';

  @override
  String get settingsSignOutContent => 'Are you sure you want to sign out?';

  @override
  String get settingsSignOut => 'Sign Out';

  @override
  String get settingsDebugLogs => 'Debug Logs';

  @override
  String get ssoOnboardingTitle => 'Link Your Account';

  @override
  String get ssoOnboardingTabLink => 'Link existing';

  @override
  String get ssoOnboardingTabCreate => 'Create new';

  @override
  String get ssoOnboardingFirstNameLabel => 'First Name';

  @override
  String get ssoOnboardingLastNameLabel => 'Last Name';

  @override
  String get ssoOnboardingLinkButton => 'Link Account';

  @override
  String get ssoOnboardingCreateButton => 'Create Account';

  @override
  String get ssoOnboardingAcceptInvitation => 'Accept Invitation';

  @override
  String get calendarTitle => 'Account Calendar';

  @override
  String get calendarAccountTypeSection => 'Account Type';

  @override
  String get calendarSegmentAssets => 'Assets';

  @override
  String get calendarSegmentLiabilities => 'Liabilities';

  @override
  String get calendarSelectAccount => 'Select Account';

  @override
  String get calendarMonthlyChange => 'Monthly Change';

  @override
  String get calendarNoTransactions => 'No transactions on this day';

  @override
  String get moreCalendar => 'Account Calendar';

  @override
  String get moreCalendarSubtitle => 'View monthly balance changes by account';

  @override
  String get moreRecentTransactions => 'Recent Transactions';

  @override
  String get moreRecentTransactionsSubtitle =>
      'View recent transactions across all accounts';

  @override
  String get biometricTitle => 'App Locked';

  @override
  String get biometricSubtitle => 'Authenticate to continue';

  @override
  String get biometricUnlock => 'Unlock';

  @override
  String get biometricAuthenticating => 'Authenticating…';

  @override
  String get biometricLogOut => 'Log out';

  @override
  String get backendConfigTitle => 'Configuration';

  @override
  String get backendConfigSubtitle => 'Update your Sure server URL';

  @override
  String get backendConfigExampleUrlsLabel => 'Example URLs';

  @override
  String get backendConfigUrlLabel => 'Sure server URL';

  @override
  String get backendConfigUrlHint => 'https://app.sure.am';

  @override
  String get backendConfigProxyHeadersLabel => 'Custom proxy headers';

  @override
  String get backendConfigProxyHeadersSubtitle =>
      'Optional headers for a reverse proxy or auth gateway';

  @override
  String backendConfigProxyHeadersCount(int count) {
    return '$count configured';
  }

  @override
  String get backendConfigTesting => 'Testing…';

  @override
  String get backendConfigTestButton => 'Test Connection';

  @override
  String get backendConfigContinueButton => 'Continue';

  @override
  String get backendConfigChangeHint =>
      'You can change this later in the settings.';

  @override
  String get recentTransactionsTitle => 'Recent Transactions';

  @override
  String get recentTransactionsEmpty => 'No Transactions';

  @override
  String get recentTransactionsDisplayLimit => 'Display Limit';

  @override
  String recentTransactionsShowN(int count) {
    return 'Show $count';
  }

  @override
  String get recentTransactionsPullToRefresh => 'Pull to refresh';

  @override
  String get logViewerTitle => 'Debug Logs';

  @override
  String get logViewerFilterAll => 'All';

  @override
  String get logViewerFilterInfo => 'Info';

  @override
  String get logViewerFilterWarning => 'Warning';

  @override
  String get logViewerFilterError => 'Error';

  @override
  String get logViewerFilterDebug => 'Debug';

  @override
  String get logViewerAutoScrollEnable => 'Enable auto-scroll';

  @override
  String get logViewerAutoScrollDisable => 'Disable auto-scroll';

  @override
  String get logViewerCopyLogs => 'Copy logs';

  @override
  String get logViewerClearLogs => 'Clear logs';

  @override
  String get logViewerLogsCopied => 'Logs copied to clipboard';

  @override
  String get logViewerEmpty => 'No logs yet';

  @override
  String get connectivityOffline => 'You are offline';

  @override
  String connectivityPendingSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions pending sync',
      one: '$count transaction pending sync',
    );
    return '$_temp0';
  }

  @override
  String get connectivitySyncNow => 'Sync Now';

  @override
  String get proxyHeadersAddHeader => 'Add header';

  @override
  String get proxyHeadersNameLabel => 'Header name';

  @override
  String get proxyHeadersNameHint => 'X-Auth-Token';

  @override
  String get proxyHeadersValueLabel => 'Header value';

  @override
  String get proxyHeadersRemove => 'Remove header';

  @override
  String get accountDetailRefreshTooltip => 'Refresh account details';

  @override
  String get accountDetailRecentBalanceHistory => 'Recent balance history';

  @override
  String get accountDetailTopHoldings => 'Top holdings';

  @override
  String get accountDetailHoldingFallback => 'Holding';

  @override
  String accountDetailCashChip(String amount) {
    return 'Cash $amount';
  }

  @override
  String get biometricLockFailedRetry =>
      'Authentication failed. Tap Unlock to try again.';

  @override
  String get settingsBiometricVerifyReason =>
      'Verify biometric to enable app lock';

  @override
  String get settingsBiometricFailed => 'Biometric authentication failed.';

  @override
  String get settingsUpdateOpenStoreError => 'Unable to open store link';

  @override
  String get settingsClearDataFailed => 'Failed to clear local data.';

  @override
  String get settingsClearDataSuccessDetailed =>
      'Local data cleared successfully. Pull to refresh to sync from server.';

  @override
  String get settingsContactOpenLinkError => 'Unable to open link';

  @override
  String get settingsResetAccountContent =>
      'Resetting your account will delete all your accounts, categories, merchants, tags, and other data, but keep your user account intact.\n\nThis action cannot be undone. Are you sure?';

  @override
  String get settingsResetAccount => 'Reset Account';

  @override
  String get settingsResetAccountInitiated =>
      'Account reset has been initiated. This may take a moment.';

  @override
  String get settingsResetAccountFailed => 'Failed to reset account';

  @override
  String get settingsDeleteAccountConfirmContent =>
      'Deleting your account will permanently remove all your data and cannot be undone.\n\nAre you sure you want to delete your account?';

  @override
  String get settingsDeleteAccountFailed => 'Failed to delete account';

  @override
  String get settingsProxyHeadersNote =>
      'Headers are sent by the app with API requests. External browser SSO pages may not receive them.';

  @override
  String get settingsProxyHeadersSaved => 'Custom proxy headers saved';

  @override
  String get settingsProxyHeadersSaveFailed =>
      'Failed to save custom proxy headers.';

  @override
  String settingsAppVersion(String version) {
    return 'App Version: $version';
  }

  @override
  String get settingsCheckForUpdatesSubtitle =>
      'See if a newer version is available';

  @override
  String get settingsContactUs => 'Contact us';

  @override
  String get settingsDebugLogsSemantics => 'Open debug logs';

  @override
  String get settingsDebugLogsSubtitle => 'View app diagnostic logs';

  @override
  String get settingsGroupByAccountType => 'Group by Account Type';

  @override
  String get settingsGroupByAccountTypeSubtitle =>
      'Group accounts by type (Crypto, Bank, etc.)';

  @override
  String get settingsProxyHeadersTileTitle => 'Custom proxy headers';

  @override
  String get settingsProxyHeadersTileSubtitleEmpty =>
      'Optional headers for a reverse proxy or auth gateway';

  @override
  String settingsProxyHeadersTileSubtitleCount(int count) {
    return '$count configured';
  }

  @override
  String get settingsClearDataTileSubtitle =>
      'Remove all cached transactions and accounts';

  @override
  String get settingsResetAccountTileSubtitle =>
      'Delete all accounts, categories, merchants, and tags but keep your user account';

  @override
  String get settingsDeleteAccountTileSubtitle =>
      'Permanently remove all your data. This cannot be undone.';

  @override
  String get settingsUserFallback => 'User';

  @override
  String chatListDeleteMultiContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count chats? This cannot be undone.',
      one: 'Delete $count chat? This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String get chatListDeletedSuccess => 'Chats deleted';

  @override
  String get chatListDeleteFailed => 'Failed to delete chats';

  @override
  String get chatListIncomplete =>
      'Some chats may be missing. The list didn\'t finish loading.';

  @override
  String get chatListError => 'Failed to load chats';

  @override
  String get chatListJustNow => 'Just now';

  @override
  String chatListDeleteSingleContent(String title) {
    return 'Are you sure you want to delete \"$title\"?';
  }

  @override
  String get loginSignUpOpenError => 'Unable to open sign up page';

  @override
  String get loginApiKeyDialogTitle => 'API Key Login';

  @override
  String get loginApiKeyDialogBody => 'Enter your API key to sign in.';

  @override
  String get loginApiKeyInvalid => 'Invalid API key';

  @override
  String get loginApiKeySignIn => 'Sign In';

  @override
  String get loginDemoOrSignUpPrefix => 'Demo account or ';

  @override
  String get loginSignUpLink => 'Sign Up';

  @override
  String get loginSignUpSuffix => '!';

  @override
  String get loginMfaInfo =>
      'Two-factor authentication is enabled. Enter your code.';

  @override
  String get loginMfaCodeRequired => 'Please enter your authentication code';

  @override
  String get loginOrDivider => 'or';

  @override
  String get loginServerUrlHeading => 'Sure server URL:';

  @override
  String get loginApiKeyLoginButton => 'API-Key Login';

  @override
  String get loginBackendSettingsTooltip => 'Backend Settings';

  @override
  String get transactionEditSessionExpired =>
      'Session expired. Please login again.';

  @override
  String get transactionEditUpdated => 'Transaction updated';

  @override
  String get transactionEditUpdateFailed => 'Failed to update transaction';

  @override
  String transactionEditNameMaxLength(int max) {
    return 'Name must be $max characters or fewer';
  }

  @override
  String get transactionEditNameInvalidChars =>
      'Name contains unsupported characters';

  @override
  String transactionEditNotesMaxLength(int max) {
    return 'Notes must be $max characters or fewer';
  }

  @override
  String get transactionEditNotesInvalidChars =>
      'Notes contain unsupported characters';

  @override
  String get transactionEditNoCategory => 'No category';

  @override
  String get transactionEditCurrentCategory => 'Current category';

  @override
  String get transactionEditNoMerchant => 'No merchant';

  @override
  String get transactionEditCurrentMerchant => 'Current merchant';

  @override
  String get transactionEditNoTags => 'No tags available';

  @override
  String get transactionEditUnknownTag => 'Unknown tag';

  @override
  String get transactionEditSyncedOnly =>
      'Only synced transactions can be edited from mobile.';

  @override
  String get transactionEditCategoryHelper => 'Choose a replacement category';

  @override
  String get transactionEditMerchantHelper => 'Choose a replacement merchant';

  @override
  String get transactionFormSessionExpired =>
      'Session expired. Please login again.';

  @override
  String get transactionFormAmountRequiredPrompt => 'Please enter an amount';

  @override
  String get transactionFormAmountInvalidNumber =>
      'Please enter a valid number';

  @override
  String get transactionFormAmountTooSmall => 'Amount must be greater than 0';

  @override
  String get transactionFormCreateSuccessOnline =>
      'Transaction created successfully';

  @override
  String get transactionFormCreateSuccessOffline =>
      'Transaction saved (will sync when online)';

  @override
  String get transactionFormCreateFailed => 'Failed to create transaction';

  @override
  String transactionFormGenericError(String error) {
    return 'Error: $error';
  }

  @override
  String get transactionFormLess => 'Less';

  @override
  String get transactionFormMore => 'More';

  @override
  String get transactionFormDateHelper => 'Optional (default: today)';

  @override
  String get transactionFormNameHelper => 'Optional (default: SureApp)';

  @override
  String get transactionFormCategoryLoading => 'Loading categories…';

  @override
  String get transactionFormCategoryHelper => 'Optional';

  @override
  String get transactionFormNoCategory => 'No category';

  @override
  String get transactionFormCreateButton => 'Create Transaction';

  @override
  String get transactionFormAmountHelper => 'Required';

  @override
  String get logViewerClearConfirm =>
      'Are you sure you want to clear all logs?';

  @override
  String get logViewerClear => 'Clear';

  @override
  String get chatConversationEditTitle => 'Edit Title';

  @override
  String get chatConversationTitleLabel => 'Chat Title';

  @override
  String get chatConversationRefreshTooltip => 'Refresh';

  @override
  String get chatConversationLoadError => 'Failed to load chat';

  @override
  String get navEnableAiChatTitle => 'Turn on AI Chat?';

  @override
  String get navEnableAiChatContent =>
      'AI Chat is currently disabled in your account settings. Would you like to turn it on now?';

  @override
  String get navEnableAiChatNotNow => 'Not now';

  @override
  String get navEnableAiChatConfirm => 'Turn on AI';

  @override
  String get navEnableAiChatFailed => 'Unable to enable AI right now.';

  @override
  String get transactionsListEditTooltip => 'Edit transaction';

  @override
  String get connectivitySignInToSync => 'Please sign in to sync transactions';

  @override
  String get connectivitySyncSuccess => 'Transactions synced successfully';

  @override
  String get connectivitySyncFailed =>
      'Failed to sync transactions. Please try again.';

  @override
  String get connectivityAuthFailed =>
      'Unable to authenticate. Please try again.';

  @override
  String ssoOnboardingSignedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get ssoOnboardingGoogleVerified => 'Google account verified';

  @override
  String get ssoOnboardingLinkCredentialsNote =>
      'Enter your existing account credentials to link with Google Sign-In.';

  @override
  String get ssoOnboardingPendingInvitationNote =>
      'You have a pending invitation. Accept it to join an existing household.';

  @override
  String get ssoOnboardingCreateIdentityNote =>
      'Create a new account using your Google identity.';

  @override
  String get ssoOnboardingFirstNameRequired => 'First name is required';

  @override
  String get ssoOnboardingLastNameRequired => 'Last name is required';

  @override
  String get backendConfigTimeout =>
      'Connection timeout. Please check the URL and try again.';

  @override
  String get backendConfigSuccess => 'Connection successful!';

  @override
  String backendConfigServerError(int code) {
    return 'Server responded with status $code. Please check if this is a Sure backend server.';
  }

  @override
  String backendConfigConnectionFailed(String error) {
    return 'Connection failed: $error';
  }

  @override
  String backendConfigSaveFailed(String error) {
    return 'Failed to save URL: $error';
  }

  @override
  String get backendConfigUrlRequired => 'Please enter a backend URL';

  @override
  String get backendConfigUrlScheme =>
      'URL must start with http:// or https://';

  @override
  String get backendConfigUrlInvalid => 'Please enter a valid URL';

  @override
  String get backendConfigHeadersHelp =>
      'Headers are sent by the app with API requests. External browser SSO pages may not receive them.';

  @override
  String get recentTransactionsUnknownAccount => 'Unknown Account';

  @override
  String get accountDetailUnavailable =>
      'Account details are temporarily unavailable';

  @override
  String chatListMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String chatListHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String chatListDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get chatConversationStartFailed =>
      'Failed to start conversation. Please try again.';

  @override
  String get moreBudgets => 'Budgets';

  @override
  String get moreBudgetsSubtitle => 'Budgeted vs. actual spending by category';

  @override
  String get budgetsTitle => 'Budgets';

  @override
  String get budgetsPreviousMonth => 'Previous month';

  @override
  String get budgetsNextMonth => 'Next month';

  @override
  String get budgetsBudgeted => 'Budgeted';

  @override
  String get budgetsActual => 'Actual';

  @override
  String get budgetsRemaining => 'Remaining';

  @override
  String get budgetsIncome => 'Income';

  @override
  String budgetsExpectedIncome(String amount) {
    return 'Expected $amount';
  }

  @override
  String budgetsOfAmount(String amount) {
    return 'of $amount';
  }

  @override
  String budgetsAmountLeft(String amount) {
    return '$amount left';
  }

  @override
  String budgetsOverBy(String amount) {
    return '$amount over';
  }

  @override
  String budgetsRolledOver(String amount) {
    return '+$amount rolled over';
  }

  @override
  String get budgetsSharedBudget => 'Shared budget';

  @override
  String get budgetsNoLimit => 'No budget';

  @override
  String get budgetsCategoriesTitle => 'Categories';

  @override
  String budgetsFilterOverBudget(int count) {
    return 'Over budget ($count)';
  }

  @override
  String get budgetsOverBudget => 'Over budget';

  @override
  String get budgetsNearLimit => 'Near limit';

  @override
  String budgetsBudgetNumber(int number) {
    return 'Budget $number';
  }

  @override
  String budgetsNoBudgetTitle(String month) {
    return 'No budget for $month';
  }

  @override
  String get budgetsNoBudgetMessage =>
      'Budgets are created in Sure on the web. Open Budgets there to set one up for this month.';

  @override
  String get budgetsNotSetUpMessage =>
      'No spending limits are set for this month yet. Set them up in Sure on the web.';

  @override
  String get budgetsNoCategories =>
      'No budgeted categories or spending this month.';

  @override
  String get budgetsOfflineTitle => 'You\'re offline';

  @override
  String get budgetsOfflineMessage =>
      'Connect to the internet to load this month\'s budget.';

  @override
  String get budgetsOfflineCached =>
      'Offline. Showing the figures loaded earlier.';

  @override
  String get budgetsRefreshFailed =>
      'Couldn\'t refresh. Showing the figures loaded earlier.';

  @override
  String get budgetsLoadFailed => 'Couldn\'t load budgets';

  @override
  String get budgetsSessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String budgetCategoryTransactionsEmpty(String month) {
    return 'No transactions in this category for $month.';
  }

  @override
  String get budgetCategoryTransactionsLoadMore => 'Load more';

  @override
  String get budgetCategoryTransactionsLoadFailed =>
      'Couldn\'t load transactions';

  @override
  String get moreCashFlow => 'Cash Flow';

  @override
  String get moreCashFlowSubtitle => 'Income, spending and savings by category';

  @override
  String get cashFlowTitle => 'Cash Flow';

  @override
  String get cashFlowPeriodCurrentMonth => 'This month';

  @override
  String get cashFlowPeriodLastMonth => 'Last month';

  @override
  String get cashFlowPeriodLast30Days => 'Last 30 days';

  @override
  String get cashFlowPeriodLast90Days => 'Last 90 days';

  @override
  String get cashFlowPeriodCurrentYear => 'Year to date';

  @override
  String get cashFlowPeriodLast365Days => 'Last 365 days';

  @override
  String get cashFlowIncome => 'Income';

  @override
  String get cashFlowExpenses => 'Expenses';

  @override
  String get cashFlowNetSavings => 'Net savings';

  @override
  String cashFlowSavingsRate(String rate) {
    return '$rate savings rate';
  }

  @override
  String get cashFlowExpensesByCategory => 'Expenses by category';

  @override
  String get cashFlowIncomeByCategory => 'Income by category';

  @override
  String cashFlowShareOfExpenses(String percent) {
    return '$percent of expenses';
  }

  @override
  String cashFlowShareOfIncome(String percent) {
    return '$percent of income';
  }

  @override
  String get cashFlowEmpty => 'No income or expenses in this period';

  @override
  String get cashFlowEmptySubtitle => 'Try another period or pull to refresh.';

  @override
  String get cashFlowNoExpenses => 'No expenses in this period';

  @override
  String get cashFlowNoIncome => 'No income in this period';

  @override
  String get cashFlowLoadFailed => 'Couldn\'t load cash flow';

  @override
  String get cashFlowOffline =>
      'You\'re offline. Cash flow is calculated by your Sure server, so it needs a connection.';

  @override
  String get cashFlowOutdated => 'Outdated';

  @override
  String get cashFlowTransactionsEmpty => 'No transactions in this period';

  @override
  String get cashFlowTransactionsLoadFailed => 'Couldn\'t load transactions';

  @override
  String get splitBadge => 'Split';

  @override
  String get splitSectionTitle => 'Split entries';

  @override
  String get splitSectionDescription =>
      'This transaction has been split into the following entries.';

  @override
  String get splitChildTitle => 'Part of split';

  @override
  String get splitChildDescription =>
      'This entry is part of a split transaction. Edit the split to change it.';

  @override
  String get splitChildEditLocked =>
      'Split entries can\'t be edited directly. Use Edit split below.';

  @override
  String get splitStatusUnknownLocked =>
      'Checking whether this transaction is split. The fields stay locked until that finishes.';

  @override
  String get splitUncategorized => '(uncategorized)';

  @override
  String get splitTransactionButton => 'Split transaction';

  @override
  String get splitTransactionDescription =>
      'Split this transaction into multiple entries with different categories and amounts.';

  @override
  String get splitEditButton => 'Edit split';

  @override
  String get splitUnsplitButton => 'Unsplit';

  @override
  String get splitUnsplitTitle => 'Unsplit transaction';

  @override
  String get splitUnsplitConfirm =>
      'This will remove all split entries and restore the original transaction.';

  @override
  String get splitUnsplitSuccess => 'Transaction unsplit successfully';

  @override
  String get splitUnsplitFailed => 'Failed to unsplit transaction';

  @override
  String get splitOfflineNotice =>
      'Connect to the internet to load or edit split details.';

  @override
  String get splitLoadFailed => 'Couldn\'t load split details.';

  @override
  String get splitEditorNewTitle => 'Split transaction';

  @override
  String get splitEditorEditTitle => 'Edit split';

  @override
  String get splitEditorOriginalAmount => 'Original amount';

  @override
  String splitEditorRowLabel(int number) {
    return 'Split #$number';
  }

  @override
  String get splitEditorNameLabel => 'Name';

  @override
  String get splitEditorNamePlaceholder => 'Split name';

  @override
  String get splitEditorNameRequired => 'Name is required';

  @override
  String get splitEditorAmountLabel => 'Amount';

  @override
  String get splitEditorAmountHelper =>
      'Enter amounts in the same direction as the original transaction. Use a minus sign for a part that goes the other way.';

  @override
  String get splitEditorAmountRequired => 'Amount is required';

  @override
  String get splitEditorAmountInvalid => 'Enter a valid amount';

  @override
  String get splitEditorAmountZero => 'Amount can\'t be zero';

  @override
  String splitEditorAmountTooPrecise(int decimals) {
    return 'Use at most $decimals decimal places';
  }

  @override
  String get splitEditorCategoryLabel => 'Category';

  @override
  String get splitEditorAddRow => 'Add split';

  @override
  String get splitEditorRemoveRow => 'Remove split';

  @override
  String get splitEditorRemaining => 'Remaining';

  @override
  String get splitEditorAmountsMustMatch =>
      'Split amounts must equal the original transaction amount.';

  @override
  String get splitEditorSubmitNew => 'Split transaction';

  @override
  String get splitEditorSubmitEdit => 'Update split';

  @override
  String get splitEditorSaved => 'Transaction split successfully';

  @override
  String get splitEditorUpdated => 'Split updated successfully';

  @override
  String get splitEditorSaveFailed => 'Failed to save split';

  @override
  String get splitEditorOffline =>
      'You\'re offline. Splits can only be saved while connected.';

  @override
  String get transactionsListSplitDeleteBlocked =>
      'Unsplit this transaction before deleting it.';

  @override
  String get transactionsListSplitStatusUnknown =>
      'Couldn\'t check whether this transaction is split. Please try again.';

  @override
  String get localModeEntryTitle => 'Sure Personal Finance';

  @override
  String get localModeEntrySubtitle =>
      'Offline local ledger, WeChat bill dedup and category insights';

  @override
  String get localModeRecommendedBadge => 'Recommended';

  @override
  String get localModeRecommendedTitle => 'Local-Only Mode';

  @override
  String get localModeFeatureImport => 'Import WeChat bills (CSV / XLSX)';

  @override
  String get localModeFeatureDedup =>
      'Duplicate checks before import, manual edits never overwritten';

  @override
  String get localModeFeatureCategory =>
      'Auto-categorized spending, real income and expenses by month';

  @override
  String get localModeEnterButton => 'Start Local Ledger';

  @override
  String get localModeContinueButton => 'Continue Local Ledger';

  @override
  String get localModeConnectServerTitle => 'Connect to your Sure server';

  @override
  String get localModeConnectServerSubtitle =>
      'Already have a server address and account? Sync across devices.';

  @override
  String get localModeConnectServerButton => 'Configure Server & Sign In';

  @override
  String get localModePrivacyFooter =>
      'Zero telemetry · Zero network calls · Bills stay on your phone';

  @override
  String get localModeInitFailed =>
      'Local database could not be initialized. Check free storage and try again.';

  @override
  String get localModeBadge => 'Local Mode';

  @override
  String get localModeSwitchToServer => 'Connect Sure server';

  @override
  String get localModeSwitchToLocal => 'Switch to local-only mode';

  @override
  String get navLocalOverview => 'Overview';

  @override
  String get navLocalImport => 'Import';

  @override
  String get wechatImportTitle => 'Import WeChat Bill';

  @override
  String get wechatImportSelectFile => 'Choose WeChat Bill (CSV / XLSX)';

  @override
  String get wechatImportSelectFileHint =>
      'WeChat-exported .csv or .xlsx. UTF-8 and GBK/GB18030 detected automatically.';

  @override
  String get wechatImportTargetAccount => 'Target Account';

  @override
  String get wechatImportAccountSwitch => 'Change';

  @override
  String get wechatImportGuideTitle => 'How do I export a bill from WeChat?';

  @override
  String get wechatImportGuideStep1 =>
      '1. WeChat → Me → Services → Wallet → Bills';

  @override
  String get wechatImportGuideStep2 =>
      '2. Top-right “Common Questions” → Download bill';

  @override
  String get wechatImportGuideStep3 =>
      '3. Choose “For personal reconciliation” and save the file to your phone';

  @override
  String get wechatImportHistoryHeader => 'Import History & Batch Revert';

  @override
  String wechatImportBatchSummary(int inserted, int skipped, int refunds) {
    return '$inserted added · $skipped skipped · $refunds refunds';
  }

  @override
  String get wechatImportBatchRevert => 'Revert';

  @override
  String get wechatImportBatchReverted => 'Reverted';

  @override
  String get wechatImportBatchRevertTitle => 'Revert this import?';

  @override
  String wechatImportBatchRevertConfirm(int count) {
    return 'This will delete $count newly imported records in this batch. Historical batches and manually created transactions will not be affected. You can re-import the same file afterwards.';
  }

  @override
  String wechatImportBatchRevertConfirmWithModified(
      int count, int modifiedCount) {
    return 'This will delete $count newly imported records in this batch (including $modifiedCount records you manually edited). Historical batches and manually created transactions will not be affected. You can re-import the same file afterwards.';
  }

  @override
  String wechatImportBatchRevertModifiedWarning(int count) {
    return 'The $count categories/notes you edited will also be deleted (remembered merchant rules are kept).';
  }

  @override
  String get wechatImportBatchRevertAction => 'Revert batch';

  @override
  String wechatImportBatchRevertDone(int count) {
    return 'Reverted $count records';
  }

  @override
  String get wechatImportBatchRevertFailed =>
      'Revert failed. No records were deleted.';

  @override
  String get wechatImportHistoryEmpty => 'No WeChat bills imported yet';

  @override
  String get wechatImportHistoryEmptySubtitle =>
      'Tap the button above to pick a CSV or XLSX downloaded from WeChat. You can review duplicates before committing.';

  @override
  String get wechatImportErrorHeaderNotFound =>
      'This does not look like a WeChat bill (missing columns such as transaction time, type or counterparty). Re-export it from WeChat.';

  @override
  String get wechatImportErrorLegacyXls =>
      'This file is password protected or an old .xls workbook. Use the original CSV or an unencrypted XLSX exported by WeChat.';

  @override
  String get wechatImportErrorPermission =>
      'No permission to read files. Allow document access in the system dialog and try again.';

  @override
  String get wechatImportErrorGeneric =>
      'Could not read this file. Please try another export.';

  @override
  String get wechatImportParsing => 'Parsing and checking duplicates…';

  @override
  String get wechatImportPreviewTitle => 'Import Preview & Dedup';

  @override
  String get wechatImportPreviewNetExpense => 'Net expense';

  @override
  String get wechatImportPreviewIncome => 'Income';

  @override
  String get wechatImportPreviewNetSavings => 'Net balance';

  @override
  String wechatImportPreviewRefundCount(int count) {
    return '$count refund offsets';
  }

  @override
  String wechatImportPreviewRefundExcess(String amount) {
    return 'Net refund inflow of $amount this period (original spend in an earlier period)';
  }

  @override
  String wechatImportPreviewTransferCount(int count) {
    return '$count neutral/internal transfers excluded from spending';
  }

  @override
  String wechatImportPreviewErrorBanner(int count) {
    return '$count rows could not be parsed. Tap to review.';
  }

  @override
  String wechatImportPreviewDuplicateFileWarning(String date) {
    return 'This file was already imported on $date. Rows with the same transaction IDs will be skipped.';
  }

  @override
  String wechatImportFilterNew(int count) {
    return 'New ($count)';
  }

  @override
  String wechatImportFilterSkipped(int count) {
    return 'Skipped ($count)';
  }

  @override
  String wechatImportFilterRefund(int count) {
    return 'Refunds ($count)';
  }

  @override
  String wechatImportFilterError(int count) {
    return 'Errors ($count)';
  }

  @override
  String wechatImportConfirmCommit(int count) {
    return 'Confirm Import ($count)';
  }

  @override
  String get wechatImportConfirmNothing => 'Nothing to import (0)';

  @override
  String wechatImportCommitFooter(int count, int refunds, int skipped) {
    return '$count will be added ($refunds refunds, $skipped skipped)';
  }

  @override
  String get wechatImportCommitting => 'Writing to your local ledger…';

  @override
  String wechatImportCommitDone(int count) {
    return 'Imported $count records';
  }

  @override
  String get wechatImportCommitFailed =>
      'Could not write to your local ledger. Nothing was saved, please retry.';

  @override
  String get wechatImportDuplicateReason =>
      'Transaction ID already exists; kept existing category without overwriting';

  @override
  String get wechatImportDuplicateProtectedReason =>
      'Transaction ID already exists; your manual edits were kept';

  @override
  String get wechatImportZeroAmountIgnored =>
      'Ignored (¥0.00): zero-amount transaction skipped';

  @override
  String get wechatImportInTransitReason =>
      'Payment not completed yet, skipped';

  @override
  String get wechatImportStatusSkipped => 'Skipped';

  @override
  String get wechatImportStatusZero => 'Ignored (zero amount)';

  @override
  String get wechatImportStatusInTransit => 'Not completed';

  @override
  String get wechatImportStatusRefund => 'Refund offset';

  @override
  String get wechatImportStatusError => 'Unparsable';

  @override
  String get wechatImportStatusMerchantRule => 'Merchant memory';

  @override
  String wechatImportRowErrorTitle(int row) {
    return 'Line $row · skipped';
  }

  @override
  String wechatImportRowRawSummary(String summary) {
    return 'Original: $summary';
  }

  @override
  String get wechatImportEmptyFilterNew => 'No new records to add';

  @override
  String get wechatImportEmptyFilterSkipped =>
      'No duplicates or ignored records';

  @override
  String get wechatImportEmptyFilterRefund => 'No refunds in this file';

  @override
  String get wechatImportEmptyFilterError =>
      'Every row parsed successfully, no errors';

  @override
  String get wechatImportAllErrors =>
      'No valid rows could be parsed. Check the reasons below.';

  @override
  String get localCashFlowTitle => 'Monthly Cash Flow';

  @override
  String get localCashFlowNetBalance => 'Net balance';

  @override
  String get localCashFlowTotalIncome => 'Total income';

  @override
  String get localCashFlowTotalExpenses => 'Total expenses';

  @override
  String localCashFlowRefundOffsetNotice(String amount, int count) {
    return 'Includes $amount of refunds, already offset against spending; $count internal transfers excluded';
  }

  @override
  String localCashFlowRefundExcessNotice(String amount) {
    return 'Net refund inflow of $amount this period (original spend in an earlier period)';
  }

  @override
  String get localCashFlowNoNetExpense =>
      'No net spending this period. Switch to Income or review refund records.';

  @override
  String localCashFlowEmptyTitle(String month) {
    return 'No records in $month';
  }

  @override
  String get localCashFlowEmptySubtitle =>
      'Import a WeChat bill to see real income, spending and category shares.';

  @override
  String get localCashFlowLoadFailed => 'Could not load your statistics';

  @override
  String localCashFlowCategoryTransactions(int count) {
    return '$count transactions';
  }

  @override
  String localCashFlowDrillDownTitle(String category) {
    return '$category';
  }

  @override
  String get localCashFlowDrillDownEmpty => 'No transactions in this category';

  @override
  String get localLedgerTitle => 'All Transactions';

  @override
  String get localLedgerSearchHint => 'Search merchant, note or transaction ID';

  @override
  String get localLedgerEmpty => 'No transactions yet';

  @override
  String get localLedgerLoadFailed => 'Could not load transactions';

  @override
  String get localLedgerLoadMore => 'Load more';

  @override
  String get localMoreImportRules => 'Merchant Rules';

  @override
  String get localMoreImportRulesSubtitle =>
      'Categories remembered per merchant';

  @override
  String get localMoreServer => 'Connect Sure Server';

  @override
  String get localMoreServerSubtitle =>
      'Sync across devices with your own server';

  @override
  String get txDetailTitle => 'Transaction & Category';

  @override
  String get txDetailCurrentCategory => 'Current category';

  @override
  String get txDetailChangeCategory => 'Change';

  @override
  String get txDetailTime => 'Time';

  @override
  String get txDetailProduct => 'Description';

  @override
  String get txDetailPaymentMethod => 'Payment method';

  @override
  String get txDetailType => 'Type';

  @override
  String get txDetailStatus => 'Status';

  @override
  String get txDetailExternalId => 'WeChat transaction ID';

  @override
  String get txDetailNotes => 'Notes';

  @override
  String get txDetailEditNotes => 'Edit';

  @override
  String get txDetailCopyId => 'Copy transaction ID';

  @override
  String get txDetailIdCopied => 'Transaction ID copied';

  @override
  String get txDetailModifyCategory => 'Change category';

  @override
  String get txDetailRememberMerchant =>
      'Remember this merchant for future imports';

  @override
  String txDetailRememberMerchantHint(String merchant, String category) {
    return 'Future imports from “$merchant” will default to “$category”';
  }

  @override
  String get txDetailRememberUnavailable =>
      'This transaction has no usable merchant name, so no rule can be remembered.';

  @override
  String get txDetailTransferNotice =>
      'Categorized as an internal transfer, this amount will be excluded from monthly income and spending.';

  @override
  String get txDetailSaveCategory => 'Save category';

  @override
  String txDetailSaved(String category) {
    return 'Updated to “$category”; future imports of this merchant will be categorized automatically';
  }

  @override
  String get txDetailSaveFailed => 'Save failed, please retry';

  @override
  String get txDetailStatusManualLocked => 'Manually edited';

  @override
  String get txDetailStatusMerchantRule => 'Merchant memory';

  @override
  String get txDetailStatusKeywordRule => 'Auto-categorized';

  @override
  String get txDetailStatusUnclassified => 'Uncategorized';

  @override
  String get txDetailEmptyValue => '—';

  @override
  String get wechatImportSelectFileButton => 'Choose Bill File';

  @override
  String get wechatImportPickerTitle => 'Choose a local WeChat bill file';

  @override
  String get localCashFlowCategoryTotal => 'Total in categories';

  @override
  String localCashFlowUnattributedRefund(String amount) {
    return '$amount of refunds matched no purchase and is deducted from total expenses, not from any category';
  }

  @override
  String get aiMoreSectionTitle => 'AI Assist (Optional)';

  @override
  String get aiMoreSettingsTitle => 'AI Auto-Categorize (Optional)';

  @override
  String get aiMoreSettingsSubtitle =>
      'Redacted merchant suggestions & model settings';

  @override
  String get aiMoreReviewTitle => 'Pending AI Category Suggestions';

  @override
  String get aiMoreReviewSubtitle => 'Review uncategorized merchants in batch';

  @override
  String aiMoreReviewCountBadge(int count) {
    return '$count items';
  }

  @override
  String get aiMoreScanTitle => 'Receipt & Bill Screenshot Scan';

  @override
  String get aiMoreScanSubtitle =>
      'Pick a screenshot or receipt photo to parse';

  @override
  String get aiStatusOffOffline => 'Off · Offline';

  @override
  String aiStatusOnModel(String model) {
    return 'On · $model';
  }

  @override
  String get aiImportCardTitle => 'Scan Bill or Receipt Image (Optional AI)';

  @override
  String get aiImportCardSubtitle =>
      'Supports WeChat/bank screenshots and paper receipts. Requires your own vision model key; only the selected image is sent.';

  @override
  String get aiImportCardButton => 'Choose Screenshot or Receipt';

  @override
  String get aiGateDialogTitle => 'AI Model Key Required';

  @override
  String get aiGateDialogBody =>
      'Screenshot scanning is optional and disabled by default so the app stays offline. When enabled, only the single image you pick is sent to your configured vision model without cloud storage.';

  @override
  String get aiGateDialogVisionMissing =>
      'Please add a vision model name (e.g. qwen-vl-plus or gpt-4o-mini) in AI settings before scanning screenshots.';

  @override
  String get aiGateDialogStayOffline => 'Keep Offline';

  @override
  String get aiGateDialogGoSettings => 'Configure AI Key';

  @override
  String get aiGateDialogGoVisionModel => 'Add Vision Model';

  @override
  String get aiSettingsTitle => 'AI Assist Settings';

  @override
  String get aiSettingsPrivacyBannerTitle => 'Local-First Privacy Guarantee';

  @override
  String get aiSettingsPrivacyBannerBody =>
      'Disabled by default with zero outbound requests. Only redacted merchant summaries are sent on your action—transaction IDs, card numbers, phone numbers, and full bills are never uploaded.';

  @override
  String get aiSettingsMasterToggle =>
      'Enable AI Categorization & Receipt Scan (Optional)';

  @override
  String get aiSettingsMasterToggleSubtitle =>
      'When off, the app stays 100% offline using local rules only';

  @override
  String get aiSettingsProviderPresets => 'Provider Presets (Tap to Fill)';

  @override
  String get aiSettingsPresetCustom => 'Custom';

  @override
  String get aiSettingsBaseUrlLabel => 'Base URL';

  @override
  String get aiSettingsBaseUrlHint => 'https://api.deepseek.com/v1';

  @override
  String get aiSettingsTextModelLabel => 'Text Model (for categorization)';

  @override
  String get aiSettingsVisionModelLabel =>
      'Vision Model (optional, for receipt scan)';

  @override
  String get aiSettingsVisionModelHint =>
      'Leave blank for text categorization only';

  @override
  String get aiSettingsApiKeyLabel => 'API Key (stored encrypted on device)';

  @override
  String get aiSettingsApiKeyHelper => 'Encrypted locally via Android Keystore';

  @override
  String get aiSettingsApiKeyClear => 'Clear';

  @override
  String get aiSettingsRedactSection => 'Redaction & Outbound Control';

  @override
  String get aiSettingsHideExactAmount =>
      'Omit exact amount (send range bucket only)';

  @override
  String get aiSettingsHideExactAmountSubtitle =>
      'For example, ¥38.50 is redacted to \"10-50 CNY\"';

  @override
  String get aiSettingsPreviewTitle => 'Redacted Outbound Payload Preview';

  @override
  String get aiSettingsPreviewExcluded =>
      'Always stripped: transaction ID, card number, phone number, account ID';

  @override
  String get aiSettingsTestConnection => 'Test Connection';

  @override
  String get aiSettingsTesting => 'Testing…';

  @override
  String aiSettingsTestSuccess(int ms) {
    return 'Connected: model responded normally ($ms ms)';
  }

  @override
  String aiSettingsTestFailedAuth(int code) {
    return 'Connection failed: invalid API key or permission (HTTP $code)';
  }

  @override
  String get aiSettingsTestFailedNetwork =>
      'Connection timed out: check network or Base URL';

  @override
  String get aiSettingsSave => 'Save Settings';

  @override
  String get aiSettingsSaved => 'AI settings saved';

  @override
  String get aiSettingsSavedOffline =>
      'Saved (AI is off; staying 100% offline)';

  @override
  String get aiDetailRequestButton => 'Suggest Category with AI';

  @override
  String get aiDetailPendingBadge => 'AI Suggestion · Pending';

  @override
  String aiDetailConfidence(int percent) {
    return '$percent% confidence';
  }

  @override
  String aiDetailRecommendedCategory(String category) {
    return 'Suggested: $category';
  }

  @override
  String get aiDetailAdoptAndRemember => 'Adopt & Remember';

  @override
  String get aiDetailAdoptOnce => 'Adopt Only';

  @override
  String get aiDetailDismiss => 'Dismiss';

  @override
  String get aiDetailLoading => 'Requesting redacted suggestion…';

  @override
  String aiDetailAdoptedSnack(String category, String merchant) {
    return 'Adopted \"$category\" and remembered \"$merchant\"';
  }

  @override
  String get aiReviewTitle => 'Pending AI Suggestions';

  @override
  String aiReviewSummaryHeader(int count) {
    return '$count uncategorized merchants';
  }

  @override
  String get aiReviewPrivacyHint =>
      'Only normalized merchant, item summary & amount range are sent';

  @override
  String get aiReviewFetchAllButton => 'Fetch AI Suggestions';

  @override
  String aiReviewFetchingProgress(int done, int total) {
    return 'Analyzing $done/$total…';
  }

  @override
  String aiReviewRedactedKey(String key) {
    return 'Redacted key: $key';
  }

  @override
  String aiPreviewCategoriesCount(int count) {
    return '$count local categories';
  }

  @override
  String get aiReviewChangeCategory => 'Change';

  @override
  String get aiReviewSkip => 'Skip';

  @override
  String aiReviewAdoptAll(int count) {
    return 'Adopt All & Remember ($count)';
  }

  @override
  String get aiReviewAdoptAllConfirmTitle => 'Adopt All Suggestions?';

  @override
  String aiReviewAdoptAllConfirmBody(int count) {
    return 'Adopt $count AI suggestions and save local merchant memory rules? Manually edited transactions will never be overwritten.';
  }

  @override
  String get aiReviewEmptyTitle => 'No uncategorized merchants remaining';

  @override
  String get aiScanTitle => 'Scan Receipt Screenshot';

  @override
  String get aiScanPrivacyTitle => 'Single-Image Direct Request';

  @override
  String get aiScanPrivacyBody =>
      'Only the currently selected image will be sent to your configured vision model. Nothing is saved in the cloud.';

  @override
  String get aiScanPickHint =>
      'Pick a bill screenshot or receipt photo (PNG/JPG/WEBP ≤ 4 MB)';

  @override
  String get aiScanPickFromGallery => 'From Photos';

  @override
  String get aiScanPickFromFiles => 'System Files';

  @override
  String aiScanSizeExceeded(String size) {
    return 'Image size ($size) exceeds the 4 MB limit';
  }

  @override
  String get aiScanStartParse => 'Analyze Screenshot';

  @override
  String get aiScanReselect => 'Reselect';

  @override
  String get aiScanReparse => 'Re-analyze';

  @override
  String get aiScanParsing => 'Recognizing amount, merchant and time…';

  @override
  String get aiScanDraftTitle => 'Review Extracted Draft';

  @override
  String get aiScanDirectionExpense => 'Expense';

  @override
  String get aiScanDirectionIncome => 'Income';

  @override
  String get aiScanAmountLabel => 'Amount (CNY)';

  @override
  String get aiScanTimeLabel => 'Transaction Time';

  @override
  String get aiScanMerchantLabel => 'Merchant / Payee';

  @override
  String get aiScanProductLabel => 'Item / Notes';

  @override
  String get aiScanCategoryLabel => 'Suggested Category';

  @override
  String get aiScanReasonTitle => 'AI Visual Rationale';

  @override
  String get aiScanConfirmCommit => 'Confirm & Save';

  @override
  String aiScanCommitDone(String merchant, String amount) {
    return 'Saved: $merchant $amount';
  }

  @override
  String get aiScanDuplicateTitle => 'Possible Duplicate Detected';

  @override
  String get aiScanDuplicateSkip => 'Skip Import';

  @override
  String get aiScanDuplicateForce => 'Save as New Anyway';

  @override
  String aiReviewReadyHint(int count) {
    return '$count suggestion(s) ready (adopting also remembers the merchant)';
  }

  @override
  String aiReviewAdoptAllDone(int count) {
    return 'Adopted $count suggestion(s) and saved merchant memory';
  }

  @override
  String get aiSettingsVisionUnsupportedDeepseek =>
      'DeepSeek does not support image scanning yet; use it for categorization or fill in a vision model';

  @override
  String get aiSettingsModelNameMissing => 'No text model name configured yet';

  @override
  String get aiSettingsKeyMissing => 'No API key configured yet';

  @override
  String get aiReviewNoSuggestionYet => 'No suggestion yet';

  @override
  String get aiReviewFetchFailed => 'Could not fetch suggestions, tap to retry';

  @override
  String get aiDetailFetchFailed =>
      'Could not fetch a suggestion. Retry, or pick a category manually below.';

  @override
  String get aiScanAmountInvalid => 'Enter a valid amount greater than 0';

  @override
  String get aiScanCommitFailed =>
      'Could not write to your local ledger. Nothing was saved.';

  @override
  String get aiScanParseFailed =>
      'Could not read this screenshot. Retry, or import the bill file instead.';

  @override
  String aiScanCurrentModel(String model) {
    return 'Current model: $model';
  }

  @override
  String aiScanExistingRecord(String date, String merchant, String amount) {
    return 'Existing: $date · $merchant · $amount';
  }

  @override
  String aiScanDraftRecord(String date, String merchant, String amount) {
    return 'Draft: $date · $merchant · $amount';
  }

  @override
  String aiScanExistingRecordSource(
      String source, String date, String merchant, String amount) {
    return 'Existing ($source): $date · $merchant · $amount';
  }

  @override
  String get aiSourceWechat => 'WeChat bill';

  @override
  String get aiSourceBank => 'Bank statement';

  @override
  String get aiSourceWechatNotify => 'WeChat notification';

  @override
  String get aiSourceBankNotify => 'Bank notification';

  @override
  String get aiSourceReceipt => 'Screenshot';

  @override
  String get aiSourceManual => 'Manual entry';

  @override
  String get aiSourceSeed => 'Sample data';

  @override
  String get aiSourceImported => 'Imported';

  @override
  String get aiSourceServer => 'Synced';

  @override
  String get aiSourceOther => 'Other source';
}
