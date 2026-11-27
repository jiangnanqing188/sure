import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_sv.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('sv'),
    Locale('zh')
  ];

  /// Application title shown in the OS task switcher.
  ///
  /// In en, this message translates to:
  /// **'Sure Finances'**
  String get appTitle;

  /// Generic cancel action label.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Generic save/confirm action label.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// Generic retry action label.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get commonTryAgain;

  /// Generic delete action label.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// Label for the 'All' filter chip (currency filter, category filter, etc.).
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get commonAll;

  /// Generic refresh action label.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get commonRefresh;

  /// Generic close/dismiss action label.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// Generic undo action label.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// Suggested chat prompt on the empty assistant screen.
  ///
  /// In en, this message translates to:
  /// **'What is my current net worth?'**
  String get chatSuggestionNetWorth;

  /// Suggested chat prompt on the empty assistant screen.
  ///
  /// In en, this message translates to:
  /// **'How has my spending changed this month?'**
  String get chatSuggestionSpending;

  /// Suggested chat prompt on the empty assistant screen.
  ///
  /// In en, this message translates to:
  /// **'How can I improve my savings rate?'**
  String get chatSuggestionSavings;

  /// Suggested chat prompt on the empty assistant screen.
  ///
  /// In en, this message translates to:
  /// **'What are my biggest expenses lately?'**
  String get chatSuggestionExpenses;

  /// Label for the email text field on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get loginEmailLabel;

  /// Validation error when email field is empty.
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get loginEmailRequired;

  /// Validation error when email format is invalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get loginEmailInvalid;

  /// Label for the password field on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPasswordLabel;

  /// Validation error when password field is empty.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get loginPasswordRequired;

  /// Primary sign-in button label.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginSignIn;

  /// Google SSO button label.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get loginSignInWithGoogle;

  /// Label for the MFA code input field.
  ///
  /// In en, this message translates to:
  /// **'Authentication Code'**
  String get loginMfaLabel;

  /// Label for the API key input field.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get loginApiKeyLabel;

  /// Bottom navigation label for the Home (dashboard) tab.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom navigation label for the Intro tab.
  ///
  /// In en, this message translates to:
  /// **'Intro'**
  String get navIntro;

  /// Bottom navigation label for the AI assistant tab.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get navAssistant;

  /// Bottom navigation label for the More tab.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// Snackbar message when a sync attempt fails.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get dashboardSyncError;

  /// Snackbar message when a sync attempt fails with retry instruction.
  ///
  /// In en, this message translates to:
  /// **'Sync failed. Please try again.'**
  String get dashboardSyncFailed;

  /// Snackbar message while accounts are being refreshed after a transaction.
  ///
  /// In en, this message translates to:
  /// **'Refreshing accounts…'**
  String get dashboardRefreshing;

  /// Snackbar message shown after accounts refresh completes.
  ///
  /// In en, this message translates to:
  /// **'Accounts updated'**
  String get dashboardAccountsUpdated;

  /// Snackbar message while sync is in progress.
  ///
  /// In en, this message translates to:
  /// **'Syncing data from server…'**
  String get dashboardSyncing;

  /// Label shown in the sync status indicator after a successful sync.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get dashboardSynced;

  /// Error state message when accounts fail to load.
  ///
  /// In en, this message translates to:
  /// **'Failed to load accounts'**
  String get dashboardErrorLoadingAccounts;

  /// Empty state message when no accounts exist.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get dashboardNoAccounts;

  /// Empty state subtitle when no accounts exist.
  ///
  /// In en, this message translates to:
  /// **'Add accounts in the web app to see them here.'**
  String get dashboardNoAccountsSubtitle;

  /// Empty state when the active account filter returns no results.
  ///
  /// In en, this message translates to:
  /// **'No accounts match the current filter'**
  String get dashboardFilterEmpty;

  /// Title for the chat list screen / app bar.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get chatListTitle;

  /// FAB tooltip for creating a new chat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get chatListNewChat;

  /// Empty-state heading on the chat list screen.
  ///
  /// In en, this message translates to:
  /// **'No chats yet'**
  String get chatListEmpty;

  /// Empty-state subtitle on the chat list screen.
  ///
  /// In en, this message translates to:
  /// **'Start a conversation with your AI assistant'**
  String get chatListEmptySubtitle;

  /// Title for the delete-chat confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete Chat'**
  String get chatListDeleteTitle;

  /// Placeholder title for a new conversation before it is saved.
  ///
  /// In en, this message translates to:
  /// **'New Conversation'**
  String get chatConversationNewTitle;

  /// Hint text inside the chat message input field.
  ///
  /// In en, this message translates to:
  /// **'Ask anything about your finances…'**
  String get chatConversationMessageHint;

  /// Greeting shown in a new conversation when the user's first name is known.
  ///
  /// In en, this message translates to:
  /// **'Hi {firstName}, how can I help?'**
  String chatConversationGreetingWithName(String firstName);

  /// Greeting shown in a new conversation when the user's first name is not available.
  ///
  /// In en, this message translates to:
  /// **'Hi there, how can I help?'**
  String get chatConversationGreetingNoName;

  /// App bar title for the new-transaction form.
  ///
  /// In en, this message translates to:
  /// **'New Transaction'**
  String get transactionFormNewTitle;

  /// Label for the transaction type segmented control.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get transactionFormTypeLabel;

  /// Segment label for an expense transaction.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get transactionFormTypeExpense;

  /// Segment label for an income transaction.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get transactionFormTypeIncome;

  /// Label for the amount input field.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get transactionFormAmountLabel;

  /// Validation error when amount is empty.
  ///
  /// In en, this message translates to:
  /// **'Amount is required'**
  String get transactionFormAmountRequired;

  /// Validation error when amount is not a number.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid amount'**
  String get transactionFormAmountInvalid;

  /// Label for the date picker field.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get transactionFormDateLabel;

  /// Label for the transaction name/payee field.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get transactionFormNameLabel;

  /// Label for the category picker field.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get transactionFormCategoryLabel;

  /// App bar title for the edit-transaction screen.
  ///
  /// In en, this message translates to:
  /// **'Edit Transaction'**
  String get transactionEditTitle;

  /// Label for the name field in the edit form.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get transactionEditNameLabel;

  /// Validation error when name is empty in edit form.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get transactionEditNameRequired;

  /// Label for the notes field in the edit form.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get transactionEditNotesLabel;

  /// Label for the category field in the edit form.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get transactionEditCategoryLabel;

  /// Label for the merchant field in the edit form.
  ///
  /// In en, this message translates to:
  /// **'Merchant'**
  String get transactionEditMerchantLabel;

  /// Label for the tags field in the edit form.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get transactionEditTagsLabel;

  /// In-progress label shown on the save button while saving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get transactionEditSaving;

  /// Title for the single-transaction delete confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete Transaction'**
  String get transactionsListDeleteTitle;

  /// Body of the delete confirmation dialog for a named transaction.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{name}\"?'**
  String transactionsListDeleteSingleContent(String name);

  /// Title for the multi-transaction delete confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete Transactions'**
  String get transactionsListDeleteMultiTitle;

  /// Body of the multi-transaction delete confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete the selected transactions?'**
  String get transactionsListDeleteMultiContent;

  /// Empty-state message when no transactions exist.
  ///
  /// In en, this message translates to:
  /// **'No transactions'**
  String get transactionsListEmpty;

  /// Snackbar message when the API returns an auth failure.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed: Please log in again'**
  String get transactionsListAuthFailed;

  /// Empty-state heading when an account has no transactions.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get transactionsListNoTransactionsYet;

  /// Empty-state subtitle prompting the user to add their first transaction.
  ///
  /// In en, this message translates to:
  /// **'Tap + to add your first transaction'**
  String get transactionsListEmptyAddFirst;

  /// Empty state shown when category filter returns no transactions.
  ///
  /// In en, this message translates to:
  /// **'No transactions match this category'**
  String get transactionsListNoCategoryMatch;

  /// Button label on the transactions error state.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get transactionsListRetry;

  /// Snackbar after a single transaction is deleted.
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted'**
  String get transactionsListDeletedSuccess;

  /// Snackbar when deleting a single transaction fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete transaction'**
  String get transactionsListSingleDeleteFailed;

  /// Snackbar message after multiple transactions are deleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Deleted {count} transaction} other{Deleted {count} transactions}}'**
  String transactionsListDeletedMulti(int count);

  /// Snackbar when multi-delete fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete transactions'**
  String get transactionsListDeleteFailed;

  /// Snackbar when delete fails due to missing token.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete: No access token'**
  String get transactionsListDeleteNoToken;

  /// Title for the undo-transaction dialog.
  ///
  /// In en, this message translates to:
  /// **'Undo Transaction'**
  String get transactionsListUndoTitle;

  /// Confirmation question for removing a pending transaction.
  ///
  /// In en, this message translates to:
  /// **'Remove this pending transaction?'**
  String get transactionsListUndoRemovePending;

  /// Confirmation question for restoring a transaction.
  ///
  /// In en, this message translates to:
  /// **'Restore this transaction?'**
  String get transactionsListUndoRestoreConfirm;

  /// Snackbar after a pending transaction is removed.
  ///
  /// In en, this message translates to:
  /// **'Pending transaction removed'**
  String get transactionsListUndoPendingRemoved;

  /// Snackbar after a transaction is restored.
  ///
  /// In en, this message translates to:
  /// **'Transaction restored'**
  String get transactionsListUndoRestored;

  /// Snackbar when undoing a transaction fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to undo transaction'**
  String get transactionsListUndoFailed;

  /// Settings section header for display/appearance options.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsSectionDisplay;

  /// Settings section header for server/connection options.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get settingsSectionConnection;

  /// Settings section header for data import/export options.
  ///
  /// In en, this message translates to:
  /// **'Data Management'**
  String get settingsSectionDataManagement;

  /// Settings section header for security options.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSectionSecurity;

  /// Settings section header for destructive actions.
  ///
  /// In en, this message translates to:
  /// **'Danger Zone'**
  String get settingsSectionDangerZone;

  /// Label for the theme picker setting.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeLabel;

  /// Theme option: follow system setting.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// Theme option: light mode.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// Theme option: dark mode.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// Label for the custom proxy headers setting.
  ///
  /// In en, this message translates to:
  /// **'Custom Proxy Headers'**
  String get settingsProxyHeadersLabel;

  /// Label for the toggle that masks monetary amounts across the app.
  ///
  /// In en, this message translates to:
  /// **'Hide amounts'**
  String get settingsPrivacyHideAmountsLabel;

  /// Subtitle describing the hide-amounts toggle.
  ///
  /// In en, this message translates to:
  /// **'Mask money values across the app'**
  String get settingsPrivacyHideAmountsContent;

  /// Label for the biometric lock toggle.
  ///
  /// In en, this message translates to:
  /// **'Biometric Lock'**
  String get settingsBiometricLabel;

  /// Title of the dialog to enable biometric lock.
  ///
  /// In en, this message translates to:
  /// **'Enable biometric lock?'**
  String get settingsBiometricEnable;

  /// Body text of the enable-biometric dialog.
  ///
  /// In en, this message translates to:
  /// **'Require biometric authentication when resuming the app.'**
  String get settingsBiometricEnableContent;

  /// Label for the check-for-updates action.
  ///
  /// In en, this message translates to:
  /// **'Check for Updates'**
  String get settingsCheckForUpdates;

  /// Title for the update-available dialog.
  ///
  /// In en, this message translates to:
  /// **'Update Available'**
  String get settingsUpdateAvailableTitle;

  /// Body text for the update-available dialog.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available. Update now?'**
  String settingsUpdateAvailableContent(String version);

  /// Fallback used in the update-available dialog when the store version number is unknown (e.g. 'Version a newer version is available').
  ///
  /// In en, this message translates to:
  /// **'a newer version'**
  String get settingsUpdateNewerVersionFallback;

  /// Confirm button in the update-available dialog.
  ///
  /// In en, this message translates to:
  /// **'Update Now'**
  String get settingsUpdateNow;

  /// Snackbar when no update is available.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version.'**
  String get settingsNoUpdateAvailable;

  /// Snackbar when the update check fails.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates.'**
  String get settingsUpdateError;

  /// Title for the clear-all-data confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data'**
  String get settingsClearDataTitle;

  /// Body text for the clear-all-data dialog.
  ///
  /// In en, this message translates to:
  /// **'This will remove all locally cached data. Your data on the server will not be affected.'**
  String get settingsClearDataContent;

  /// Confirm button in the clear-data dialog.
  ///
  /// In en, this message translates to:
  /// **'Clear Data'**
  String get settingsClearData;

  /// Snackbar after local data is cleared.
  ///
  /// In en, this message translates to:
  /// **'Local data cleared'**
  String get settingsClearDataSuccess;

  /// Title for the delete-account confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get settingsDeleteAccountTitle;

  /// Confirm button in the delete-account dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get settingsDeleteAccount;

  /// Title for the sign-out confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get settingsSignOutTitle;

  /// Body text for the sign-out dialog.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to sign out?'**
  String get settingsSignOutContent;

  /// Confirm button in the sign-out dialog and settings list tile label.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get settingsSignOut;

  /// Label for the debug logs navigation tile.
  ///
  /// In en, this message translates to:
  /// **'Debug Logs'**
  String get settingsDebugLogs;

  /// App bar title for the SSO onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'Link Your Account'**
  String get ssoOnboardingTitle;

  /// Tab label for linking an existing Sure account via SSO.
  ///
  /// In en, this message translates to:
  /// **'Link existing'**
  String get ssoOnboardingTabLink;

  /// Tab label for creating a new Sure account via SSO.
  ///
  /// In en, this message translates to:
  /// **'Create new'**
  String get ssoOnboardingTabCreate;

  /// Label for the first-name field on the SSO onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'First Name'**
  String get ssoOnboardingFirstNameLabel;

  /// Label for the last-name field on the SSO onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'Last Name'**
  String get ssoOnboardingLastNameLabel;

  /// Button label to link an existing account.
  ///
  /// In en, this message translates to:
  /// **'Link Account'**
  String get ssoOnboardingLinkButton;

  /// Button label to create a new account.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get ssoOnboardingCreateButton;

  /// Tab and submit button label when the user has a pending household invitation to accept.
  ///
  /// In en, this message translates to:
  /// **'Accept Invitation'**
  String get ssoOnboardingAcceptInvitation;

  /// App bar title for the account calendar screen.
  ///
  /// In en, this message translates to:
  /// **'Account Calendar'**
  String get calendarTitle;

  /// Section header for the account-type selector on the calendar screen.
  ///
  /// In en, this message translates to:
  /// **'Account Type'**
  String get calendarAccountTypeSection;

  /// Segment label for asset-type accounts on the calendar.
  ///
  /// In en, this message translates to:
  /// **'Assets'**
  String get calendarSegmentAssets;

  /// Segment label for liability-type accounts on the calendar.
  ///
  /// In en, this message translates to:
  /// **'Liabilities'**
  String get calendarSegmentLiabilities;

  /// Placeholder shown in the account dropdown when none is selected.
  ///
  /// In en, this message translates to:
  /// **'Select Account'**
  String get calendarSelectAccount;

  /// Label for the monthly-change metric on the calendar screen.
  ///
  /// In en, this message translates to:
  /// **'Monthly Change'**
  String get calendarMonthlyChange;

  /// Empty-state message when no transactions exist for the selected day.
  ///
  /// In en, this message translates to:
  /// **'No transactions on this day'**
  String get calendarNoTransactions;

  /// Menu item title for Account Calendar in the More screen.
  ///
  /// In en, this message translates to:
  /// **'Account Calendar'**
  String get moreCalendar;

  /// Subtitle for the Account Calendar menu item in the More screen.
  ///
  /// In en, this message translates to:
  /// **'View monthly balance changes by account'**
  String get moreCalendarSubtitle;

  /// Menu item title for Recent Transactions in the More screen.
  ///
  /// In en, this message translates to:
  /// **'Recent Transactions'**
  String get moreRecentTransactions;

  /// Subtitle for the Recent Transactions menu item.
  ///
  /// In en, this message translates to:
  /// **'View recent transactions across all accounts'**
  String get moreRecentTransactionsSubtitle;

  /// Heading shown on the biometric lock screen.
  ///
  /// In en, this message translates to:
  /// **'App Locked'**
  String get biometricTitle;

  /// Subtitle shown on the biometric lock screen.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to continue'**
  String get biometricSubtitle;

  /// Button label when biometric prompt is ready.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get biometricUnlock;

  /// Button label while the biometric prompt is in progress.
  ///
  /// In en, this message translates to:
  /// **'Authenticating…'**
  String get biometricAuthenticating;

  /// Button to log out from the biometric lock screen.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get biometricLogOut;

  /// Headline on the backend configuration screen.
  ///
  /// In en, this message translates to:
  /// **'Configuration'**
  String get backendConfigTitle;

  /// Subtitle below the headline on the backend configuration screen.
  ///
  /// In en, this message translates to:
  /// **'Update your Sure server URL'**
  String get backendConfigSubtitle;

  /// Label for the example URLs info box on the config screen.
  ///
  /// In en, this message translates to:
  /// **'Example URLs'**
  String get backendConfigExampleUrlsLabel;

  /// Label for the server URL field on the config screen.
  ///
  /// In en, this message translates to:
  /// **'Sure server URL'**
  String get backendConfigUrlLabel;

  /// Hint text for the server URL field.
  ///
  /// In en, this message translates to:
  /// **'https://app.sure.am'**
  String get backendConfigUrlHint;

  /// Label for the custom proxy headers section on the config screen.
  ///
  /// In en, this message translates to:
  /// **'Custom proxy headers'**
  String get backendConfigProxyHeadersLabel;

  /// Subtitle for the proxy headers expansion tile when no headers are configured.
  ///
  /// In en, this message translates to:
  /// **'Optional headers for a reverse proxy or auth gateway'**
  String get backendConfigProxyHeadersSubtitle;

  /// Subtitle for the proxy headers expansion tile when headers are configured.
  ///
  /// In en, this message translates to:
  /// **'{count} configured'**
  String backendConfigProxyHeadersCount(int count);

  /// Label on the test-connection button while the test is in progress.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get backendConfigTesting;

  /// Button label to test the server connection.
  ///
  /// In en, this message translates to:
  /// **'Test Connection'**
  String get backendConfigTestButton;

  /// Button label to proceed after saving configuration.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get backendConfigContinueButton;

  /// Helper text below the config form.
  ///
  /// In en, this message translates to:
  /// **'You can change this later in the settings.'**
  String get backendConfigChangeHint;

  /// App bar title for the recent transactions screen.
  ///
  /// In en, this message translates to:
  /// **'Recent Transactions'**
  String get recentTransactionsTitle;

  /// Empty-state message on the recent transactions screen.
  ///
  /// In en, this message translates to:
  /// **'No Transactions'**
  String get recentTransactionsEmpty;

  /// Tooltip for the display-limit popup menu on the recent transactions screen.
  ///
  /// In en, this message translates to:
  /// **'Display Limit'**
  String get recentTransactionsDisplayLimit;

  /// Menu item label to show N recent transactions.
  ///
  /// In en, this message translates to:
  /// **'Show {count}'**
  String recentTransactionsShowN(int count);

  /// Empty-state subtitle prompting the user to pull to refresh.
  ///
  /// In en, this message translates to:
  /// **'Pull to refresh'**
  String get recentTransactionsPullToRefresh;

  /// App bar title for the log viewer screen.
  ///
  /// In en, this message translates to:
  /// **'Debug Logs'**
  String get logViewerTitle;

  /// Log level filter chip: show all log entries.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get logViewerFilterAll;

  /// Log level filter chip: show info entries only.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get logViewerFilterInfo;

  /// Log level filter chip: show warning entries only.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get logViewerFilterWarning;

  /// Log level filter chip: show error entries only.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get logViewerFilterError;

  /// Log level filter chip: show debug entries only.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get logViewerFilterDebug;

  /// Tooltip for the auto-scroll toggle button when auto-scroll is off.
  ///
  /// In en, this message translates to:
  /// **'Enable auto-scroll'**
  String get logViewerAutoScrollEnable;

  /// Tooltip for the auto-scroll toggle button when auto-scroll is on.
  ///
  /// In en, this message translates to:
  /// **'Disable auto-scroll'**
  String get logViewerAutoScrollDisable;

  /// Tooltip for the copy-logs action button.
  ///
  /// In en, this message translates to:
  /// **'Copy logs'**
  String get logViewerCopyLogs;

  /// Tooltip for the clear-logs action button.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get logViewerClearLogs;

  /// Snackbar message after logs are copied to the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Logs copied to clipboard'**
  String get logViewerLogsCopied;

  /// Empty-state message shown when there are no log entries to display.
  ///
  /// In en, this message translates to:
  /// **'No logs yet'**
  String get logViewerEmpty;

  /// Message shown in the connectivity banner when the device has no network.
  ///
  /// In en, this message translates to:
  /// **'You are offline'**
  String get connectivityOffline;

  /// Connectivity banner message showing how many transactions are queued for sync.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} transaction pending sync} other{{count} transactions pending sync}}'**
  String connectivityPendingSync(int count);

  /// Button label in the connectivity banner to trigger an immediate sync.
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get connectivitySyncNow;

  /// Button label to add a new custom proxy header.
  ///
  /// In en, this message translates to:
  /// **'Add header'**
  String get proxyHeadersAddHeader;

  /// Label for the header-name input field.
  ///
  /// In en, this message translates to:
  /// **'Header name'**
  String get proxyHeadersNameLabel;

  /// Hint text for the header-name input (example header name).
  ///
  /// In en, this message translates to:
  /// **'X-Auth-Token'**
  String get proxyHeadersNameHint;

  /// Label for the header-value input field.
  ///
  /// In en, this message translates to:
  /// **'Header value'**
  String get proxyHeadersValueLabel;

  /// Tooltip for the remove-header icon button.
  ///
  /// In en, this message translates to:
  /// **'Remove header'**
  String get proxyHeadersRemove;

  /// Tooltip for the refresh button on the account detail header.
  ///
  /// In en, this message translates to:
  /// **'Refresh account details'**
  String get accountDetailRefreshTooltip;

  /// Section heading for the balance history chart in the account detail header.
  ///
  /// In en, this message translates to:
  /// **'Recent balance history'**
  String get accountDetailRecentBalanceHistory;

  /// Section heading for the top holdings list in the account detail header.
  ///
  /// In en, this message translates to:
  /// **'Top holdings'**
  String get accountDetailTopHoldings;

  /// Fallback label when a holding has no name.
  ///
  /// In en, this message translates to:
  /// **'Holding'**
  String get accountDetailHoldingFallback;

  /// Label for the cash position chip in the account detail header.
  ///
  /// In en, this message translates to:
  /// **'Cash {amount}'**
  String accountDetailCashChip(String amount);

  /// Snackbar shown on the biometric lock screen when authentication fails.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Tap Unlock to try again.'**
  String get biometricLockFailedRetry;

  /// Reason shown in the system biometric prompt when enabling app lock from settings.
  ///
  /// In en, this message translates to:
  /// **'Verify biometric to enable app lock'**
  String get settingsBiometricVerifyReason;

  /// Snackbar shown when biometric verification fails while enabling app lock.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication failed.'**
  String get settingsBiometricFailed;

  /// Snackbar shown when the app store update link cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Unable to open store link'**
  String get settingsUpdateOpenStoreError;

  /// Snackbar shown when clearing local data fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear local data.'**
  String get settingsClearDataFailed;

  /// Snackbar shown after local data is cleared, prompting the user to pull to refresh.
  ///
  /// In en, this message translates to:
  /// **'Local data cleared successfully. Pull to refresh to sync from server.'**
  String get settingsClearDataSuccessDetailed;

  /// Snackbar shown when the contact/Discord link cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Unable to open link'**
  String get settingsContactOpenLinkError;

  /// Body text for the reset-account confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Resetting your account will delete all your accounts, categories, merchants, tags, and other data, but keep your user account intact.\n\nThis action cannot be undone. Are you sure?'**
  String get settingsResetAccountContent;

  /// Title and confirm button label for the reset-account action.
  ///
  /// In en, this message translates to:
  /// **'Reset Account'**
  String get settingsResetAccount;

  /// Snackbar shown after an account reset is initiated.
  ///
  /// In en, this message translates to:
  /// **'Account reset has been initiated. This may take a moment.'**
  String get settingsResetAccountInitiated;

  /// Snackbar shown when resetting the account fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to reset account'**
  String get settingsResetAccountFailed;

  /// Body text for the delete-account confirmation dialog on the settings screen.
  ///
  /// In en, this message translates to:
  /// **'Deleting your account will permanently remove all your data and cannot be undone.\n\nAre you sure you want to delete your account?'**
  String get settingsDeleteAccountConfirmContent;

  /// Snackbar shown when deleting the account fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete account'**
  String get settingsDeleteAccountFailed;

  /// Explanatory note shown in the custom proxy headers dialog.
  ///
  /// In en, this message translates to:
  /// **'Headers are sent by the app with API requests. External browser SSO pages may not receive them.'**
  String get settingsProxyHeadersNote;

  /// Snackbar shown after custom proxy headers are saved.
  ///
  /// In en, this message translates to:
  /// **'Custom proxy headers saved'**
  String get settingsProxyHeadersSaved;

  /// Snackbar shown when saving custom proxy headers fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to save custom proxy headers.'**
  String get settingsProxyHeadersSaveFailed;

  /// App version list tile title on the settings screen.
  ///
  /// In en, this message translates to:
  /// **'App Version: {version}'**
  String settingsAppVersion(String version);

  /// Subtitle for the check-for-updates list tile.
  ///
  /// In en, this message translates to:
  /// **'See if a newer version is available'**
  String get settingsCheckForUpdatesSubtitle;

  /// Title for the contact-us list tile on the settings screen.
  ///
  /// In en, this message translates to:
  /// **'Contact us'**
  String get settingsContactUs;

  /// Accessibility label for the debug logs list tile.
  ///
  /// In en, this message translates to:
  /// **'Open debug logs'**
  String get settingsDebugLogsSemantics;

  /// Subtitle for the debug logs list tile.
  ///
  /// In en, this message translates to:
  /// **'View app diagnostic logs'**
  String get settingsDebugLogsSubtitle;

  /// Title for the group-by-account-type toggle on the settings screen.
  ///
  /// In en, this message translates to:
  /// **'Group by Account Type'**
  String get settingsGroupByAccountType;

  /// Subtitle for the group-by-account-type toggle.
  ///
  /// In en, this message translates to:
  /// **'Group accounts by type (Crypto, Bank, etc.)'**
  String get settingsGroupByAccountTypeSubtitle;

  /// Title for the custom proxy headers list tile on the settings screen.
  ///
  /// In en, this message translates to:
  /// **'Custom proxy headers'**
  String get settingsProxyHeadersTileTitle;

  /// Subtitle for the custom proxy headers list tile when no headers are configured.
  ///
  /// In en, this message translates to:
  /// **'Optional headers for a reverse proxy or auth gateway'**
  String get settingsProxyHeadersTileSubtitleEmpty;

  /// Subtitle for the custom proxy headers list tile when headers are configured.
  ///
  /// In en, this message translates to:
  /// **'{count} configured'**
  String settingsProxyHeadersTileSubtitleCount(int count);

  /// Subtitle for the clear-local-data list tile.
  ///
  /// In en, this message translates to:
  /// **'Remove all cached transactions and accounts'**
  String get settingsClearDataTileSubtitle;

  /// Subtitle for the reset-account list tile in the danger zone.
  ///
  /// In en, this message translates to:
  /// **'Delete all accounts, categories, merchants, and tags but keep your user account'**
  String get settingsResetAccountTileSubtitle;

  /// Subtitle for the delete-account list tile in the danger zone.
  ///
  /// In en, this message translates to:
  /// **'Permanently remove all your data. This cannot be undone.'**
  String get settingsDeleteAccountTileSubtitle;

  /// Fallback display name when the user has no name set.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get settingsUserFallback;

  /// Body text for the multi-chat delete confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Delete {count} chat? This cannot be undone.} other{Delete {count} chats? This cannot be undone.}}'**
  String chatListDeleteMultiContent(int count);

  /// Snackbar shown after multiple chats are deleted.
  ///
  /// In en, this message translates to:
  /// **'Chats deleted'**
  String get chatListDeletedSuccess;

  /// Snackbar shown when deleting multiple chats fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete chats'**
  String get chatListDeleteFailed;

  /// Banner on the chat list screen when some pages of chats failed to load.
  ///
  /// In en, this message translates to:
  /// **'Some chats may be missing. The list didn\'t finish loading.'**
  String get chatListIncomplete;

  /// Error-state heading on the chat list screen.
  ///
  /// In en, this message translates to:
  /// **'Failed to load chats'**
  String get chatListError;

  /// Relative time label for very recent chats.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get chatListJustNow;

  /// Body text for the single-chat delete confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{title}\"?'**
  String chatListDeleteSingleContent(String title);

  /// Snackbar shown when the sign-up page cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Unable to open sign up page'**
  String get loginSignUpOpenError;

  /// Title for the API key login dialog on the login screen.
  ///
  /// In en, this message translates to:
  /// **'API Key Login'**
  String get loginApiKeyDialogTitle;

  /// Body text for the API key login dialog.
  ///
  /// In en, this message translates to:
  /// **'Enter your API key to sign in.'**
  String get loginApiKeyDialogBody;

  /// Fallback error shown when an API key login fails.
  ///
  /// In en, this message translates to:
  /// **'Invalid API key'**
  String get loginApiKeyInvalid;

  /// Sign-in button label in the API key login dialog.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginApiKeySignIn;

  /// Leading text before the Sign Up link on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Demo account or '**
  String get loginDemoOrSignUpPrefix;

  /// Tappable Sign Up link text on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get loginSignUpLink;

  /// Trailing punctuation after the Sign Up link on the login screen.
  ///
  /// In en, this message translates to:
  /// **'!'**
  String get loginSignUpSuffix;

  /// Info banner shown when MFA is required during login.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication is enabled. Enter your code.'**
  String get loginMfaInfo;

  /// Validation error when the MFA code field is empty.
  ///
  /// In en, this message translates to:
  /// **'Please enter your authentication code'**
  String get loginMfaCodeRequired;

  /// Divider label between primary and alternate sign-in options.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get loginOrDivider;

  /// Heading above the displayed server URL on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Sure server URL:'**
  String get loginServerUrlHeading;

  /// Button label to open the API key login dialog.
  ///
  /// In en, this message translates to:
  /// **'API-Key Login'**
  String get loginApiKeyLoginButton;

  /// Tooltip for the backend settings button on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Backend Settings'**
  String get loginBackendSettingsTooltip;

  /// Snackbar shown when the session expires while editing a transaction.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please login again.'**
  String get transactionEditSessionExpired;

  /// Snackbar shown after a transaction is updated successfully.
  ///
  /// In en, this message translates to:
  /// **'Transaction updated'**
  String get transactionEditUpdated;

  /// Fallback snackbar shown when updating a transaction fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update transaction'**
  String get transactionEditUpdateFailed;

  /// Validation error when the transaction name exceeds the maximum length.
  ///
  /// In en, this message translates to:
  /// **'Name must be {max} characters or fewer'**
  String transactionEditNameMaxLength(int max);

  /// Validation error when the transaction name contains control characters.
  ///
  /// In en, this message translates to:
  /// **'Name contains unsupported characters'**
  String get transactionEditNameInvalidChars;

  /// Validation error when the notes exceed the maximum length.
  ///
  /// In en, this message translates to:
  /// **'Notes must be {max} characters or fewer'**
  String transactionEditNotesMaxLength(int max);

  /// Validation error when the notes contain control characters.
  ///
  /// In en, this message translates to:
  /// **'Notes contain unsupported characters'**
  String get transactionEditNotesInvalidChars;

  /// Dropdown option representing no selected category in the edit form.
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get transactionEditNoCategory;

  /// Fallback dropdown label for the currently selected category when its name is unknown.
  ///
  /// In en, this message translates to:
  /// **'Current category'**
  String get transactionEditCurrentCategory;

  /// Dropdown option representing no selected merchant in the edit form.
  ///
  /// In en, this message translates to:
  /// **'No merchant'**
  String get transactionEditNoMerchant;

  /// Fallback dropdown label for the currently selected merchant when its name is unknown.
  ///
  /// In en, this message translates to:
  /// **'Current merchant'**
  String get transactionEditCurrentMerchant;

  /// Message shown when no tags are available to select in the edit form.
  ///
  /// In en, this message translates to:
  /// **'No tags available'**
  String get transactionEditNoTags;

  /// Fallback label for a selected tag whose name is unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown tag'**
  String get transactionEditUnknownTag;

  /// Notice shown when a transaction cannot be edited because it is not yet synced.
  ///
  /// In en, this message translates to:
  /// **'Only synced transactions can be edited from mobile.'**
  String get transactionEditSyncedOnly;

  /// Helper text under the category dropdown in the edit form.
  ///
  /// In en, this message translates to:
  /// **'Choose a replacement category'**
  String get transactionEditCategoryHelper;

  /// Helper text under the merchant dropdown in the edit form.
  ///
  /// In en, this message translates to:
  /// **'Choose a replacement merchant'**
  String get transactionEditMerchantHelper;

  /// Snackbar shown when the session expires while creating a transaction.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please login again.'**
  String get transactionFormSessionExpired;

  /// Validation error when the amount field is empty in the create form.
  ///
  /// In en, this message translates to:
  /// **'Please enter an amount'**
  String get transactionFormAmountRequiredPrompt;

  /// Validation error when the amount is not a valid number.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid number'**
  String get transactionFormAmountInvalidNumber;

  /// Validation error when the amount is zero or negative.
  ///
  /// In en, this message translates to:
  /// **'Amount must be greater than 0'**
  String get transactionFormAmountTooSmall;

  /// Snackbar shown after a transaction is created while online.
  ///
  /// In en, this message translates to:
  /// **'Transaction created successfully'**
  String get transactionFormCreateSuccessOnline;

  /// Snackbar shown after a transaction is saved while offline.
  ///
  /// In en, this message translates to:
  /// **'Transaction saved (will sync when online)'**
  String get transactionFormCreateSuccessOffline;

  /// Snackbar shown when creating a transaction fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to create transaction'**
  String get transactionFormCreateFailed;

  /// Snackbar shown when an unexpected error occurs while creating a transaction.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String transactionFormGenericError(String error);

  /// Toggle label to hide the optional transaction fields.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get transactionFormLess;

  /// Toggle label to show the optional transaction fields.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get transactionFormMore;

  /// Helper text for the date field in the create form.
  ///
  /// In en, this message translates to:
  /// **'Optional (default: today)'**
  String get transactionFormDateHelper;

  /// Helper text for the name field in the create form.
  ///
  /// In en, this message translates to:
  /// **'Optional (default: SureApp)'**
  String get transactionFormNameHelper;

  /// Placeholder shown while categories are loading in the create form.
  ///
  /// In en, this message translates to:
  /// **'Loading categories…'**
  String get transactionFormCategoryLoading;

  /// Helper text for the category dropdown in the create form.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get transactionFormCategoryHelper;

  /// Dropdown option representing no selected category in the create form.
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get transactionFormNoCategory;

  /// Submit button label on the create-transaction form.
  ///
  /// In en, this message translates to:
  /// **'Create Transaction'**
  String get transactionFormCreateButton;

  /// Helper text under the amount field indicating it is required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get transactionFormAmountHelper;

  /// Body text for the clear-logs confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to clear all logs?'**
  String get logViewerClearConfirm;

  /// Confirm button label in the clear-logs dialog.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get logViewerClear;

  /// Title for the edit-chat-title dialog.
  ///
  /// In en, this message translates to:
  /// **'Edit Title'**
  String get chatConversationEditTitle;

  /// Label for the chat title input field in the edit dialog.
  ///
  /// In en, this message translates to:
  /// **'Chat Title'**
  String get chatConversationTitleLabel;

  /// Tooltip for the refresh button in the chat conversation screen.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get chatConversationRefreshTooltip;

  /// Error-state heading when a chat fails to load.
  ///
  /// In en, this message translates to:
  /// **'Failed to load chat'**
  String get chatConversationLoadError;

  /// Title for the dialog prompting the user to enable AI chat.
  ///
  /// In en, this message translates to:
  /// **'Turn on AI Chat?'**
  String get navEnableAiChatTitle;

  /// Body text for the enable-AI-chat dialog.
  ///
  /// In en, this message translates to:
  /// **'AI Chat is currently disabled in your account settings. Would you like to turn it on now?'**
  String get navEnableAiChatContent;

  /// Dismiss button in the enable-AI-chat dialog.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get navEnableAiChatNotNow;

  /// Confirm button in the enable-AI-chat dialog.
  ///
  /// In en, this message translates to:
  /// **'Turn on AI'**
  String get navEnableAiChatConfirm;

  /// Snackbar shown when enabling AI chat fails.
  ///
  /// In en, this message translates to:
  /// **'Unable to enable AI right now.'**
  String get navEnableAiChatFailed;

  /// Tooltip for the edit button on a transaction row.
  ///
  /// In en, this message translates to:
  /// **'Edit transaction'**
  String get transactionsListEditTooltip;

  /// Snackbar shown when trying to sync without being signed in.
  ///
  /// In en, this message translates to:
  /// **'Please sign in to sync transactions'**
  String get connectivitySignInToSync;

  /// Snackbar shown after transactions sync successfully.
  ///
  /// In en, this message translates to:
  /// **'Transactions synced successfully'**
  String get connectivitySyncSuccess;

  /// Snackbar shown when a manual sync fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to sync transactions. Please try again.'**
  String get connectivitySyncFailed;

  /// Snackbar shown when authentication fails during a manual sync.
  ///
  /// In en, this message translates to:
  /// **'Unable to authenticate. Please try again.'**
  String get connectivityAuthFailed;

  /// Header text on the SSO onboarding screen showing the signed-in Google email.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String ssoOnboardingSignedInAs(String email);

  /// Header text on the SSO onboarding screen when the Google email is unknown.
  ///
  /// In en, this message translates to:
  /// **'Google account verified'**
  String get ssoOnboardingGoogleVerified;

  /// Explanatory note on the link-existing form prompting the user to enter their credentials.
  ///
  /// In en, this message translates to:
  /// **'Enter your existing account credentials to link with Google Sign-In.'**
  String get ssoOnboardingLinkCredentialsNote;

  /// Explanatory note on the create form when the user has a pending household invitation.
  ///
  /// In en, this message translates to:
  /// **'You have a pending invitation. Accept it to join an existing household.'**
  String get ssoOnboardingPendingInvitationNote;

  /// Explanatory note on the create form when creating a brand-new account via Google.
  ///
  /// In en, this message translates to:
  /// **'Create a new account using your Google identity.'**
  String get ssoOnboardingCreateIdentityNote;

  /// Validation error when the first-name field is empty on the SSO onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'First name is required'**
  String get ssoOnboardingFirstNameRequired;

  /// Validation error when the last-name field is empty on the SSO onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'Last name is required'**
  String get ssoOnboardingLastNameRequired;

  /// Error shown when the connection test times out.
  ///
  /// In en, this message translates to:
  /// **'Connection timeout. Please check the URL and try again.'**
  String get backendConfigTimeout;

  /// Message shown when the connection test succeeds.
  ///
  /// In en, this message translates to:
  /// **'Connection successful!'**
  String get backendConfigSuccess;

  /// Error shown when the server returns a non-success status during the connection test.
  ///
  /// In en, this message translates to:
  /// **'Server responded with status {code}. Please check if this is a Sure backend server.'**
  String backendConfigServerError(int code);

  /// Error shown when the connection test fails with an exception.
  ///
  /// In en, this message translates to:
  /// **'Connection failed: {error}'**
  String backendConfigConnectionFailed(String error);

  /// Error shown when saving the backend URL fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to save URL: {error}'**
  String backendConfigSaveFailed(String error);

  /// Validation error when the backend URL field is empty.
  ///
  /// In en, this message translates to:
  /// **'Please enter a backend URL'**
  String get backendConfigUrlRequired;

  /// Validation error when the backend URL is missing an http(s) scheme.
  ///
  /// In en, this message translates to:
  /// **'URL must start with http:// or https://'**
  String get backendConfigUrlScheme;

  /// Validation error when the backend URL is malformed.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid URL'**
  String get backendConfigUrlInvalid;

  /// Helper text below the custom proxy headers section on the backend config screen.
  ///
  /// In en, this message translates to:
  /// **'Headers are sent by the app with API requests. External browser SSO pages may not receive them.'**
  String get backendConfigHeadersHelp;

  /// Fallback label when a transaction's account cannot be resolved.
  ///
  /// In en, this message translates to:
  /// **'Unknown Account'**
  String get recentTransactionsUnknownAccount;

  /// Error message shown when account detail and balances both fail to load.
  ///
  /// In en, this message translates to:
  /// **'Account details are temporarily unavailable'**
  String get accountDetailUnavailable;

  /// Relative time label for a chat updated some minutes ago.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String chatListMinutesAgo(int minutes);

  /// Relative time label for a chat updated some hours ago.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String chatListHoursAgo(int hours);

  /// Relative time label for a chat updated some days ago.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String chatListDaysAgo(int days);

  /// Fallback snackbar shown when creating a new conversation from the first message fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to start conversation. Please try again.'**
  String get chatConversationStartFailed;

  /// Menu item title for Budgets in the More screen.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get moreBudgets;

  /// Subtitle for the Budgets menu item in the More screen.
  ///
  /// In en, this message translates to:
  /// **'Budgeted vs. actual spending by category'**
  String get moreBudgetsSubtitle;

  /// App bar title of the Budgets screen.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get budgetsTitle;

  /// Tooltip for the button that shows the previous month's budget.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get budgetsPreviousMonth;

  /// Tooltip for the button that shows the next month's budget.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get budgetsNextMonth;

  /// Label for the total amount budgeted for spending this month.
  ///
  /// In en, this message translates to:
  /// **'Budgeted'**
  String get budgetsBudgeted;

  /// Label for the amount actually spent this month.
  ///
  /// In en, this message translates to:
  /// **'Actual'**
  String get budgetsActual;

  /// Label for the amount left to spend this month.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get budgetsRemaining;

  /// Label for the month's actual income in the budget summary.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get budgetsIncome;

  /// Expected income for the month, shown next to actual income.
  ///
  /// In en, this message translates to:
  /// **'Expected {amount}'**
  String budgetsExpectedIncome(String amount);

  /// Budget limit shown after the amount spent in a category, e.g. '$120 of $300'.
  ///
  /// In en, this message translates to:
  /// **'of {amount}'**
  String budgetsOfAmount(String amount);

  /// Amount still available to spend in a category.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String budgetsAmountLeft(String amount);

  /// Amount by which a category's spending exceeds its budget.
  ///
  /// In en, this message translates to:
  /// **'{amount} over'**
  String budgetsOverBy(String amount);

  /// Unspent amount carried over from the previous month into this category.
  ///
  /// In en, this message translates to:
  /// **'+{amount} rolled over'**
  String budgetsRolledOver(String amount);

  /// Shown for a subcategory without its own limit that draws from its parent category's budget.
  ///
  /// In en, this message translates to:
  /// **'Shared budget'**
  String get budgetsSharedBudget;

  /// Shown for a category with spending but no budgeted amount.
  ///
  /// In en, this message translates to:
  /// **'No budget'**
  String get budgetsNoLimit;

  /// Heading of the per-category budget list.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get budgetsCategoriesTitle;

  /// Filter showing only categories that are over budget, with how many there are.
  ///
  /// In en, this message translates to:
  /// **'Over budget ({count})'**
  String budgetsFilterOverBudget(int count);

  /// Badge on a category that has spent more than its budget.
  ///
  /// In en, this message translates to:
  /// **'Over budget'**
  String get budgetsOverBudget;

  /// Badge on a category that has spent at least 90% of its budget.
  ///
  /// In en, this message translates to:
  /// **'Near limit'**
  String get budgetsNearLimit;

  /// Label for one of several budgets that exist for the same month (household, personal or shared).
  ///
  /// In en, this message translates to:
  /// **'Budget {number}'**
  String budgetsBudgetNumber(int number);

  /// Title shown when the server has no budget for the selected month.
  ///
  /// In en, this message translates to:
  /// **'No budget for {month}'**
  String budgetsNoBudgetTitle(String month);

  /// Explains how to create a budget when none exists for the selected month.
  ///
  /// In en, this message translates to:
  /// **'Budgets are created in Sure on the web. Open Budgets there to set one up for this month.'**
  String get budgetsNoBudgetMessage;

  /// Shown when a budget exists for the month but has no amounts set.
  ///
  /// In en, this message translates to:
  /// **'No spending limits are set for this month yet. Set them up in Sure on the web.'**
  String get budgetsNotSetUpMessage;

  /// Shown when no category line has a budget or spending.
  ///
  /// In en, this message translates to:
  /// **'No budgeted categories or spending this month.'**
  String get budgetsNoCategories;

  /// Title shown when the budget cannot be loaded without a connection.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get budgetsOfflineTitle;

  /// Shown when offline and the selected month has not been loaded yet.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to load this month\'s budget.'**
  String get budgetsOfflineMessage;

  /// Banner shown when offline and the budget shown was loaded earlier in the session.
  ///
  /// In en, this message translates to:
  /// **'Offline. Showing the figures loaded earlier.'**
  String get budgetsOfflineCached;

  /// Banner shown when refreshing a budget fails but the month loaded earlier is still on screen.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh. Showing the figures loaded earlier.'**
  String get budgetsRefreshFailed;

  /// Title shown when loading budgets fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load budgets'**
  String get budgetsLoadFailed;

  /// Shown when the budgets request is rejected as unauthorized.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get budgetsSessionExpired;

  /// Empty state of a budget category's transaction list.
  ///
  /// In en, this message translates to:
  /// **'No transactions in this category for {month}.'**
  String budgetCategoryTransactionsEmpty(String month);

  /// Button that loads the next page of a budget category's transactions.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get budgetCategoryTransactionsLoadMore;

  /// Shown when a budget category's transactions fail to load.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load transactions'**
  String get budgetCategoryTransactionsLoadFailed;

  /// Menu item title for the Cash Flow report in the More screen.
  ///
  /// In en, this message translates to:
  /// **'Cash Flow'**
  String get moreCashFlow;

  /// Subtitle for the Cash Flow menu item in the More screen.
  ///
  /// In en, this message translates to:
  /// **'Income, spending and savings by category'**
  String get moreCashFlowSubtitle;

  /// App bar title of the Cash Flow report screen.
  ///
  /// In en, this message translates to:
  /// **'Cash Flow'**
  String get cashFlowTitle;

  /// Period chip: the current month (web MTD), or the whole current custom month when the family has a custom month start day.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get cashFlowPeriodCurrentMonth;

  /// Period chip: the previous month (web LM), following the family's custom month start day when set.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get cashFlowPeriodLastMonth;

  /// Period chip: last 30 days (web 30D).
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get cashFlowPeriodLast30Days;

  /// Period chip: last 90 days (web 90D).
  ///
  /// In en, this message translates to:
  /// **'Last 90 days'**
  String get cashFlowPeriodLast90Days;

  /// Period chip: current year to date (web YTD).
  ///
  /// In en, this message translates to:
  /// **'Year to date'**
  String get cashFlowPeriodCurrentYear;

  /// Period chip: last 365 days (web 365D).
  ///
  /// In en, this message translates to:
  /// **'Last 365 days'**
  String get cashFlowPeriodLast365Days;

  /// Summary label and segment label for income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get cashFlowIncome;

  /// Summary label and segment label for expenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get cashFlowExpenses;

  /// Summary label for income minus expenses.
  ///
  /// In en, this message translates to:
  /// **'Net savings'**
  String get cashFlowNetSavings;

  /// Savings rate shown under net savings, e.g. '18.2% savings rate'.
  ///
  /// In en, this message translates to:
  /// **'{rate} savings rate'**
  String cashFlowSavingsRate(String rate);

  /// Section header for the expense category chart and list.
  ///
  /// In en, this message translates to:
  /// **'Expenses by category'**
  String get cashFlowExpensesByCategory;

  /// Section header for the income category chart and list.
  ///
  /// In en, this message translates to:
  /// **'Income by category'**
  String get cashFlowIncomeByCategory;

  /// Category row subtitle with its share of total expenses.
  ///
  /// In en, this message translates to:
  /// **'{percent} of expenses'**
  String cashFlowShareOfExpenses(String percent);

  /// Category row subtitle with its share of total income.
  ///
  /// In en, this message translates to:
  /// **'{percent} of income'**
  String cashFlowShareOfIncome(String percent);

  /// Empty state title when the period has no categorized cash flow.
  ///
  /// In en, this message translates to:
  /// **'No income or expenses in this period'**
  String get cashFlowEmpty;

  /// Empty state subtitle on the Cash Flow screen.
  ///
  /// In en, this message translates to:
  /// **'Try another period or pull to refresh.'**
  String get cashFlowEmptySubtitle;

  /// Shown in the category section when the expense side is empty.
  ///
  /// In en, this message translates to:
  /// **'No expenses in this period'**
  String get cashFlowNoExpenses;

  /// Shown in the category section when the income side is empty.
  ///
  /// In en, this message translates to:
  /// **'No income in this period'**
  String get cashFlowNoIncome;

  /// Error state title when the cash flow request fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load cash flow'**
  String get cashFlowLoadFailed;

  /// Error state message when the device is offline and no report is loaded.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Cash flow is calculated by your Sure server, so it needs a connection.'**
  String get cashFlowOffline;

  /// Badge shown when the displayed report could not be refreshed.
  ///
  /// In en, this message translates to:
  /// **'Outdated'**
  String get cashFlowOutdated;

  /// Empty state of the category transactions screen.
  ///
  /// In en, this message translates to:
  /// **'No transactions in this period'**
  String get cashFlowTransactionsEmpty;

  /// Error state of the category transactions screen.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load transactions'**
  String get cashFlowTransactionsLoadFailed;

  /// Pill on a split parent in the transaction list.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get splitBadge;

  /// Title of the split section on a split parent's detail screen.
  ///
  /// In en, this message translates to:
  /// **'Split entries'**
  String get splitSectionTitle;

  /// Description above the list of split children.
  ///
  /// In en, this message translates to:
  /// **'This transaction has been split into the following entries.'**
  String get splitSectionDescription;

  /// Title of the split section on a split child's detail screen.
  ///
  /// In en, this message translates to:
  /// **'Part of split'**
  String get splitChildTitle;

  /// Description shown on a split child's detail screen.
  ///
  /// In en, this message translates to:
  /// **'This entry is part of a split transaction. Edit the split to change it.'**
  String get splitChildDescription;

  /// Notice on the edit screen of a split child, whose fields are read-only.
  ///
  /// In en, this message translates to:
  /// **'Split entries can\'t be edited directly. Use Edit split below.'**
  String get splitChildEditLocked;

  /// Notice on the edit screen while the split lookup is pending or has failed; the form is read-only.
  ///
  /// In en, this message translates to:
  /// **'Checking whether this transaction is split. The fields stay locked until that finishes.'**
  String get splitStatusUnknownLocked;

  /// Category label for a split entry without a category.
  ///
  /// In en, this message translates to:
  /// **'(uncategorized)'**
  String get splitUncategorized;

  /// Button and section title that opens the split editor for an unsplit transaction.
  ///
  /// In en, this message translates to:
  /// **'Split transaction'**
  String get splitTransactionButton;

  /// Description of the split action on the detail screen.
  ///
  /// In en, this message translates to:
  /// **'Split this transaction into multiple entries with different categories and amounts.'**
  String get splitTransactionDescription;

  /// Button that opens the split editor for an existing split.
  ///
  /// In en, this message translates to:
  /// **'Edit split'**
  String get splitEditButton;

  /// Button that removes a split and restores the original transaction.
  ///
  /// In en, this message translates to:
  /// **'Unsplit'**
  String get splitUnsplitButton;

  /// Title of the unsplit confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Unsplit transaction'**
  String get splitUnsplitTitle;

  /// Body of the unsplit confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'This will remove all split entries and restore the original transaction.'**
  String get splitUnsplitConfirm;

  /// Snackbar after a split is removed.
  ///
  /// In en, this message translates to:
  /// **'Transaction unsplit successfully'**
  String get splitUnsplitSuccess;

  /// Fallback snackbar when removing a split fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to unsplit transaction'**
  String get splitUnsplitFailed;

  /// Shown on the detail screen while offline, since splits need the server.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to load or edit split details.'**
  String get splitOfflineNotice;

  /// Shown when the split details request fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load split details.'**
  String get splitLoadFailed;

  /// App bar title of the split editor when creating a split.
  ///
  /// In en, this message translates to:
  /// **'Split transaction'**
  String get splitEditorNewTitle;

  /// App bar title of the split editor when editing a split.
  ///
  /// In en, this message translates to:
  /// **'Edit split'**
  String get splitEditorEditTitle;

  /// Label for the parent transaction amount in the split editor.
  ///
  /// In en, this message translates to:
  /// **'Original amount'**
  String get splitEditorOriginalAmount;

  /// Heading of one row in the split editor.
  ///
  /// In en, this message translates to:
  /// **'Split #{number}'**
  String splitEditorRowLabel(int number);

  /// Label for a split row's name field.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get splitEditorNameLabel;

  /// Placeholder for a split row's name field.
  ///
  /// In en, this message translates to:
  /// **'Split name'**
  String get splitEditorNamePlaceholder;

  /// Validation error for an empty split row name.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get splitEditorNameRequired;

  /// Label for a split row's amount field.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get splitEditorAmountLabel;

  /// Helper text explaining the sign convention for split amounts.
  ///
  /// In en, this message translates to:
  /// **'Enter amounts in the same direction as the original transaction. Use a minus sign for a part that goes the other way.'**
  String get splitEditorAmountHelper;

  /// Validation error for an empty split amount.
  ///
  /// In en, this message translates to:
  /// **'Amount is required'**
  String get splitEditorAmountRequired;

  /// Validation error for an unparseable split amount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get splitEditorAmountInvalid;

  /// Validation error for a zero split amount.
  ///
  /// In en, this message translates to:
  /// **'Amount can\'t be zero'**
  String get splitEditorAmountZero;

  /// Validation error when a split amount has more decimals than the currency allows.
  ///
  /// In en, this message translates to:
  /// **'Use at most {decimals} decimal places'**
  String splitEditorAmountTooPrecise(int decimals);

  /// Label for a split row's category picker.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get splitEditorCategoryLabel;

  /// Button that adds a row to the split editor.
  ///
  /// In en, this message translates to:
  /// **'Add split'**
  String get splitEditorAddRow;

  /// Tooltip for the button that removes a split row.
  ///
  /// In en, this message translates to:
  /// **'Remove split'**
  String get splitEditorRemoveRow;

  /// Label of the remaining-to-allocate indicator.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get splitEditorRemaining;

  /// Shown while the split rows do not add up to the original amount.
  ///
  /// In en, this message translates to:
  /// **'Split amounts must equal the original transaction amount.'**
  String get splitEditorAmountsMustMatch;

  /// Save button label when creating a split.
  ///
  /// In en, this message translates to:
  /// **'Split transaction'**
  String get splitEditorSubmitNew;

  /// Save button label when editing a split.
  ///
  /// In en, this message translates to:
  /// **'Update split'**
  String get splitEditorSubmitEdit;

  /// Snackbar after a split is created.
  ///
  /// In en, this message translates to:
  /// **'Transaction split successfully'**
  String get splitEditorSaved;

  /// Snackbar after a split is updated.
  ///
  /// In en, this message translates to:
  /// **'Split updated successfully'**
  String get splitEditorUpdated;

  /// Fallback snackbar when saving a split fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to save split'**
  String get splitEditorSaveFailed;

  /// Shown in the split editor while offline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Splits can only be saved while connected.'**
  String get splitEditorOffline;

  /// Snackbar when deleting a split parent or child directly.
  ///
  /// In en, this message translates to:
  /// **'Unsplit this transaction before deleting it.'**
  String get transactionsListSplitDeleteBlocked;

  /// Snackbar when a delete is blocked because the split lookup failed while online.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check whether this transaction is split. Please try again.'**
  String get transactionsListSplitStatusUnknown;

  /// Title on the local-only mode entry screen.
  ///
  /// In en, this message translates to:
  /// **'Sure Personal Finance'**
  String get localModeEntryTitle;

  /// Subtitle on the local-only mode entry screen.
  ///
  /// In en, this message translates to:
  /// **'Offline local ledger, WeChat bill dedup and category insights'**
  String get localModeEntrySubtitle;

  /// Badge marking the recommended local-only option.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get localModeRecommendedBadge;

  /// Title of the recommended local-only card.
  ///
  /// In en, this message translates to:
  /// **'Local-Only Mode'**
  String get localModeRecommendedTitle;

  /// Feature bullet on the local-only card.
  ///
  /// In en, this message translates to:
  /// **'Import WeChat bills (CSV / XLSX)'**
  String get localModeFeatureImport;

  /// Feature bullet on the local-only card.
  ///
  /// In en, this message translates to:
  /// **'Duplicate checks before import, manual edits never overwritten'**
  String get localModeFeatureDedup;

  /// Feature bullet on the local-only card.
  ///
  /// In en, this message translates to:
  /// **'Auto-categorized spending, real income and expenses by month'**
  String get localModeFeatureCategory;

  /// Primary button entering local-only mode.
  ///
  /// In en, this message translates to:
  /// **'Start Local Ledger'**
  String get localModeEnterButton;

  /// Primary button when local data already exists.
  ///
  /// In en, this message translates to:
  /// **'Continue Local Ledger'**
  String get localModeContinueButton;

  /// Title of the secondary server card.
  ///
  /// In en, this message translates to:
  /// **'Connect to your Sure server'**
  String get localModeConnectServerTitle;

  /// Subtitle of the secondary server card.
  ///
  /// In en, this message translates to:
  /// **'Already have a server address and account? Sync across devices.'**
  String get localModeConnectServerSubtitle;

  /// Secondary button opening server configuration.
  ///
  /// In en, this message translates to:
  /// **'Configure Server & Sign In'**
  String get localModeConnectServerButton;

  /// Footer privacy promise on the entry screen.
  ///
  /// In en, this message translates to:
  /// **'Zero telemetry · Zero network calls · Bills stay on your phone'**
  String get localModePrivacyFooter;

  /// Inline error on the entry screen.
  ///
  /// In en, this message translates to:
  /// **'Local database could not be initialized. Check free storage and try again.'**
  String get localModeInitFailed;

  /// Chip in the top bar showing local-only mode.
  ///
  /// In en, this message translates to:
  /// **'Local Mode'**
  String get localModeBadge;

  /// Action to leave local-only mode for a server.
  ///
  /// In en, this message translates to:
  /// **'Connect Sure server'**
  String get localModeSwitchToServer;

  /// Action to enter local-only mode from settings.
  ///
  /// In en, this message translates to:
  /// **'Switch to local-only mode'**
  String get localModeSwitchToLocal;

  /// Bottom navigation label for the local overview tab.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get navLocalOverview;

  /// Bottom navigation label for the WeChat import tab.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get navLocalImport;

  /// Title of the WeChat bill import screen.
  ///
  /// In en, this message translates to:
  /// **'Import WeChat Bill'**
  String get wechatImportTitle;

  /// Primary button that opens the file picker.
  ///
  /// In en, this message translates to:
  /// **'Choose WeChat Bill (CSV / XLSX)'**
  String get wechatImportSelectFile;

  /// Helper text under the file picker button.
  ///
  /// In en, this message translates to:
  /// **'WeChat-exported .csv or .xlsx. UTF-8 and GBK/GB18030 detected automatically.'**
  String get wechatImportSelectFileHint;

  /// Label of the target account row.
  ///
  /// In en, this message translates to:
  /// **'Target Account'**
  String get wechatImportTargetAccount;

  /// Action label to change the target account.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get wechatImportAccountSwitch;

  /// Collapsible guide title.
  ///
  /// In en, this message translates to:
  /// **'How do I export a bill from WeChat?'**
  String get wechatImportGuideTitle;

  /// Export guide step.
  ///
  /// In en, this message translates to:
  /// **'1. WeChat → Me → Services → Wallet → Bills'**
  String get wechatImportGuideStep1;

  /// Export guide step.
  ///
  /// In en, this message translates to:
  /// **'2. Top-right “Common Questions” → Download bill'**
  String get wechatImportGuideStep2;

  /// Export guide step.
  ///
  /// In en, this message translates to:
  /// **'3. Choose “For personal reconciliation” and save the file to your phone'**
  String get wechatImportGuideStep3;

  /// Header of the import history group.
  ///
  /// In en, this message translates to:
  /// **'Import History & Batch Revert'**
  String get wechatImportHistoryHeader;

  /// One-line summary of an import batch.
  ///
  /// In en, this message translates to:
  /// **'{inserted} added · {skipped} skipped · {refunds} refunds'**
  String wechatImportBatchSummary(int inserted, int skipped, int refunds);

  /// Revert button on an active batch.
  ///
  /// In en, this message translates to:
  /// **'Revert'**
  String get wechatImportBatchRevert;

  /// Badge on a reverted batch.
  ///
  /// In en, this message translates to:
  /// **'Reverted'**
  String get wechatImportBatchReverted;

  /// Title of the revert confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Revert this import?'**
  String get wechatImportBatchRevertTitle;

  /// Revert confirmation body.
  ///
  /// In en, this message translates to:
  /// **'This will delete {count} newly imported records in this batch. Historical batches and manually created transactions will not be affected. You can re-import the same file afterwards.'**
  String wechatImportBatchRevertConfirm(int count);

  /// Revert confirmation body when the batch contains manual edits.
  ///
  /// In en, this message translates to:
  /// **'This will delete {count} newly imported records in this batch (including {modifiedCount} records you manually edited). Historical batches and manually created transactions will not be affected. You can re-import the same file afterwards.'**
  String wechatImportBatchRevertConfirmWithModified(
      int count, int modifiedCount);

  /// Warning banner inside the revert dialog.
  ///
  /// In en, this message translates to:
  /// **'The {count} categories/notes you edited will also be deleted (remembered merchant rules are kept).'**
  String wechatImportBatchRevertModifiedWarning(int count);

  /// Destructive confirm button in the revert dialog.
  ///
  /// In en, this message translates to:
  /// **'Revert batch'**
  String get wechatImportBatchRevertAction;

  /// Snackbar after reverting a batch.
  ///
  /// In en, this message translates to:
  /// **'Reverted {count} records'**
  String wechatImportBatchRevertDone(int count);

  /// Snackbar when reverting fails.
  ///
  /// In en, this message translates to:
  /// **'Revert failed. No records were deleted.'**
  String get wechatImportBatchRevertFailed;

  /// Empty state title of the import history.
  ///
  /// In en, this message translates to:
  /// **'No WeChat bills imported yet'**
  String get wechatImportHistoryEmpty;

  /// Empty state subtitle of the import history.
  ///
  /// In en, this message translates to:
  /// **'Tap the button above to pick a CSV or XLSX downloaded from WeChat. You can review duplicates before committing.'**
  String get wechatImportHistoryEmptySubtitle;

  /// Error when the CSV header cannot be found.
  ///
  /// In en, this message translates to:
  /// **'This does not look like a WeChat bill (missing columns such as transaction time, type or counterparty). Re-export it from WeChat.'**
  String get wechatImportErrorHeaderNotFound;

  /// Error for legacy or encrypted workbooks.
  ///
  /// In en, this message translates to:
  /// **'This file is password protected or an old .xls workbook. Use the original CSV or an unencrypted XLSX exported by WeChat.'**
  String get wechatImportErrorLegacyXls;

  /// Error when the file picker is denied.
  ///
  /// In en, this message translates to:
  /// **'No permission to read files. Allow document access in the system dialog and try again.'**
  String get wechatImportErrorPermission;

  /// Generic parse failure message.
  ///
  /// In en, this message translates to:
  /// **'Could not read this file. Please try another export.'**
  String get wechatImportErrorGeneric;

  /// Loading label while building the preview.
  ///
  /// In en, this message translates to:
  /// **'Parsing and checking duplicates…'**
  String get wechatImportParsing;

  /// Title of the preview screen.
  ///
  /// In en, this message translates to:
  /// **'Import Preview & Dedup'**
  String get wechatImportPreviewTitle;

  /// Summary label for net expense.
  ///
  /// In en, this message translates to:
  /// **'Net expense'**
  String get wechatImportPreviewNetExpense;

  /// Summary label for income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get wechatImportPreviewIncome;

  /// Summary label for net balance.
  ///
  /// In en, this message translates to:
  /// **'Net balance'**
  String get wechatImportPreviewNetSavings;

  /// Summary hint counting refunds.
  ///
  /// In en, this message translates to:
  /// **'{count} refund offsets'**
  String wechatImportPreviewRefundCount(int count);

  /// Shown when refunds exceed gross expense.
  ///
  /// In en, this message translates to:
  /// **'Net refund inflow of {amount} this period (original spend in an earlier period)'**
  String wechatImportPreviewRefundExcess(String amount);

  /// Shown when neutral transfers were excluded.
  ///
  /// In en, this message translates to:
  /// **'{count} neutral/internal transfers excluded from spending'**
  String wechatImportPreviewTransferCount(int count);

  /// Red banner above the list when errors exist.
  ///
  /// In en, this message translates to:
  /// **'{count} rows could not be parsed. Tap to review.'**
  String wechatImportPreviewErrorBanner(int count);

  /// Warning when the same file was imported before.
  ///
  /// In en, this message translates to:
  /// **'This file was already imported on {date}. Rows with the same transaction IDs will be skipped.'**
  String wechatImportPreviewDuplicateFileWarning(String date);

  /// Preview filter chip for new records.
  ///
  /// In en, this message translates to:
  /// **'New ({count})'**
  String wechatImportFilterNew(int count);

  /// Preview filter chip for duplicates, zero-amount and in-transit rows.
  ///
  /// In en, this message translates to:
  /// **'Skipped ({count})'**
  String wechatImportFilterSkipped(int count);

  /// Preview filter chip for refunds.
  ///
  /// In en, this message translates to:
  /// **'Refunds ({count})'**
  String wechatImportFilterRefund(int count);

  /// Preview filter chip for unparsable rows.
  ///
  /// In en, this message translates to:
  /// **'Errors ({count})'**
  String wechatImportFilterError(int count);

  /// Bottom bar primary action.
  ///
  /// In en, this message translates to:
  /// **'Confirm Import ({count})'**
  String wechatImportConfirmCommit(int count);

  /// Bottom bar primary action when nothing can be committed.
  ///
  /// In en, this message translates to:
  /// **'Nothing to import (0)'**
  String get wechatImportConfirmNothing;

  /// Summary line above the bottom bar.
  ///
  /// In en, this message translates to:
  /// **'{count} will be added ({refunds} refunds, {skipped} skipped)'**
  String wechatImportCommitFooter(int count, int refunds, int skipped);

  /// Loading label while committing.
  ///
  /// In en, this message translates to:
  /// **'Writing to your local ledger…'**
  String get wechatImportCommitting;

  /// Snackbar after a successful commit.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} records'**
  String wechatImportCommitDone(int count);

  /// Error when the commit transaction fails.
  ///
  /// In en, this message translates to:
  /// **'Could not write to your local ledger. Nothing was saved, please retry.'**
  String get wechatImportCommitFailed;

  /// Reason shown on a skipped duplicate row.
  ///
  /// In en, this message translates to:
  /// **'Transaction ID already exists; kept existing category without overwriting'**
  String get wechatImportDuplicateReason;

  /// Reason shown when the existing row has manual edits.
  ///
  /// In en, this message translates to:
  /// **'Transaction ID already exists; your manual edits were kept'**
  String get wechatImportDuplicateProtectedReason;

  /// Reason shown on a zero-amount row.
  ///
  /// In en, this message translates to:
  /// **'Ignored (¥0.00): zero-amount transaction skipped'**
  String get wechatImportZeroAmountIgnored;

  /// Reason shown on an in-transit row.
  ///
  /// In en, this message translates to:
  /// **'Payment not completed yet, skipped'**
  String get wechatImportInTransitReason;

  /// Badge on a skipped row.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get wechatImportStatusSkipped;

  /// Badge on a zero-amount row.
  ///
  /// In en, this message translates to:
  /// **'Ignored (zero amount)'**
  String get wechatImportStatusZero;

  /// Badge on an in-transit row.
  ///
  /// In en, this message translates to:
  /// **'Not completed'**
  String get wechatImportStatusInTransit;

  /// Badge on a refund row.
  ///
  /// In en, this message translates to:
  /// **'Refund offset'**
  String get wechatImportStatusRefund;

  /// Badge on an error row.
  ///
  /// In en, this message translates to:
  /// **'Unparsable'**
  String get wechatImportStatusError;

  /// Badge when the category came from a merchant rule.
  ///
  /// In en, this message translates to:
  /// **'Merchant memory'**
  String get wechatImportStatusMerchantRule;

  /// Title of an error row.
  ///
  /// In en, this message translates to:
  /// **'Line {row} · skipped'**
  String wechatImportRowErrorTitle(int row);

  /// Raw row preview on an error row.
  ///
  /// In en, this message translates to:
  /// **'Original: {summary}'**
  String wechatImportRowRawSummary(String summary);

  /// Empty state for the new tab.
  ///
  /// In en, this message translates to:
  /// **'No new records to add'**
  String get wechatImportEmptyFilterNew;

  /// Empty state for the skipped tab.
  ///
  /// In en, this message translates to:
  /// **'No duplicates or ignored records'**
  String get wechatImportEmptyFilterSkipped;

  /// Empty state for the refund tab.
  ///
  /// In en, this message translates to:
  /// **'No refunds in this file'**
  String get wechatImportEmptyFilterRefund;

  /// Empty state for the error tab.
  ///
  /// In en, this message translates to:
  /// **'Every row parsed successfully, no errors'**
  String get wechatImportEmptyFilterError;

  /// Shown when every row failed.
  ///
  /// In en, this message translates to:
  /// **'No valid rows could be parsed. Check the reasons below.'**
  String get wechatImportAllErrors;

  /// Title of the local monthly cash flow screen.
  ///
  /// In en, this message translates to:
  /// **'Monthly Cash Flow'**
  String get localCashFlowTitle;

  /// Label for the net balance figure.
  ///
  /// In en, this message translates to:
  /// **'Net balance'**
  String get localCashFlowNetBalance;

  /// Label for total income.
  ///
  /// In en, this message translates to:
  /// **'Total income'**
  String get localCashFlowTotalIncome;

  /// Label for total expenses.
  ///
  /// In en, this message translates to:
  /// **'Total expenses'**
  String get localCashFlowTotalExpenses;

  /// Refund/transfer notice under the summary.
  ///
  /// In en, this message translates to:
  /// **'Includes {amount} of refunds, already offset against spending; {count} internal transfers excluded'**
  String localCashFlowRefundOffsetNotice(String amount, int count);

  /// Shown when refunds exceed gross expense.
  ///
  /// In en, this message translates to:
  /// **'Net refund inflow of {amount} this period (original spend in an earlier period)'**
  String localCashFlowRefundExcessNotice(String amount);

  /// Empty state for the expense ranking.
  ///
  /// In en, this message translates to:
  /// **'No net spending this period. Switch to Income or review refund records.'**
  String get localCashFlowNoNetExpense;

  /// Empty state title for the month.
  ///
  /// In en, this message translates to:
  /// **'No records in {month}'**
  String localCashFlowEmptyTitle(String month);

  /// Empty state subtitle for the month.
  ///
  /// In en, this message translates to:
  /// **'Import a WeChat bill to see real income, spending and category shares.'**
  String get localCashFlowEmptySubtitle;

  /// Error state title.
  ///
  /// In en, this message translates to:
  /// **'Could not load your statistics'**
  String get localCashFlowLoadFailed;

  /// Subtitle showing the transaction count of a category.
  ///
  /// In en, this message translates to:
  /// **'{count} transactions'**
  String localCashFlowCategoryTransactions(int count);

  /// Title of the category drill-down screen.
  ///
  /// In en, this message translates to:
  /// **'{category}'**
  String localCashFlowDrillDownTitle(String category);

  /// Empty state of the drill-down screen.
  ///
  /// In en, this message translates to:
  /// **'No transactions in this category'**
  String get localCashFlowDrillDownEmpty;

  /// Title of the local ledger list.
  ///
  /// In en, this message translates to:
  /// **'All Transactions'**
  String get localLedgerTitle;

  /// Search field hint in the ledger.
  ///
  /// In en, this message translates to:
  /// **'Search merchant, note or transaction ID'**
  String get localLedgerSearchHint;

  /// Empty state of the ledger.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get localLedgerEmpty;

  /// Error state of the ledger.
  ///
  /// In en, this message translates to:
  /// **'Could not load transactions'**
  String get localLedgerLoadFailed;

  /// Button to load more ledger rows.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get localLedgerLoadMore;

  /// More tab entry for merchant rules.
  ///
  /// In en, this message translates to:
  /// **'Merchant Rules'**
  String get localMoreImportRules;

  /// Subtitle of the merchant rules entry.
  ///
  /// In en, this message translates to:
  /// **'Categories remembered per merchant'**
  String get localMoreImportRulesSubtitle;

  /// More tab entry to connect a server.
  ///
  /// In en, this message translates to:
  /// **'Connect Sure Server'**
  String get localMoreServer;

  /// Subtitle of the server entry.
  ///
  /// In en, this message translates to:
  /// **'Sync across devices with your own server'**
  String get localMoreServerSubtitle;

  /// Title of the transaction detail sheet.
  ///
  /// In en, this message translates to:
  /// **'Transaction & Category'**
  String get txDetailTitle;

  /// Row label for the current category.
  ///
  /// In en, this message translates to:
  /// **'Current category'**
  String get txDetailCurrentCategory;

  /// Action opening the category picker.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get txDetailChangeCategory;

  /// Row label for the transaction time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get txDetailTime;

  /// Row label for the product description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get txDetailProduct;

  /// Row label for the payment method.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get txDetailPaymentMethod;

  /// Row label for the raw WeChat transaction type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get txDetailType;

  /// Row label for the raw WeChat status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get txDetailStatus;

  /// Row label for the WeChat transaction id.
  ///
  /// In en, this message translates to:
  /// **'WeChat transaction ID'**
  String get txDetailExternalId;

  /// Row label for notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get txDetailNotes;

  /// Action to edit notes.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get txDetailEditNotes;

  /// Semantics label of the copy button.
  ///
  /// In en, this message translates to:
  /// **'Copy transaction ID'**
  String get txDetailCopyId;

  /// Snackbar after copying the id.
  ///
  /// In en, this message translates to:
  /// **'Transaction ID copied'**
  String get txDetailIdCopied;

  /// Section title of the category picker.
  ///
  /// In en, this message translates to:
  /// **'Change category'**
  String get txDetailModifyCategory;

  /// Label of the remember-merchant checkbox.
  ///
  /// In en, this message translates to:
  /// **'Remember this merchant for future imports'**
  String get txDetailRememberMerchant;

  /// Hint under the remember-merchant checkbox.
  ///
  /// In en, this message translates to:
  /// **'Future imports from “{merchant}” will default to “{category}”'**
  String txDetailRememberMerchantHint(String merchant, String category);

  /// Hint when the merchant cannot be normalized.
  ///
  /// In en, this message translates to:
  /// **'This transaction has no usable merchant name, so no rule can be remembered.'**
  String get txDetailRememberUnavailable;

  /// Notice when switching to the internal transfer category.
  ///
  /// In en, this message translates to:
  /// **'Categorized as an internal transfer, this amount will be excluded from monthly income and spending.'**
  String get txDetailTransferNotice;

  /// Primary button of the detail sheet.
  ///
  /// In en, this message translates to:
  /// **'Save category'**
  String get txDetailSaveCategory;

  /// Snackbar after saving a category.
  ///
  /// In en, this message translates to:
  /// **'Updated to “{category}”; future imports of this merchant will be categorized automatically'**
  String txDetailSaved(String category);

  /// Inline error in the detail sheet.
  ///
  /// In en, this message translates to:
  /// **'Save failed, please retry'**
  String get txDetailSaveFailed;

  /// Category source badge for manual edits.
  ///
  /// In en, this message translates to:
  /// **'Manually edited'**
  String get txDetailStatusManualLocked;

  /// Category source badge for merchant rules.
  ///
  /// In en, this message translates to:
  /// **'Merchant memory'**
  String get txDetailStatusMerchantRule;

  /// Category source badge for keyword classification.
  ///
  /// In en, this message translates to:
  /// **'Auto-categorized'**
  String get txDetailStatusKeywordRule;

  /// Category source badge when no category was inferred.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized'**
  String get txDetailStatusUnclassified;

  /// Placeholder for an empty detail value.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get txDetailEmptyValue;

  /// Primary button that opens the file picker (short enough for 360dp).
  ///
  /// In en, this message translates to:
  /// **'Choose Bill File'**
  String get wechatImportSelectFileButton;

  /// Title of the file-picker card.
  ///
  /// In en, this message translates to:
  /// **'Choose a local WeChat bill file'**
  String get wechatImportPickerTitle;

  /// Module 1 local cash flow donut label/notice.
  ///
  /// In en, this message translates to:
  /// **'Total in categories'**
  String get localCashFlowCategoryTotal;

  /// Module 1 local cash flow donut label/notice.
  ///
  /// In en, this message translates to:
  /// **'{amount} of refunds matched no purchase and is deducted from total expenses, not from any category'**
  String localCashFlowUnattributedRefund(String amount);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'AI Assist (Optional)'**
  String get aiMoreSectionTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'AI Auto-Categorize (Optional)'**
  String get aiMoreSettingsTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Redacted merchant suggestions & model settings'**
  String get aiMoreSettingsSubtitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Pending AI Category Suggestions'**
  String get aiMoreReviewTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Review uncategorized merchants in batch'**
  String get aiMoreReviewSubtitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String aiMoreReviewCountBadge(int count);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Receipt & Bill Screenshot Scan'**
  String get aiMoreScanTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Pick a screenshot or receipt photo to parse'**
  String get aiMoreScanSubtitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Off · Offline'**
  String get aiStatusOffOffline;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'On · {model}'**
  String aiStatusOnModel(String model);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Scan Bill or Receipt Image (Optional AI)'**
  String get aiImportCardTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Supports WeChat/bank screenshots and paper receipts. Requires your own vision model key; only the selected image is sent.'**
  String get aiImportCardSubtitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Choose Screenshot or Receipt'**
  String get aiImportCardButton;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'AI Model Key Required'**
  String get aiGateDialogTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Screenshot scanning is optional and disabled by default so the app stays offline. When enabled, only the single image you pick is sent to your configured vision model without cloud storage.'**
  String get aiGateDialogBody;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Please add a vision model name (e.g. qwen-vl-plus or gpt-4o-mini) in AI settings before scanning screenshots.'**
  String get aiGateDialogVisionMissing;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Keep Offline'**
  String get aiGateDialogStayOffline;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Configure AI Key'**
  String get aiGateDialogGoSettings;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Add Vision Model'**
  String get aiGateDialogGoVisionModel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'AI Assist Settings'**
  String get aiSettingsTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Local-First Privacy Guarantee'**
  String get aiSettingsPrivacyBannerTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Disabled by default with zero outbound requests. Only redacted merchant summaries are sent on your action—transaction IDs, card numbers, phone numbers, and full bills are never uploaded.'**
  String get aiSettingsPrivacyBannerBody;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Enable AI Categorization & Receipt Scan (Optional)'**
  String get aiSettingsMasterToggle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'When off, the app stays 100% offline using local rules only'**
  String get aiSettingsMasterToggleSubtitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Provider Presets (Tap to Fill)'**
  String get aiSettingsProviderPresets;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get aiSettingsPresetCustom;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get aiSettingsBaseUrlLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'https://api.deepseek.com/v1'**
  String get aiSettingsBaseUrlHint;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Text Model (for categorization)'**
  String get aiSettingsTextModelLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Vision Model (optional, for receipt scan)'**
  String get aiSettingsVisionModelLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Leave blank for text categorization only'**
  String get aiSettingsVisionModelHint;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'API Key (stored encrypted on device)'**
  String get aiSettingsApiKeyLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Encrypted locally via Android Keystore'**
  String get aiSettingsApiKeyHelper;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get aiSettingsApiKeyClear;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Redaction & Outbound Control'**
  String get aiSettingsRedactSection;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Omit exact amount (send range bucket only)'**
  String get aiSettingsHideExactAmount;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'For example, ¥38.50 is redacted to \"10-50 CNY\"'**
  String get aiSettingsHideExactAmountSubtitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Redacted Outbound Payload Preview'**
  String get aiSettingsPreviewTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Always stripped: transaction ID, card number, phone number, account ID'**
  String get aiSettingsPreviewExcluded;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Test Connection'**
  String get aiSettingsTestConnection;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get aiSettingsTesting;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Connected: model responded normally ({ms} ms)'**
  String aiSettingsTestSuccess(int ms);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Connection failed: invalid API key or permission (HTTP {code})'**
  String aiSettingsTestFailedAuth(int code);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out: check network or Base URL'**
  String get aiSettingsTestFailedNetwork;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Save Settings'**
  String get aiSettingsSave;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'AI settings saved'**
  String get aiSettingsSaved;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Saved (AI is off; staying 100% offline)'**
  String get aiSettingsSavedOffline;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Suggest Category with AI'**
  String get aiDetailRequestButton;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'AI Suggestion · Pending'**
  String get aiDetailPendingBadge;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'{percent}% confidence'**
  String aiDetailConfidence(int percent);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Suggested: {category}'**
  String aiDetailRecommendedCategory(String category);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Adopt & Remember'**
  String get aiDetailAdoptAndRemember;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Adopt Only'**
  String get aiDetailAdoptOnce;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get aiDetailDismiss;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Requesting redacted suggestion…'**
  String get aiDetailLoading;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Adopted \"{category}\" and remembered \"{merchant}\"'**
  String aiDetailAdoptedSnack(String category, String merchant);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Pending AI Suggestions'**
  String get aiReviewTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'{count} uncategorized merchants'**
  String aiReviewSummaryHeader(int count);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Only normalized merchant, item summary & amount range are sent'**
  String get aiReviewPrivacyHint;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Fetch AI Suggestions'**
  String get aiReviewFetchAllButton;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Analyzing {done}/{total}…'**
  String aiReviewFetchingProgress(int done, int total);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Redacted key: {key}'**
  String aiReviewRedactedKey(String key);

  /// Placeholder for the categories array in the redacted payload preview.
  ///
  /// In en, this message translates to:
  /// **'{count} local categories'**
  String aiPreviewCategoriesCount(int count);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get aiReviewChangeCategory;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get aiReviewSkip;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Adopt All & Remember ({count})'**
  String aiReviewAdoptAll(int count);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Adopt All Suggestions?'**
  String get aiReviewAdoptAllConfirmTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Adopt {count} AI suggestions and save local merchant memory rules? Manually edited transactions will never be overwritten.'**
  String aiReviewAdoptAllConfirmBody(int count);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'No uncategorized merchants remaining'**
  String get aiReviewEmptyTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Scan Receipt Screenshot'**
  String get aiScanTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Single-Image Direct Request'**
  String get aiScanPrivacyTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Only the currently selected image will be sent to your configured vision model. Nothing is saved in the cloud.'**
  String get aiScanPrivacyBody;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Pick a bill screenshot or receipt photo (PNG/JPG/WEBP ≤ 4 MB)'**
  String get aiScanPickHint;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'From Photos'**
  String get aiScanPickFromGallery;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'System Files'**
  String get aiScanPickFromFiles;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Image size ({size}) exceeds the 4 MB limit'**
  String aiScanSizeExceeded(String size);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Analyze Screenshot'**
  String get aiScanStartParse;

  /// Button that re-opens the image picker after a picture is chosen.
  ///
  /// In en, this message translates to:
  /// **'Reselect'**
  String get aiScanReselect;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Re-analyze'**
  String get aiScanReparse;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Recognizing amount, merchant and time…'**
  String get aiScanParsing;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Review Extracted Draft'**
  String get aiScanDraftTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get aiScanDirectionExpense;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get aiScanDirectionIncome;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Amount (CNY)'**
  String get aiScanAmountLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Transaction Time'**
  String get aiScanTimeLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Merchant / Payee'**
  String get aiScanMerchantLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Item / Notes'**
  String get aiScanProductLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Suggested Category'**
  String get aiScanCategoryLabel;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'AI Visual Rationale'**
  String get aiScanReasonTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Confirm & Save'**
  String get aiScanConfirmCommit;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Saved: {merchant} {amount}'**
  String aiScanCommitDone(String merchant, String amount);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Possible Duplicate Detected'**
  String get aiScanDuplicateTitle;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Skip Import'**
  String get aiScanDuplicateSkip;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Save as New Anyway'**
  String get aiScanDuplicateForce;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'{count} suggestion(s) ready (adopting also remembers the merchant)'**
  String aiReviewReadyHint(int count);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Adopted {count} suggestion(s) and saved merchant memory'**
  String aiReviewAdoptAllDone(int count);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'DeepSeek does not support image scanning yet; use it for categorization or fill in a vision model'**
  String get aiSettingsVisionUnsupportedDeepseek;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'No text model name configured yet'**
  String get aiSettingsModelNameMissing;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'No API key configured yet'**
  String get aiSettingsKeyMissing;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'No suggestion yet'**
  String get aiReviewNoSuggestionYet;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch suggestions, tap to retry'**
  String get aiReviewFetchFailed;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch a suggestion. Retry, or pick a category manually below.'**
  String get aiDetailFetchFailed;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount greater than 0'**
  String get aiScanAmountInvalid;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Could not write to your local ledger. Nothing was saved.'**
  String get aiScanCommitFailed;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Could not read this screenshot. Retry, or import the bill file instead.'**
  String get aiScanParseFailed;

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Current model: {model}'**
  String aiScanCurrentModel(String model);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Existing: {date} · {merchant} · {amount}'**
  String aiScanExistingRecord(String date, String merchant, String amount);

  /// Phase 4B optional AI assist UI.
  ///
  /// In en, this message translates to:
  /// **'Draft: {date} · {merchant} · {amount}'**
  String aiScanDraftRecord(String date, String merchant, String amount);

  /// Duplicate warning line naming where the existing record came from.
  ///
  /// In en, this message translates to:
  /// **'Existing ({source}): {date} · {merchant} · {amount}'**
  String aiScanExistingRecordSource(
      String source, String date, String merchant, String amount);

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'WeChat bill'**
  String get aiSourceWechat;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Bank statement'**
  String get aiSourceBank;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'WeChat notification'**
  String get aiSourceWechatNotify;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Bank notification'**
  String get aiSourceBankNotify;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Screenshot'**
  String get aiSourceReceipt;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Manual entry'**
  String get aiSourceManual;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Sample data'**
  String get aiSourceSeed;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get aiSourceImported;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get aiSourceServer;

  /// Transaction source label.
  ///
  /// In en, this message translates to:
  /// **'Other source'**
  String get aiSourceOther;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'sv', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'sv':
      return AppLocalizationsSv();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
