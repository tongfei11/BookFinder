import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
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
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
  ];

  /// Reader selection setting: readerForFormat
  ///
  /// In en, this message translates to:
  /// **'{format} reader'**
  String readerForFormat(String format);

  /// Reader selection setting: builtInReader
  ///
  /// In en, this message translates to:
  /// **'Built-in reader'**
  String get builtInReader;

  /// Reader selection setting: askEveryTime
  ///
  /// In en, this message translates to:
  /// **'Ask every time'**
  String get askEveryTime;

  /// Reader selection setting: systemDefaultReader
  ///
  /// In en, this message translates to:
  /// **'System default app'**
  String get systemDefaultReader;

  /// Reader selection setting: readerSaveFailed
  ///
  /// In en, this message translates to:
  /// **'Could not save the reader. Try again.'**
  String get readerSaveFailed;

  /// Reader selection setting: readerLoadFailed
  ///
  /// In en, this message translates to:
  /// **'Could not load the reader. Tap to retry.'**
  String get readerLoadFailed;

  /// Reader selection setting: readerListFailed
  ///
  /// In en, this message translates to:
  /// **'Could not list installed readers.'**
  String get readerListFailed;

  /// Reader selection setting: readerListLoading
  ///
  /// In en, this message translates to:
  /// **'Loading installed readers…'**
  String get readerListLoading;

  /// Reader selection setting: readerOpenHint
  ///
  /// In en, this message translates to:
  /// **'Used when you tap Open.'**
  String get readerOpenHint;

  /// Reader selection setting: readerLoading
  ///
  /// In en, this message translates to:
  /// **'Loading reader…'**
  String get readerLoading;

  /// Reader selection setting: readerUnavailable
  ///
  /// In en, this message translates to:
  /// **'Reader unavailable'**
  String get readerUnavailable;

  /// Reader selection setting: readerOpenFailed
  ///
  /// In en, this message translates to:
  /// **'Could not open the selected reader. Choose another in Settings.'**
  String get readerOpenFailed;

  /// Shown when the book source has no description
  ///
  /// In en, this message translates to:
  /// **'No description available'**
  String get noDescriptionAvailable;

  /// Label for choosing a search catalog on the results page
  ///
  /// In en, this message translates to:
  /// **'Search source'**
  String get searchSource;

  /// Search enabled catalogs in their automatic fallback order
  ///
  /// In en, this message translates to:
  /// **'Automatic (enabled sources)'**
  String get automaticSource;

  /// Application name shown in the app bar and about page
  ///
  /// In en, this message translates to:
  /// **'BookFinder'**
  String get appTitle;

  /// Bottom navigation label
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom navigation label
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// Bottom navigation label
  ///
  /// In en, this message translates to:
  /// **'Download History'**
  String get navMyLibrary;

  /// Bottom navigation label
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Common dismiss button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Common confirm button
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Confirm a creation dialog
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// Remove item action
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Retry a failed action
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// Expandable metadata filter toggle on the search page
  ///
  /// In en, this message translates to:
  /// **'Advanced Search'**
  String get advancedSearch;

  /// Text field label for the author metadata filter
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get author;

  /// Text field label for the publisher metadata filter
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get publisher;

  /// Hint text of the library metadata search box
  ///
  /// In en, this message translates to:
  /// **'Search downloads (title, author, format)'**
  String get searchLibraryHint;

  /// Button that opens the tag creation dialog
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get newCollection;

  /// Shown when a search or filter returns nothing
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get noResultsFound;

  /// Title of the results page
  ///
  /// In en, this message translates to:
  /// **'Results for \'{query}\''**
  String resultsFor(String query);

  /// Theme mode choice that follows the OS
  ///
  /// In en, this message translates to:
  /// **'Follow the System'**
  String get followSystem;

  /// Theme mode choice
  ///
  /// In en, this message translates to:
  /// **'Light theme'**
  String get lightTheme;

  /// Theme mode choice
  ///
  /// In en, this message translates to:
  /// **'Dark theme'**
  String get darkTheme;

  /// Settings row label for the app language
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageSetting;

  /// Language picker entry that follows the system locale
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemLanguage;

  /// Onboarding notifications switch title
  ///
  /// In en, this message translates to:
  /// **'Enable Notifications'**
  String get enableNotifications;

  /// Dialog body explaining why notifications are needed
  ///
  /// In en, this message translates to:
  /// **'OpenlibExtended needs notification permission to show download progress in the background. This helps you track your book downloads even when the app is minimized.'**
  String get notificationsExplanation;

  /// Deferred consent button in the notification dialog
  ///
  /// In en, this message translates to:
  /// **'Maybe Later'**
  String get maybeLater;

  /// Confirm button granting a permission
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable;

  /// Reading status filter chip
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get statusUnread;

  /// Reading status filter chip
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get statusInProgress;

  /// Reading status filter chip
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// Hint for the new-collection name field
  ///
  /// In en, this message translates to:
  /// **'e.g. Favorites, Sci-Fi'**
  String get collectionNameHint;

  /// Helper text in the collection editor sheet
  ///
  /// In en, this message translates to:
  /// **'Long-press any book to manage its collections'**
  String get manageCollectionsHint;

  /// Page header above search results
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get results;

  /// Placeholder while content loads
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// Fallback when a value cannot be read
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// About page title
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// Short app description on the About page
  ///
  /// In en, this message translates to:
  /// **'An open-source app to search and download ebooks from multiple sources with E-Ink support.'**
  String get aboutDescription;

  /// Fork attribution line
  ///
  /// In en, this message translates to:
  /// **'This is a forked version maintained by warreth for personal use and community updates.'**
  String get aboutForkNote;

  /// Upstream attribution line
  ///
  /// In en, this message translates to:
  /// **'Original app by dstark5 (https://github.com/dstark5/Openlib).'**
  String get aboutOriginalNote;

  /// Version section header
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// Github section header
  ///
  /// In en, this message translates to:
  /// **'Github'**
  String get github;

  /// Link label to this fork
  ///
  /// In en, this message translates to:
  /// **'This Fork (by warreth)'**
  String get thisForkByWarreth;

  /// Link label to the issue tracker
  ///
  /// In en, this message translates to:
  /// **'Report An Issue'**
  String get reportAnIssue;

  /// Link label to the upstream project
  ///
  /// In en, this message translates to:
  /// **'Original Project (by dstark5)'**
  String get originalProject;

  /// Licence section header
  ///
  /// In en, this message translates to:
  /// **'Licence'**
  String get licence;

  /// Link label to the licence text
  ///
  /// In en, this message translates to:
  /// **'GPL v3.0 license'**
  String get gplLicense;

  /// Snackbar when opening an external link fails
  ///
  /// In en, this message translates to:
  /// **'Could not launch {url}'**
  String couldNotLaunch(String url);

  /// Settings page header
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'Search Providers'**
  String get searchProvidersSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'Library & Instances'**
  String get libraryInstancesSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get generalSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get readerSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advancedSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get updatesSection;

  /// Settings section header
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutSection;

  /// Settings card title
  ///
  /// In en, this message translates to:
  /// **'Archive Instance'**
  String get archiveInstance;

  /// Settings tile title
  ///
  /// In en, this message translates to:
  /// **'Mirrors & Providers'**
  String get mirrorsAndProviders;

  /// Settings card title
  ///
  /// In en, this message translates to:
  /// **'Font Size'**
  String get fontSizeTitle;

  /// Font scale slider readout
  ///
  /// In en, this message translates to:
  /// **'Scale: {value}x'**
  String scaleValue(String value);

  /// Font scale preview label
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// Settings tile title
  ///
  /// In en, this message translates to:
  /// **'Storage Location'**
  String get storageLocation;

  /// Settings switch tile title
  ///
  /// In en, this message translates to:
  /// **'Open PDF externally'**
  String get openPdfExternally;

  /// Settings switch tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Use your default PDF viewer'**
  String get useDefaultPdfViewer;

  /// Settings switch tile title
  ///
  /// In en, this message translates to:
  /// **'Open EPUB externally'**
  String get openEpubExternally;

  /// Settings switch tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Use your default EPUB reader'**
  String get useDefaultEpubReader;

  /// Settings switch tile title
  ///
  /// In en, this message translates to:
  /// **'Manual Download Button'**
  String get manualDownloadButton;

  /// Background challenge verification toggle
  ///
  /// In en, this message translates to:
  /// **'Verify challenges in background'**
  String get backgroundVerification;

  /// Background challenge verification toggle
  ///
  /// In en, this message translates to:
  /// **'Solve DDoS checks invisibly. Some devices fail this - turn it off to verify in a visible window instead'**
  String get backgroundVerificationHint;

  /// Background challenge verification toggle
  ///
  /// In en, this message translates to:
  /// **'If verification keeps failing, try turning off \"Verify challenges in background\" in Settings - some devices cannot solve checks invisibly.'**
  String get backgroundVerificationFix;

  /// Settings switch tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Show button to manually trigger downloads'**
  String get showManualDownloadHint;

  /// Settings tile title
  ///
  /// In en, this message translates to:
  /// **'About OpenlibExtended'**
  String get aboutOpenlib;

  /// Settings tile title
  ///
  /// In en, this message translates to:
  /// **'Redo Onboarding'**
  String get redoOnboarding;

  /// Settings tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Reset app setup and start over'**
  String get resetAppSetup;

  /// Settings tile title
  ///
  /// In en, this message translates to:
  /// **'Export Logs'**
  String get exportLogs;

  /// Settings tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Share diagnostic logs (last 5 min)'**
  String get shareDiagnosticLogs;

  /// Snackbar when log export fails
  ///
  /// In en, this message translates to:
  /// **'Failed to export logs: {error}'**
  String failedExportLogs(String error);

  /// Snackbar after switching instance
  ///
  /// In en, this message translates to:
  /// **'Instance changed successfully'**
  String get instanceChanged;

  /// Snackbar when instance ranking fails
  ///
  /// In en, this message translates to:
  /// **'Ranking failed: {error}'**
  String rankingFailed(String error);

  /// Settings switch tile title
  ///
  /// In en, this message translates to:
  /// **'Auto-Rank Instances'**
  String get autoRankInstances;

  /// Settings switch tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Automatically sort by speed on startup'**
  String get sortBySpeedOnStartup;

  /// Settings tile title
  ///
  /// In en, this message translates to:
  /// **'Rank Instances Now'**
  String get rankInstancesNow;

  /// Snackbar when no update is available
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version ({version})'**
  String onLatestVersion(String version);

  /// Snackbar when the update check fails
  ///
  /// In en, this message translates to:
  /// **'Failed to check for updates: {error}'**
  String failedCheckUpdates(String error);

  /// Settings switch tile title
  ///
  /// In en, this message translates to:
  /// **'Include Beta Updates'**
  String get includeBetaUpdates;

  /// Settings switch tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Get pre-release versions'**
  String get getPreReleaseVersions;

  /// About page tile title to check GitHub releases for app updates
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdates;

  /// Snackbar after successful backup export
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// Snackbar when backup export fails
  ///
  /// In en, this message translates to:
  /// **'Failed to export backup: {error}'**
  String failedExportBackup(String error);

  /// Snackbar after successful backup import
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get backupRestored;

  /// Snackbar when backup import fails
  ///
  /// In en, this message translates to:
  /// **'Failed to import backup: {error}'**
  String failedImportBackup(String error);

  /// Snackbar refusing to disable the last provider
  ///
  /// In en, this message translates to:
  /// **'At least one search source is needed'**
  String get atLeastOneSource;

  /// Snackbar summarizing instance ranking
  ///
  /// In en, this message translates to:
  /// **'Ranked! Fastest: {name} ({time}ms)'**
  String rankedFastest(String name, String time);

  /// Snackbar when ranking finds no reachable instance
  ///
  /// In en, this message translates to:
  /// **'Ranking complete'**
  String get rankingComplete;

  /// Libgen provider subtitle
  ///
  /// In en, this message translates to:
  /// **'Fast, direct downloads - searched first'**
  String get providerLibgenCatalog;

  /// Z-Library provider subtitle
  ///
  /// In en, this message translates to:
  /// **'Mirrors rotate; may need a login'**
  String get providerZlibMirrors;

  /// Settings card title
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeTitle;

  /// Native save dialog title for backups
  ///
  /// In en, this message translates to:
  /// **'Save Backup'**
  String get saveBackupTitle;

  /// Native file picker dialog title
  ///
  /// In en, this message translates to:
  /// **'Pick a backup file'**
  String get pickBackupFile;

  /// Snackbar when an imported file is invalid
  ///
  /// In en, this message translates to:
  /// **'That file is not an OpenlibExtended backup'**
  String get notABackup;

  /// Snackbar after ranking mirrors
  ///
  /// In en, this message translates to:
  /// **'Mirrors tested and ranked by speed'**
  String get mirrorsTestedRanked;

  /// Snackbar when mirror testing fails
  ///
  /// In en, this message translates to:
  /// **'Testing failed: {error}'**
  String testingFailed(String error);

  /// Dialog title for adding a mirror
  ///
  /// In en, this message translates to:
  /// **'Add Custom Mirror'**
  String get addCustomMirror;

  /// Mirror form field label
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// Mirror name field hint
  ///
  /// In en, this message translates to:
  /// **'e.g., My LibGen mirror'**
  String get nameHint;

  /// Mirror service dropdown label
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get serviceLabel;

  /// Mirror URL field label
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get urlLabel;

  /// Mirror URL field hint
  ///
  /// In en, this message translates to:
  /// **'https://example.com'**
  String get urlHint;

  /// Validation snackbar for the mirror form
  ///
  /// In en, this message translates to:
  /// **'Please fill all fields'**
  String get pleaseFillAllFields;

  /// URL validation snackbar
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid URL with http:// or https://'**
  String get enterValidUrl;

  /// Snackbar after adding a mirror
  ///
  /// In en, this message translates to:
  /// **'Mirror added successfully'**
  String get mirrorAdded;

  /// Dialog title for deleting a mirror
  ///
  /// In en, this message translates to:
  /// **'Delete Mirror'**
  String get deleteMirror;

  /// Mirror deletion confirmation
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{name}\"?'**
  String deleteMirrorConfirm(String name);

  /// Snackbar after deleting a mirror
  ///
  /// In en, this message translates to:
  /// **'Mirror deleted'**
  String get mirrorDeleted;

  /// Snackbar refusing to delete a default mirror
  ///
  /// In en, this message translates to:
  /// **'Cannot delete default mirrors'**
  String get cannotDeleteDefaultMirrors;

  /// Screen title for mirror management
  ///
  /// In en, this message translates to:
  /// **'Manage Mirrors'**
  String get manageMirrors;

  /// Empty state when no mirrors exist
  ///
  /// In en, this message translates to:
  /// **'No mirrors available'**
  String get noMirrorsAvailable;

  /// Generic error display
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorLabel(String error);

  /// Floating action button label
  ///
  /// In en, this message translates to:
  /// **'Add mirror'**
  String get addMirror;

  /// Tooltip for the rank button
  ///
  /// In en, this message translates to:
  /// **'Test & rank mirrors by speed'**
  String get testRankMirrors;

  /// Mirror status when ping fails
  ///
  /// In en, this message translates to:
  /// **'unreachable'**
  String get unreachable;

  /// Open the downloaded file button
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// Snackbar when opening a file fails
  ///
  /// In en, this message translates to:
  /// **'Unable to open file!'**
  String get unableToOpenFile;

  /// Button opening the book page on the source site
  ///
  /// In en, this message translates to:
  /// **'Open in site'**
  String get openInSite;

  /// Snackbar after deleting a book
  ///
  /// In en, this message translates to:
  /// **'Book has been Deleted!'**
  String get bookDeleted;

  /// Delete confirmation dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete Book'**
  String get deleteBook;

  /// Delete confirmation dialog body
  ///
  /// In en, this message translates to:
  /// **'This is permanent and cannot be undone'**
  String get deletePermanentWarning;

  /// Retry button on the error screen
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get tryAgain;

  /// Error screen action revealing page HTML
  ///
  /// In en, this message translates to:
  /// **'Show blocked page content'**
  String get showBlockedContent;

  /// Error screen action for manual captcha solving
  ///
  /// In en, this message translates to:
  /// **'Verify in Browser'**
  String get verifyInBrowser;

  /// Dialog title for the verification chooser
  ///
  /// In en, this message translates to:
  /// **'Manual Verification Required'**
  String get manualVerificationRequired;

  /// Verification option label
  ///
  /// In en, this message translates to:
  /// **'System Browser'**
  String get systemBrowser;

  /// Verification option label
  ///
  /// In en, this message translates to:
  /// **'Embedded Browser'**
  String get embeddedBrowser;

  /// Snackbar when the verification URL is missing
  ///
  /// In en, this message translates to:
  /// **'Unable to open verification page - no URL available'**
  String get unableToOpenVerification;

  /// Dialog title showing the blocked page HTML
  ///
  /// In en, this message translates to:
  /// **'Blocked Page Content'**
  String get blockedPageContent;

  /// Snackbar after copying text
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// Reader help overlay dismiss button
  ///
  /// In en, this message translates to:
  /// **'Got it!'**
  String get gotIt;

  /// Copy-to-clipboard button
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// Error screen hint heading
  ///
  /// In en, this message translates to:
  /// **'Try using a VPN'**
  String get tryUsingVpn;

  /// Home page header for the trending tab
  ///
  /// In en, this message translates to:
  /// **'Trending'**
  String get trending;

  /// Home page header for the genres tab
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get genres;

  /// Snackbar after copying a book's file path
  ///
  /// In en, this message translates to:
  /// **'Copied the book path to your clipboard'**
  String get copiedBookPath;

  /// Tooltip on the pause button
  ///
  /// In en, this message translates to:
  /// **'Pause download'**
  String get pauseDownload;

  /// Tooltip on the resume button
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get resumeDownload;

  /// Tooltip on the cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get cancelDownload;

  /// Snackbar after copying a book link
  ///
  /// In en, this message translates to:
  /// **'Copied the book link to your clipboard'**
  String get copiedBookLink;

  /// Snackbar when no mirror can serve the book
  ///
  /// In en, this message translates to:
  /// **'No mirrors available!'**
  String get noMirrors;

  /// Snackbar when the manual download page produced no link
  ///
  /// In en, this message translates to:
  /// **'Could not fetch download links. Try again or pick another source.'**
  String get downloadLinksFailed;

  /// Button saving the book to the library
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get addToMyLibrary;

  /// Snackbar when a download begins
  ///
  /// In en, this message translates to:
  /// **'Download started in background'**
  String get downloadStartedBackground;

  /// Snackbar when a download completes
  ///
  /// In en, this message translates to:
  /// **'Book has been downloaded!'**
  String get bookDownloaded;

  /// Snackbar when advancing without a folder
  ///
  /// In en, this message translates to:
  /// **'Please select a storage folder to continue'**
  String get selectStorageToContinue;

  /// Final onboarding button
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// Onboarding advance button
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// Onboarding welcome heading
  ///
  /// In en, this message translates to:
  /// **'Welcome to OpenlibExtended'**
  String get welcomeTitle;

  /// Onboarding welcome body
  ///
  /// In en, this message translates to:
  /// **'Your personal gateway to a world of knowledge. Let\'s get you set up.'**
  String get welcomeSubtitle;

  /// Onboarding storage page heading
  ///
  /// In en, this message translates to:
  /// **'Where should we store your books?'**
  String get whereToStoreBooks;

  /// Storage path placeholder
  ///
  /// In en, this message translates to:
  /// **'No path selected'**
  String get noPathSelected;

  /// Storage folder picker button
  ///
  /// In en, this message translates to:
  /// **'Select Folder'**
  String get selectFolder;

  /// Storage folder explanation
  ///
  /// In en, this message translates to:
  /// **'We\'ll only look for PDF/EPUB files in this folder. No recursive scanning of subfolders.'**
  String get storageScanNote;

  /// Onboarding updates page heading
  ///
  /// In en, this message translates to:
  /// **'Automatic Updates'**
  String get automaticUpdates;

  /// Update prompt action: Skip this version
  ///
  /// In en, this message translates to:
  /// **'Skip this version'**
  String get skipVersion;

  /// Update prompt action: Remind me later
  ///
  /// In en, this message translates to:
  /// **'Remind me later'**
  String get remindLater;

  /// Update prompt action: Update now
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get updateNow;

  /// Onboarding switch title
  ///
  /// In en, this message translates to:
  /// **'Automatically check for updates'**
  String get enableAutoUpdates;

  /// Onboarding switch subtitle
  ///
  /// In en, this message translates to:
  /// **'Not recommended if you installed via F-Droid (F-Droid handles updates).'**
  String get autoUpdatesFdroidNote;

  /// Onboarding switch title
  ///
  /// In en, this message translates to:
  /// **'Enable Beta Updates'**
  String get enableBetaUpdatesOnboarding;

  /// Onboarding switch subtitle
  ///
  /// In en, this message translates to:
  /// **'Get pre-release versions (beta updates) when available.'**
  String get betaUpdatesNote;

  /// Onboarding sponsor page heading
  ///
  /// In en, this message translates to:
  /// **'Support This App'**
  String get supportThisApp;

  /// Onboarding sponsor page body
  ///
  /// In en, this message translates to:
  /// **'If you enjoy this app, consider supporting its development. It helps me dedicate more time to making it better!'**
  String get sponsorPitch;

  /// Sponsor link button
  ///
  /// In en, this message translates to:
  /// **'Sponsor on GitHub'**
  String get sponsorOnGithub;

  /// Onboarding notifications page heading
  ///
  /// In en, this message translates to:
  /// **'Stay Updated'**
  String get stayUpdated;

  /// Onboarding notifications switch subtitle
  ///
  /// In en, this message translates to:
  /// **'Get notified when downloads complete.'**
  String get notifyOnComplete;

  /// Onboarding theme page heading
  ///
  /// In en, this message translates to:
  /// **'Choose a Theme'**
  String get chooseTheme;

  /// Theme card label
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get lightThemeShort;

  /// Theme card label
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get darkThemeShort;

  /// AppBar title on the challenge solver screen
  ///
  /// In en, this message translates to:
  /// **'Verifying Access'**
  String get verifyingAccess;

  /// Webview verification finish button
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// Snackbar when TTS has no text
  ///
  /// In en, this message translates to:
  /// **'Nothing to read on this page'**
  String get nothingToRead;

  /// Snackbar when TTS finds no voice
  ///
  /// In en, this message translates to:
  /// **'No voice available for reading aloud'**
  String get noVoiceAvailable;

  /// TTS pause tooltip
  ///
  /// In en, this message translates to:
  /// **'Pause reading aloud'**
  String get pauseReadingAloud;

  /// TTS start/resume tooltip
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get resumeReadingAloud;

  /// TTS stop tooltip
  ///
  /// In en, this message translates to:
  /// **'Stop reading aloud'**
  String get stopReadingAloud;

  /// TTS speed control tooltip
  ///
  /// In en, this message translates to:
  /// **'Speech speed'**
  String get speechSpeed;

  /// Reader font control tooltip
  ///
  /// In en, this message translates to:
  /// **'Decrease font size'**
  String get decreaseFontSize;

  /// Reader font control tooltip
  ///
  /// In en, this message translates to:
  /// **'Increase font size'**
  String get increaseFontSize;

  /// Dialog dismiss button
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Library sort menu tooltip
  ///
  /// In en, this message translates to:
  /// **'Sort library'**
  String get sortLibrary;

  /// Mirror health refresh tooltip
  ///
  /// In en, this message translates to:
  /// **'Reload health data'**
  String get reloadHealthData;

  /// Tooltip for adding a mirror of a given service
  ///
  /// In en, this message translates to:
  /// **'Add a {title} mirror'**
  String addServiceMirror(String title);

  /// Mirror delete button tooltip
  ///
  /// In en, this message translates to:
  /// **'Delete mirror'**
  String get deleteMirrorTooltip;

  /// Snackbar when the device has no TTS engine installed
  ///
  /// In en, this message translates to:
  /// **'No speech engine found. Install one (e.g. Speech Services) in system settings.'**
  String get ttsEngineMissing;

  /// PDF reader previous page button tooltip
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPage;

  /// PDF reader next page button tooltip
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPage;

  /// Header on the search results page naming the catalog that produced the results
  ///
  /// In en, this message translates to:
  /// **'Results from {source}'**
  String searchingOn(String source);

  /// Short source label for Library Genesis results
  ///
  /// In en, this message translates to:
  /// **'LibGen'**
  String get sourceLibgen;

  /// Short source label for Z-Library results
  ///
  /// In en, this message translates to:
  /// **'Z-Library'**
  String get sourceZlib;

  /// Notification/UI text naming the mirror serving the download
  ///
  /// In en, this message translates to:
  /// **'Downloading from {source}'**
  String downloadFrom(String source);

  /// Shown while a search redirects to the next catalog after an empty page
  ///
  /// In en, this message translates to:
  /// **'No results here, trying next source…'**
  String get tryingNextSource;

  /// Tiny hint that slow IPFS mirrors were deprioritized
  ///
  /// In en, this message translates to:
  /// **'Using faster mirrors'**
  String get slowMirrorsSkipped;

  /// Upgrade screen title naming the new version
  ///
  /// In en, this message translates to:
  /// **'What\'s new in {version}'**
  String whatsNewTitle(String version);

  /// One-line intro on the upgrade screen
  ///
  /// In en, this message translates to:
  /// **'OpenlibExtended was updated. Here is what changed.'**
  String get whatsNewIntro;

  /// Tab label listing this release's features
  ///
  /// In en, this message translates to:
  /// **'New features'**
  String get whatsNewTabFeatures;

  /// Tab label offering the instance-list update
  ///
  /// In en, this message translates to:
  /// **'Sources & mirrors'**
  String get whatsNewTabSources;

  /// Explains what the instance-list update on upgrade does
  ///
  /// In en, this message translates to:
  /// **'This release adds new search providers and mirrors. Update your list to drop dead mirrors and add the new ones; all three search providers get enabled.'**
  String get whatsNewProvidersHint;

  /// Button that re-syncs the stored mirror list with the shipped defaults
  ///
  /// In en, this message translates to:
  /// **'Update mirror list'**
  String get whatsNewUpdateInstances;

  /// Confirmation after the mirror list was re-synced
  ///
  /// In en, this message translates to:
  /// **'Mirror list updated'**
  String get whatsNewInstancesUpdated;

  /// Button closing the upgrade screen and entering the app
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get whatsNewContinue;

  /// Release note about the download speed fix
  ///
  /// In en, this message translates to:
  /// **'Downloads start faster: no mirror probing, fast hosts first, slow IPFS gateways last.'**
  String get whatsNewFeatureSpeed;

  /// Release note about the source badges
  ///
  /// In en, this message translates to:
  /// **'Every search result and download now shows which catalog it came from.'**
  String get whatsNewFeatureSourceLabels;

  /// Release note about the lazy cover fix
  ///
  /// In en, this message translates to:
  /// **'Missing LibGen covers are fetched from the book\'s detail page.'**
  String get whatsNewFeatureCovers;

  /// Screen title for the mirrors management page
  ///
  /// In en, this message translates to:
  /// **'Mirrors'**
  String get mirrorsTitle;

  /// Toggle title for automatic mirror ordering
  ///
  /// In en, this message translates to:
  /// **'Automatic mirror order'**
  String get automaticMirrorOrder;

  /// Subtitle when auto mirror order is enabled
  ///
  /// In en, this message translates to:
  /// **'Easiest protection first, then fastest reachable mirror. Recommended.'**
  String get automaticMirrorOrderSubtitle;

  /// Subtitle when manual mirror order is enabled
  ///
  /// In en, this message translates to:
  /// **'Manual: use the arrows to set your own order.'**
  String get manualMirrorOrderSubtitle;

  /// Subtitle for Library Genesis section on mirrors page
  ///
  /// In en, this message translates to:
  /// **'Fast, challenge-free downloads when a mirror is up'**
  String get mirrorLibgenSubtitle;

  /// Subtitle for Z-Library section on mirrors page
  ///
  /// In en, this message translates to:
  /// **'DiamWall mirrors solve headlessly'**
  String get mirrorZlibSubtitle;

  /// Subtitle for WeLib section on mirrors page
  ///
  /// In en, this message translates to:
  /// **'Large fallback catalog (search requires browser captcha)'**
  String get mirrorWelibSubtitle;

  /// Snackbar when mirror refresh has no changes
  ///
  /// In en, this message translates to:
  /// **'Mirror list is up to date'**
  String get mirrorListUpToDate;

  /// Snackbar summarizing mirror refresh change count
  ///
  /// In en, this message translates to:
  /// **'Mirror list updated: {count} change(s)'**
  String mirrorListUpdatedCount(int count);

  /// Snackbar when all mirror directories are unreachable
  ///
  /// In en, this message translates to:
  /// **'Could not reach mirror directories - no mirror list available'**
  String get mirrorCatalogUnreachable;

  /// Snackbar when refreshing mirrors fails
  ///
  /// In en, this message translates to:
  /// **'Refresh failed: {error}'**
  String refreshFailed(String error);

  /// Empty state title for a service with no mirrors
  ///
  /// In en, this message translates to:
  /// **'No mirrors reported'**
  String get noMirrorsReported;

  /// Empty state subtitle for a service with no mirrors
  ///
  /// In en, this message translates to:
  /// **'Directory has no entry (yet) or could not be reached.'**
  String get noMirrorsReportedSubtitle;

  /// Error tile title on mirrors page
  ///
  /// In en, this message translates to:
  /// **'Could not load mirrors'**
  String get couldNotLoadMirrors;

  /// Status text for a down mirror
  ///
  /// In en, this message translates to:
  /// **'reported down - never contacted'**
  String get reportedDownNeverContacted;

  /// Footer explanation on mirrors page
  ///
  /// In en, this message translates to:
  /// **'Mirror addresses come from open-slum.org, open-slum.pages.dev, Awesome-Zlibrary, and your custom pins. Down or tripped mirrors are skipped automatically.'**
  String get mirrorFooterNote;

  /// Tooltip to move a mirror higher in priority
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// Tooltip to move a mirror lower in priority
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// AppBar tooltip to run local mirror probing
  ///
  /// In en, this message translates to:
  /// **'Probe local mirror connectivity'**
  String get probeMirrorsTooltip;

  /// Snackbar shown when local probing starts
  ///
  /// In en, this message translates to:
  /// **'Testing mirror connectivity…'**
  String get probingMirrors;

  /// Snackbar summarizing local mirror probe results
  ///
  /// In en, this message translates to:
  /// **'Probed {reachable}/{total} mirrors reachable locally'**
  String probeSummary(int reachable, int total);

  /// Badge on user custom mirrors
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get customPinnedBadge;

  /// Badge on circuit-broken mirrors
  ///
  /// In en, this message translates to:
  /// **'Cooldown'**
  String get circuitTrippedBadge;

  /// Badge on mirrors blocked on local network
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get locallyUnreachableBadge;

  /// Localized label for DiamWall protection
  ///
  /// In en, this message translates to:
  /// **'DiamWall'**
  String get protectionDiamwall;

  /// Localized label for DDoS-Guard protection
  ///
  /// In en, this message translates to:
  /// **'DDoS-Guard'**
  String get protectionDdosGuard;

  /// Localized label for Cloudflare protection
  ///
  /// In en, this message translates to:
  /// **'Cloudflare'**
  String get protectionCloudflare;

  /// Localized label for unknown protection
  ///
  /// In en, this message translates to:
  /// **'Protected'**
  String get protectionUnknown;

  /// Status badge label when mirror is up
  ///
  /// In en, this message translates to:
  /// **'UP'**
  String get slumStatusUp;

  /// Status badge label when mirror is protected
  ///
  /// In en, this message translates to:
  /// **'PROTECTED'**
  String get slumStatusProtected;

  /// Status badge label when mirror is degraded
  ///
  /// In en, this message translates to:
  /// **'DEGRADED'**
  String get slumStatusDegraded;

  /// Status badge label when mirror is down
  ///
  /// In en, this message translates to:
  /// **'DOWN'**
  String get slumStatusDown;

  /// Status badge label when mirror status is unknown
  ///
  /// In en, this message translates to:
  /// **'UNKNOWN'**
  String get slumStatusUnknown;

  /// Hint text in the search field
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchHint;

  /// Label for content type filter dropdown
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get filterTypeLabel;

  /// Label for sort order filter dropdown
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get filterSortLabel;

  /// Label for file extension filter dropdown
  ///
  /// In en, this message translates to:
  /// **'File type'**
  String get filterFileTypeLabel;

  /// Label for language filter dropdown
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get filterLanguageLabel;

  /// Label for publication year filter dropdown
  ///
  /// In en, this message translates to:
  /// **'Year Published'**
  String get filterYearLabel;

  /// Filter option meaning any value
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// Display label for Chinese language filter entry
  ///
  /// In en, this message translates to:
  /// **'中文 (Chinese)'**
  String get filterLanguageChinese;

  /// Toggle label to search Simplified and Traditional Chinese together
  ///
  /// In en, this message translates to:
  /// **'Sync Simp/Trad'**
  String get syncTraditionalSimplified;

  /// Subtitle/tooltip for Simplified/Traditional sync toggle
  ///
  /// In en, this message translates to:
  /// **'Also match Traditional/Simplified Chinese variants'**
  String get syncTraditionalSimplifiedHint;

  /// Action button to reset search filters
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// Subtitle shown while concurrent streaming search starts
  ///
  /// In en, this message translates to:
  /// **'Searching enabled catalogs concurrently…'**
  String get streamingSearching;

  /// Status label while a provider is running
  ///
  /// In en, this message translates to:
  /// **'Searching'**
  String get providerStatusSearching;

  /// Status label showing result count from a provider
  ///
  /// In en, this message translates to:
  /// **'{count}'**
  String providerStatusResults(int count);

  /// Status label when a provider failed
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get providerStatusFailed;

  /// Status label when a provider is cooling down after HTTP 429
  ///
  /// In en, this message translates to:
  /// **'Limit ({seconds}s)'**
  String providerStatusRateLimited(int seconds);

  /// Banner summarizing currently active search filters
  ///
  /// In en, this message translates to:
  /// **'Filters: {summary}'**
  String activeFiltersBar(String summary);

  /// Settings tile title for exporting backup
  ///
  /// In en, this message translates to:
  /// **'Export Backup'**
  String get exportBackupTitle;

  /// Settings tile subtitle for exporting backup
  ///
  /// In en, this message translates to:
  /// **'Save data to a file'**
  String get exportBackupSubtitle;

  /// Settings tile title for importing backup
  ///
  /// In en, this message translates to:
  /// **'Import Backup'**
  String get importBackupTitle;

  /// Settings tile subtitle for importing backup
  ///
  /// In en, this message translates to:
  /// **'Restore data from a file'**
  String get importBackupSubtitle;

  /// Section header above active downloads list
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsHeader;

  /// Action button in downloads list when verification is required
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get downloadVerify;

  /// Download task status when queued
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get downloadStatusQueued;

  /// Download task status while fetching mirrors
  ///
  /// In en, this message translates to:
  /// **'Getting mirrors...'**
  String get downloadStatusFetchingMirrors;

  /// Download task status while resolving download URL
  ///
  /// In en, this message translates to:
  /// **'Finding mirror...'**
  String get downloadStatusDownloadingMirrors;

  /// Download task status while downloading
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloadStatusDownloading;

  /// Download task status when paused
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get downloadStatusPaused;

  /// Download task status while verifying hash
  ///
  /// In en, this message translates to:
  /// **'Verifying'**
  String get downloadStatusVerifying;

  /// Download task status when completed
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get downloadStatusCompleted;

  /// Download task status when failed
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get downloadStatusFailed;

  /// Download task status when cancelled
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get downloadStatusCancelled;

  /// Error card title for offline device
  ///
  /// In en, this message translates to:
  /// **'No Internet Connection'**
  String get errorTitleNoInternet;

  /// Error card title for Cloudflare or DDoS block
  ///
  /// In en, this message translates to:
  /// **'Access Blocked'**
  String get errorTitleCloudflare;

  /// Error card title for HTTP 403
  ///
  /// In en, this message translates to:
  /// **'Access Forbidden'**
  String get errorTitleForbidden;

  /// Error card title for request timeout
  ///
  /// In en, this message translates to:
  /// **'Connection Timed Out'**
  String get errorTitleTimeout;

  /// Error card title for HTTP 5xx
  ///
  /// In en, this message translates to:
  /// **'Service Unavailable'**
  String get errorTitleServerUnavailable;

  /// Error card title for HTTP 429
  ///
  /// In en, this message translates to:
  /// **'Too Many Requests'**
  String get errorTitleRateLimited;

  /// Error card title for DNS errors
  ///
  /// In en, this message translates to:
  /// **'DNS Resolution Failed'**
  String get errorTitleDns;

  /// Error card title for TLS/SSL errors
  ///
  /// In en, this message translates to:
  /// **'Secure Connection Failed'**
  String get errorTitleSsl;

  /// Fallback error card title
  ///
  /// In en, this message translates to:
  /// **'Something Went Wrong'**
  String get errorTitleUnknown;

  /// Error message for HTTP 429 rate limiting
  ///
  /// In en, this message translates to:
  /// **'Too many requests (HTTP 429). Cooling down for {seconds}s without hammering mirrors.'**
  String errorMsgRateLimited(int seconds);

  /// Suggested solutions for HTTP 429 rate limiting
  ///
  /// In en, this message translates to:
  /// **'• Wait for the cooldown timer to finish\n• Try selecting an alternate source (LibGen or Z-Library)\n• Avoid rapid repeated searches'**
  String get errorSolutionRateLimited;

  /// Suggested solutions when offline
  ///
  /// In en, this message translates to:
  /// **'• Check Wi-Fi or mobile data connectivity\n• If behind a proxy or VPN, confirm it is active'**
  String get errorSolutionNoInternet;

  /// Suggested solutions for DDoS/Cloudflare blocks
  ///
  /// In en, this message translates to:
  /// **'• Tap Verify in Browser below to complete verification manually, or inspect the blocked page\n• If verification fails to open or times out, try switching your network or proxy node\n• Switch to another mirror in Settings > Nodes'**
  String get errorSolutionCloudflare;

  /// Suggested solutions for timeout errors
  ///
  /// In en, this message translates to:
  /// **'• Probe mirrors in Settings > Mirrors to skip timed-out hosts\n• Add a reachable custom mirror in Settings > Mirrors'**
  String get errorSolutionTimeout;

  /// Suggested solutions for DNS resolution errors
  ///
  /// In en, this message translates to:
  /// **'• Domain may be unreachable or DNS-poisoned on this network\n• Probe mirrors or add a custom mirror in Settings > Mirrors'**
  String get errorSolutionDns;

  /// Heading above troubleshooting steps
  ///
  /// In en, this message translates to:
  /// **'Suggested Solutions'**
  String get suggestedSolutions;

  /// Technical error details line in dialog
  ///
  /// In en, this message translates to:
  /// **'Error: {details}'**
  String technicalDetailsLabel(String details);

  /// Snackbar confirming custom mirror priority
  ///
  /// In en, this message translates to:
  /// **'Mirror pinned with top priority'**
  String get mirrorAlreadyExists;

  /// Hint showing accepted custom mirror URL formats
  ///
  /// In en, this message translates to:
  /// **'e.g. z-lib.example.com or https://mirror.example'**
  String get customMirrorUrlHint;

  /// Settings title and sheet label for Z-Library account
  ///
  /// In en, this message translates to:
  /// **'Z-Library Account & Quota'**
  String get zlibAccountTitle;

  /// Quota capsule text when not signed in to Z-Library
  ///
  /// In en, this message translates to:
  /// **'Z-Library: Guest mode (tap to sign in for quota)'**
  String get zlibNotSignedIn;

  /// Title of the Z-Library login screen
  ///
  /// In en, this message translates to:
  /// **'Sign in to Z-Library'**
  String get zlibLoginTitle;

  /// Email input field label
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get zlibEmailLabel;

  /// Password input field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get zlibPasswordLabel;

  /// Submit login button
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get zlibSignInButton;

  /// Sign out button on account screen
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get zlibSignOutButton;

  /// Tab title for browser cookie capture login
  ///
  /// In en, this message translates to:
  /// **'WebView'**
  String get zlibWebLoginTab;

  /// Tab title for manual remix_userid/remix_userkey login
  ///
  /// In en, this message translates to:
  /// **'Token'**
  String get zlibTokenLoginTab;

  /// Tab title for email/password login
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get zlibPasswordLoginTab;

  /// Manual token user ID field label
  ///
  /// In en, this message translates to:
  /// **'User ID (remix_userid)'**
  String get zlibUserIdLabel;

  /// Manual token user key field label
  ///
  /// In en, this message translates to:
  /// **'User Key (remix_userkey)'**
  String get zlibUserKeyLabel;

  /// Quota capsule label for standard account
  ///
  /// In en, this message translates to:
  /// **'Remaining: {remaining} / {limit} today (used {used})'**
  String zlibQuotaSummary(int used, int limit, int remaining);

  /// Quota capsule label for Premium account
  ///
  /// In en, this message translates to:
  /// **'Premium · Remaining: {remaining} / {limit} today (used {used})'**
  String zlibQuotaPremiumSummary(int used, int limit, int remaining);

  /// Tag shown when cached quota needs refresh
  ///
  /// In en, this message translates to:
  /// **'cached'**
  String get zlibQuotaStaleTag;

  /// Quota capsule text when daily downloads remaining is 0
  ///
  /// In en, this message translates to:
  /// **'Today\'s quota exhausted — use LibGen or wait for reset'**
  String get zlibQuotaExhaustedHint;

  /// Quota capsule label before first quota fetch completes
  ///
  /// In en, this message translates to:
  /// **'Signed in · Tap to refresh Z-Library quota'**
  String get zlibQuotaPending;

  /// Snackbar shown after Z-Library sign-in succeeds
  ///
  /// In en, this message translates to:
  /// **'Signed in to Z-Library'**
  String get zlibLoginSuccess;

  /// Snackbar when Z-Library sign-in fails
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed: {error}'**
  String zlibLoginFailed(String error);

  /// Tooltip/button to refresh /eapi/user/profile
  ///
  /// In en, this message translates to:
  /// **'Refresh quota'**
  String get zlibRefreshQuota;

  /// Instructions on WebView login tab
  ///
  /// In en, this message translates to:
  /// **'Sign in on an available Z-Library mirror below. Credentials are saved encrypted via Android Keystore once login cookies appear.'**
  String get zlibWebLoginHint;

  /// Button on WebView login tab to read cookies immediately
  ///
  /// In en, this message translates to:
  /// **'Read login session now'**
  String get zlibWebCheckCookieButton;

  /// Instructions on Token login tab
  ///
  /// In en, this message translates to:
  /// **'Paste your remix_userid and remix_userkey cookies directly. Stored encrypted on-device and never attached to CDN downloads.'**
  String get zlibTokenLoginHint;

  /// Header showing active Z-Library user
  ///
  /// In en, this message translates to:
  /// **'Signed in: {account}'**
  String zlibSignedInAccount(String account);

  /// Capsule label during HTTP 429 cooldown
  ///
  /// In en, this message translates to:
  /// **'Z-Library cooldown: {seconds}s remaining'**
  String zlibRateLimitCooldown(int seconds);

  /// Action card title when Z-Library requests account login
  ///
  /// In en, this message translates to:
  /// **'Z-Library requires sign-in'**
  String get refusalTitleLoginRequired;

  /// Action card title when daily download limit is exhausted
  ///
  /// In en, this message translates to:
  /// **'Daily download quota reached'**
  String get refusalTitleDailyLimit;

  /// Action card title when mirror returns HTTP 517
  ///
  /// In en, this message translates to:
  /// **'Current mirror triggered firewall (517)'**
  String get refusalTitleFirewall517;

  /// Action card title when rate limited
  ///
  /// In en, this message translates to:
  /// **'Too many requests (429)'**
  String get refusalTitleRateLimited;

  /// Action button opening Z-Library login
  ///
  /// In en, this message translates to:
  /// **'Sign in to Z-Library'**
  String get refusalActionSignIn;

  /// Action button searching LibGen by title/author
  ///
  /// In en, this message translates to:
  /// **'Search free-quota LibGen'**
  String get refusalActionSwitchLibgen;

  /// Action button opening Mirror management to switch mirror
  ///
  /// In en, this message translates to:
  /// **'Switch & probe mirrors'**
  String get refusalActionSwitchMirror;

  /// Secondary button for Mirror settings
  ///
  /// In en, this message translates to:
  /// **'Open Mirror Settings'**
  String get refusalActionOpenMirrors;

  /// Settings switch title enabling monochrome E-Ink optimizations
  ///
  /// In en, this message translates to:
  /// **'E-Ink Display Mode'**
  String get einkModeTitle;

  /// Settings switch subtitle for E-Ink mode
  ///
  /// In en, this message translates to:
  /// **'Pure white background, black text & borders, no animations, paged lists, 3s throttled progress'**
  String get einkModeSubtitle;

  /// Settings switch title disabling transitions and ripples
  ///
  /// In en, this message translates to:
  /// **'Reduce Animations'**
  String get reduceAnimationsTitle;

  /// Settings switch subtitle for animation reduction
  ///
  /// In en, this message translates to:
  /// **'Disable page transitions, ripples, and continuous spinners'**
  String get reduceAnimationsSubtitle;

  /// Helper note showing low-RAM automatic rule
  ///
  /// In en, this message translates to:
  /// **'Enabled automatically for devices under 6 GB RAM'**
  String get reduceAnimationsAutoLowRam;

  /// Settings switch title hiding covers in E-Ink lists
  ///
  /// In en, this message translates to:
  /// **'Hide Covers in E-Ink Mode'**
  String get einkHideCoversTitle;

  /// Settings switch subtitle for E-Ink cover hiding
  ///
  /// In en, this message translates to:
  /// **'Hide cover thumbnails in lists only (book details always show covers)'**
  String get einkHideCoversSubtitle;

  /// Settings switch title enabling <1.5 GB RAM and weak-CPU optimizations
  ///
  /// In en, this message translates to:
  /// **'Low-Spec Performance Mode'**
  String get lowSpecModeTitle;

  /// Settings switch subtitle explaining low-spec performance mode
  ///
  /// In en, this message translates to:
  /// **'Cap image cache to 10 MB, limit search concurrency, skip startup mirror probing, and disable background WebView'**
  String get lowSpecModeSubtitle;

  /// Helper note showing ultra-low-RAM automatic rule
  ///
  /// In en, this message translates to:
  /// **'Enabled automatically for devices under 1.5 GB RAM'**
  String get lowSpecModeAutoRam;

  /// Section title for switching between Lite and Full UI versions
  ///
  /// In en, this message translates to:
  /// **'Interface Version'**
  String get uiVersionTitle;

  /// Button label for native E-Ink Lite version
  ///
  /// In en, this message translates to:
  /// **'Lite'**
  String get uiVersionLite;

  /// Button label for full Flutter UI version
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get uiVersionFull;

  /// Onboarding button label switching to native E-Ink Lite mode
  ///
  /// In en, this message translates to:
  /// **'Lite Mode (E-Ink / Low-RAM)'**
  String get uiVersionLiteOption;

  /// About page tile subtitle for checking updates
  ///
  /// In en, this message translates to:
  /// **'Check GitHub Releases for a newer version'**
  String get checkForUpdatesSubtitle;

  /// Status text shown while checking for app updates
  ///
  /// In en, this message translates to:
  /// **'Checking for updates...'**
  String get checkingForUpdates;

  /// Snackbar message when no newer release is available
  ///
  /// In en, this message translates to:
  /// **'You are already on the latest version ({version})'**
  String upToDateMessage(String version);

  /// Dialog title when a newer GitHub release is found
  ///
  /// In en, this message translates to:
  /// **'New version available: {version}'**
  String newVersionAvailable(String version);

  /// Error message shown when update check fails
  ///
  /// In en, this message translates to:
  /// **'Failed to check for updates: {error}'**
  String updateCheckFailed(String error);

  /// Dialog action button opening the GitHub release download URL
  ///
  /// In en, this message translates to:
  /// **'Open Download Page'**
  String get downloadUpdate;

  /// Pagination footer text in E-Ink results view
  ///
  /// In en, this message translates to:
  /// **'Page {current} / {total}'**
  String einkPageIndicator(int current, int total);

  /// Previous page button in E-Ink results view
  ///
  /// In en, this message translates to:
  /// **'Prev'**
  String get einkPrevPage;

  /// Next page button in E-Ink results view
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get einkNextPage;

  /// High-contrast text badge on downloaded E-Ink cards
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get einkDownloadedTag;

  /// Onboarding display mode heading
  ///
  /// In en, this message translates to:
  /// **'Choose Display Mode'**
  String get displayModeSetupTitle;

  /// Onboarding display option for color screens
  ///
  /// In en, this message translates to:
  /// **'Color Phone / Tablet'**
  String get displayModeColorOption;

  /// Onboarding display option for E-Ink readers
  ///
  /// In en, this message translates to:
  /// **'E-Ink Reader'**
  String get displayModeEinkOption;

  /// Fallback storage button on first-launch folder step
  ///
  /// In en, this message translates to:
  /// **'Use app default folder'**
  String get useDefaultFolderFallback;

  /// Primary onboarding button to request storage permission and create Download/BookFinder
  ///
  /// In en, this message translates to:
  /// **'Grant access & create Download/BookFinder'**
  String get createDownloadsFolderButton;

  /// Secondary onboarding button to pick a custom folder via Android SAF
  ///
  /// In en, this message translates to:
  /// **'Choose another folder'**
  String get pickOtherFolderButton;

  /// Snackbar message shown when creating Download/BookFinder fails due to missing storage permission
  ///
  /// In en, this message translates to:
  /// **'Please grant storage permission, or choose another folder below.'**
  String get storagePermissionRequired;

  /// Button to return to the previous onboarding step
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get previousStep;

  /// Explanation on first-launch storage step
  ///
  /// In en, this message translates to:
  /// **'BookFinder will create a BookFinder folder inside your public Download directory so external readers can open downloaded books easily.'**
  String get storageFolderRequiredHint;

  /// Helper note when SAF tree URI is chosen
  ///
  /// In en, this message translates to:
  /// **'Selected folder is persisted via Android SAF with external reader access.'**
  String get storageSelectedSafHint;

  /// Local mirror probe badge label when mirror responds 200 directly
  ///
  /// In en, this message translates to:
  /// **'Reachable'**
  String get probeLocalReachable;

  /// Local mirror probe badge label when mirror presents solvable PoW/browser challenge
  ///
  /// In en, this message translates to:
  /// **'Challenge solvable'**
  String get probeChallengeSolvable;

  /// Local mirror probe badge label when mirror responds HTTP 517
  ///
  /// In en, this message translates to:
  /// **'Firewall (517)'**
  String get probeFirewall517;

  /// Instruction banner shown above the manual challenge solver WebView
  ///
  /// In en, this message translates to:
  /// **'Complete verification below. If it doesn\'t return automatically after passing, tap Done.'**
  String get manualVerifyBanner;

  /// Tooltip for button that opens the mirror in the manual verification WebView
  ///
  /// In en, this message translates to:
  /// **'Manual WebView verification'**
  String get manualVerifyMirrorTooltip;

  /// SnackBar shown after user completes manual WebView verification on a mirror
  ///
  /// In en, this message translates to:
  /// **'Verification completed; mirror promoted to top priority.'**
  String get manualVerifySuccess;

  /// Immediate snackbar shown when tapping Download before link resolution finishes
  ///
  /// In en, this message translates to:
  /// **'Preparing download link, please wait...'**
  String get downloadPreparing;

  /// Download button label while resolving mirror links
  ///
  /// In en, this message translates to:
  /// **'Preparing...'**
  String get downloadPreparingButton;

  /// Download button label showing live progress percentage
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String downloadInProgressPercent(int percent);

  /// Snackbar shown when user tries to start a duplicate download
  ///
  /// In en, this message translates to:
  /// **'This book is already downloading'**
  String get downloadAlreadyInProgress;

  /// Snackbar when a fast/direct download starts in background
  ///
  /// In en, this message translates to:
  /// **'Fast download started in background'**
  String get fastDownloadStartedBackground;

  /// Button label for opening WebView manual download page
  ///
  /// In en, this message translates to:
  /// **'Manual Download'**
  String get manualDownload;

  /// Empty state message on Downloads History page
  ///
  /// In en, this message translates to:
  /// **'No downloaded books yet'**
  String get emptyDownloadHistory;

  /// Message when download history search returns no items
  ///
  /// In en, this message translates to:
  /// **'No downloads match your search'**
  String get noMatchingDownloads;

  /// Menu item to open a downloaded book with an external reader app
  ///
  /// In en, this message translates to:
  /// **'Open with reader'**
  String get openWithReader;

  /// Menu item to open the stored book details page
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get viewDetails;

  /// Sort download history by newest first
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortDateNewest;

  /// Sort download history by oldest first
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get sortDateOldest;

  /// Sort download history alphabetically by title ascending
  ///
  /// In en, this message translates to:
  /// **'Title (A-Z)'**
  String get sortTitleAZ;

  /// Sort download history alphabetically by title descending
  ///
  /// In en, this message translates to:
  /// **'Title (Z-A)'**
  String get sortTitleZA;

  /// Sort download history alphabetically by author
  ///
  /// In en, this message translates to:
  /// **'Author (A-Z)'**
  String get sortAuthorAZ;

  /// Sort download history by largest file size
  ///
  /// In en, this message translates to:
  /// **'Size (largest)'**
  String get sortSizeLargest;

  /// Sort download history by smallest file size
  ///
  /// In en, this message translates to:
  /// **'Size (smallest)'**
  String get sortSizeSmallest;

  /// Metadata field label for a book's language on book cards
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get bookLanguageLabel;

  /// Search provider status badge when browser/captcha verification is required
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get providerStatusChallenge;

  /// Subtitle for Haodoo search provider toggle
  ///
  /// In en, this message translates to:
  /// **'Free Traditional Chinese classics & wuxia (no login, direct EPUB)'**
  String get providerHaodooSubtitle;

  /// Subtitle for KGbook search provider toggle
  ///
  /// In en, this message translates to:
  /// **'Modern Simplified Chinese books (no login, direct EPUB/PDF)'**
  String get providerKgbookSubtitle;

  /// Status and button label when waiting in slow-download queue countdown
  ///
  /// In en, this message translates to:
  /// **'Queueing ({seconds}s)...'**
  String downloadWaitingQueueSeconds(int seconds);

  /// Button to move Anna's Archive waitlist countdown back into background
  ///
  /// In en, this message translates to:
  /// **'Wait in Background'**
  String get waitInBackground;

  /// Banner shown above WebView once CAPTCHA passes and countdown is known
  ///
  /// In en, this message translates to:
  /// **'Verified · Queueing (~{seconds}s left). You can wait in background.'**
  String waitInBackgroundBanner(int seconds);

  /// Banner shown above WebView once waitlist page is detected without explicit seconds
  ///
  /// In en, this message translates to:
  /// **'Verified · Waiting for download link. You can wait in background.'**
  String get waitInBackgroundBannerUnknown;

  /// Snackbar shown after handing a slow-download waitlist back to background
  ///
  /// In en, this message translates to:
  /// **'Continuing waitlist in background'**
  String get backgroundWaitResumed;

  /// Queue countdown shown while download link is being prepared
  ///
  /// In en, this message translates to:
  /// **'Waiting {seconds}s — you can keep browsing'**
  String downloadQueueWaiting(int seconds);

  /// Continue the same download queue WebView session in the background
  ///
  /// In en, this message translates to:
  /// **'Wait in background'**
  String get downloadWaitInBackground;

  /// Bottom navigation label for the rankings and categories tab
  ///
  /// In en, this message translates to:
  /// **'Rankings'**
  String get navRankings;

  /// Action button to toggle editing mode
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// Top-right button in Settings to open the mirror test and node page
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get mirrorTestButton;

  /// Title of the mirror testing and node management page
  ///
  /// In en, this message translates to:
  /// **'Mirror Test & Nodes'**
  String get mirrorTestTitle;

  /// Status label when a search source is turned off
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get sourceDisabledLabel;

  /// Short status badge when a source has at least one locally reachable mirror
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get mirrorStatusReady;

  /// Short status badge when mirrors are listed online without a local probe result
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get mirrorStatusOnline;

  /// Short status badge when mirror availability has not been probed yet
  ///
  /// In en, this message translates to:
  /// **'Untested'**
  String get mirrorStatusUntested;

  /// Short status badge while local mirror speed testing is in progress
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get mirrorStatusProbing;

  /// Short status badge when no mirrors are currently reachable
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get mirrorStatusRestricted;

  /// Summary of locally reachable mirrors and best latency
  ///
  /// In en, this message translates to:
  /// **'{reachable}/{total} reachable · {latency}ms'**
  String mirrorSummaryReachable(int reachable, int total, int latency);

  /// Summary of locally reachable mirrors without latency measurement
  ///
  /// In en, this message translates to:
  /// **'{reachable}/{total} reachable'**
  String mirrorSummaryReachableNoLatency(int reachable, int total);

  /// Summary when enabled mirrors currently require anti-bot verification
  ///
  /// In en, this message translates to:
  /// **'{count}/{total} mirrors need verification'**
  String mirrorSummaryChallenge(int count, int total);

  /// Summary of active catalog mirrors before local speed testing
  ///
  /// In en, this message translates to:
  /// **'{count}/{total} mirrors listed'**
  String mirrorSummaryOnline(int count, int total);

  /// Summary for a direct non-mirror source that passed local probing
  ///
  /// In en, this message translates to:
  /// **'Direct · {host} · {latency}ms'**
  String directSiteReachable(String host, int latency);

  /// Summary for a direct non-mirror source before local probing
  ///
  /// In en, this message translates to:
  /// **'Direct · {host}'**
  String directSiteUntested(String host);

  /// Summary for a direct non-mirror source that failed local probing
  ///
  /// In en, this message translates to:
  /// **'Direct · {host} unreachable'**
  String directSiteUnreachable(String host);

  /// Section header for direct Chinese ebook sites on the mirror test page
  ///
  /// In en, this message translates to:
  /// **'Direct Chinese Sources'**
  String get directSourcesSection;

  /// Header for the search filter card
  ///
  /// In en, this message translates to:
  /// **'Search Filters'**
  String get searchFiltersTitle;

  /// Settings section header covering account, storage, and download behavior
  ///
  /// In en, this message translates to:
  /// **'Account & Downloads'**
  String get accountAndDownloadsSection;

  /// Heading above a book's description on the detail page
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionHeading;

  /// Collapsible Play Books style section heading above the book description
  ///
  /// In en, this message translates to:
  /// **'About this ebook'**
  String get aboutThisEbook;

  /// Primary action button to run a local connectivity and speed test on all sources
  ///
  /// In en, this message translates to:
  /// **'Run Speed Test'**
  String get runSpeedTest;

  /// Tab showing merged results from all search sources
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allSourcesTab;

  /// Button to open search filter sheet
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filtersButtonLabel;

  /// Filter button with active filter count
  ///
  /// In en, this message translates to:
  /// **'Filters ({count})'**
  String filtersActiveCount(int count);

  /// Empty state prompt on search page
  ///
  /// In en, this message translates to:
  /// **'Enter a title, author, or keyword to search'**
  String get searchPromptEmpty;

  /// Empty state when selected source tab has no results
  ///
  /// In en, this message translates to:
  /// **'No results from {source}'**
  String noResultsInSource(String source);

  /// Button to switch result filter back to all sources
  ///
  /// In en, this message translates to:
  /// **'Show all results'**
  String get showAllResults;

  /// Settings category for downloads, storage, and external readers
  ///
  /// In en, this message translates to:
  /// **'Downloads & Reader'**
  String get settingsDownloadsAndReader;

  /// Settings category for theme, language, and E-Ink options
  ///
  /// In en, this message translates to:
  /// **'Appearance & E-Ink'**
  String get settingsDisplayAndEink;

  /// Settings category for app version, about page, and diagnostic logs
  ///
  /// In en, this message translates to:
  /// **'About & Diagnostics'**
  String get settingsAboutAndLogs;

  /// Top-right button in settings opening the mirror nodes page
  ///
  /// In en, this message translates to:
  /// **'Nodes'**
  String get mirrorNodesButton;

  /// Tooltip for testing a single search source
  ///
  /// In en, this message translates to:
  /// **'Test {source}'**
  String probeSingleSourceTooltip(String source);

  /// Compact guest account text inside the Z-Library settings card
  ///
  /// In en, this message translates to:
  /// **'Guest · Tap to sign in'**
  String get zlibGuestCompact;

  /// Compact daily quota text inside the Z-Library settings card
  ///
  /// In en, this message translates to:
  /// **'Remaining {remaining}/{limit}'**
  String zlibQuotaCompact(int remaining, int limit);

  /// Compact exhausted quota label inside the Z-Library settings card
  ///
  /// In en, this message translates to:
  /// **'Limit reached'**
  String get zlibQuotaExhaustedCompact;

  /// Compact premium quota label inside the Z-Library settings card
  ///
  /// In en, this message translates to:
  /// **'Premium · {remaining}/{limit}'**
  String zlibPremiumCompact(int remaining, int limit);

  /// Compact signed-in label before quota loads
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get zlibSignedInCompact;

  /// Short label while probing a source
  ///
  /// In en, this message translates to:
  /// **'Testing...'**
  String get probingShort;

  /// Compact node count shown in source settings card
  ///
  /// In en, this message translates to:
  /// **'{reachable}/{total} nodes'**
  String sourceNodesAvailable(int reachable, int total);

  /// Section title for WeRead rankings
  ///
  /// In en, this message translates to:
  /// **'WeRead'**
  String get platformWeRead;

  /// Section title for Douban Book rankings
  ///
  /// In en, this message translates to:
  /// **'Douban'**
  String get platformDouban;

  /// Section title for Fanqie Novel rankings
  ///
  /// In en, this message translates to:
  /// **'Fanqie'**
  String get platformFanqie;

  /// Action button label in book details AppBar to copy the book URL
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// Short badge on search results whose downloads are hosted on external cloud drives
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get cloudDriveBadge;

  /// Primary detail page button for Yabook entries that require browser login for cloud drive links
  ///
  /// In en, this message translates to:
  /// **'Open on Yabook'**
  String get openYabookWebDownload;

  /// Placeholder text shown on the book cover box when no cover image is available
  ///
  /// In en, this message translates to:
  /// **'No cover'**
  String get noCoverLabel;

  /// Label for file format in the book details metadata card
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get metaFormatLabel;

  /// Label for file size in the book details metadata card
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get metaSizeLabel;

  /// Label for publication year in the book details metadata card
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get metaYearLabel;

  /// Could not clear credentials. Please retry signing out.
  ///
  /// In en, this message translates to:
  /// **'Could not clear credentials. Please retry signing out.'**
  String get signOutFailed;

  /// Book deleted, but the history file could not be updated.
  ///
  /// In en, this message translates to:
  /// **'Book deleted, but the history file could not be updated.'**
  String get historySyncFailed;

  /// Could not delete the book. Check storage permissions.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the book. Check storage permissions.'**
  String get libraryDeleteFailed;

  /// Proxy settings could not be restored. The proxy is disabled. Re-enter your settings and save again.
  ///
  /// In en, this message translates to:
  /// **'Proxy settings could not be restored. The proxy is disabled. Re-enter your settings and save again.'**
  String get proxyRecoveryFailed;

  /// Wi-Fi transfer
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi transfer'**
  String get wifiTransfer;

  /// Unable to start Wi-Fi transfer
  ///
  /// In en, this message translates to:
  /// **'Unable to start Wi-Fi transfer'**
  String get wifiTransferError;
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
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
