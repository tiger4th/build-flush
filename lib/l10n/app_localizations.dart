import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'BuildFlush'**
  String get appTitle;

  /// No description provided for @appBadge.
  ///
  /// In en, this message translates to:
  /// **'macOS Developer Cleaner'**
  String get appBadge;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Safely inspect and clean Xcode, iOS Simulator, CocoaPods, Gradle, and Flutter developer caches'**
  String get appTagline;

  /// No description provided for @trashModeBadge.
  ///
  /// In en, this message translates to:
  /// **'Trash Mode'**
  String get trashModeBadge;

  /// No description provided for @settingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTooltip;

  /// No description provided for @rescanTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rescan (⌘R)'**
  String get rescanTooltip;

  /// No description provided for @rescanLabel.
  ///
  /// In en, this message translates to:
  /// **'Rescan'**
  String get rescanLabel;

  /// No description provided for @scanningLabel.
  ///
  /// In en, this message translates to:
  /// **'Scanning...'**
  String get scanningLabel;

  /// No description provided for @storageTitle.
  ///
  /// In en, this message translates to:
  /// **'Mac Storage (Macintosh HD)'**
  String get storageTitle;

  /// No description provided for @storageSummary.
  ///
  /// In en, this message translates to:
  /// **'Available: {available} / Total: {total} ({usedPercent}% used)'**
  String storageSummary(String available, String total, String usedPercent);

  /// No description provided for @storageLoading.
  ///
  /// In en, this message translates to:
  /// **'Fetching storage info...'**
  String get storageLoading;

  /// No description provided for @storageTooltipOtherUsed.
  ///
  /// In en, this message translates to:
  /// **'Other used space: {size}'**
  String storageTooltipOtherUsed(String size);

  /// No description provided for @storageTooltipUnselectedCache.
  ///
  /// In en, this message translates to:
  /// **'Developer caches (unselected): {size}'**
  String storageTooltipUnselectedCache(String size);

  /// No description provided for @storageTooltipSelectedCache.
  ///
  /// In en, this message translates to:
  /// **'Selected caches to clean: {size}'**
  String storageTooltipSelectedCache(String size);

  /// No description provided for @legendOtherUsed.
  ///
  /// In en, this message translates to:
  /// **'Other used: {size}'**
  String legendOtherUsed(String size);

  /// No description provided for @legendOtherUsedUnknown.
  ///
  /// In en, this message translates to:
  /// **'Other used: --'**
  String get legendOtherUsedUnknown;

  /// No description provided for @legendDetectedCacheWithPct.
  ///
  /// In en, this message translates to:
  /// **'Detected caches: {size} ({totalPct}% of total / {usedPct}% of used)'**
  String legendDetectedCacheWithPct(
    String size,
    String totalPct,
    String usedPct,
  );

  /// No description provided for @legendDetectedCache.
  ///
  /// In en, this message translates to:
  /// **'Detected caches: {size}'**
  String legendDetectedCache(String size);

  /// No description provided for @legendSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected: {size}'**
  String legendSelected(String size);

  /// No description provided for @legendAvailable.
  ///
  /// In en, this message translates to:
  /// **'Free: {size}'**
  String legendAvailable(String size);

  /// No description provided for @toolbarTitleAll.
  ///
  /// In en, this message translates to:
  /// **'Cleanup Targets ({count})'**
  String toolbarTitleAll(int count);

  /// No description provided for @toolbarTitleFiltered.
  ///
  /// In en, this message translates to:
  /// **'Cleanup Targets ({visible} / {total})'**
  String toolbarTitleFiltered(int visible, int total);

  /// No description provided for @selectRecommended.
  ///
  /// In en, this message translates to:
  /// **'Select Recommended'**
  String get selectRecommended;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect All'**
  String get deselectAll;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search name or path...'**
  String get searchHint;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get filterRecommended;

  /// No description provided for @filterRebuild.
  ///
  /// In en, this message translates to:
  /// **'Rebuild'**
  String get filterRebuild;

  /// No description provided for @filterRedownload.
  ///
  /// In en, this message translates to:
  /// **'Redownload'**
  String get filterRedownload;

  /// No description provided for @filterCaution.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get filterCaution;

  /// No description provided for @hideZeroSize.
  ///
  /// In en, this message translates to:
  /// **'Hide 0 MB'**
  String get hideZeroSize;

  /// No description provided for @sortImpactOrder.
  ///
  /// In en, this message translates to:
  /// **'By Impact'**
  String get sortImpactOrder;

  /// No description provided for @sortSizeDesc.
  ///
  /// In en, this message translates to:
  /// **'By Size'**
  String get sortSizeDesc;

  /// No description provided for @sortEcosystemOrder.
  ///
  /// In en, this message translates to:
  /// **'By Ecosystem'**
  String get sortEcosystemOrder;

  /// No description provided for @ecosystemXcode.
  ///
  /// In en, this message translates to:
  /// **'Xcode'**
  String get ecosystemXcode;

  /// No description provided for @ecosystemAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android'**
  String get ecosystemAndroid;

  /// No description provided for @ecosystemFlutter.
  ///
  /// In en, this message translates to:
  /// **'Flutter'**
  String get ecosystemFlutter;

  /// No description provided for @ecosystemCliTools.
  ///
  /// In en, this message translates to:
  /// **'CLI'**
  String get ecosystemCliTools;

  /// No description provided for @filterAllEcosystems.
  ///
  /// In en, this message translates to:
  /// **'All Ecosystems'**
  String get filterAllEcosystems;

  /// No description provided for @emptyFilterResult.
  ///
  /// In en, this message translates to:
  /// **'No items match the current filters'**
  String get emptyFilterResult;

  /// No description provided for @resetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset Filters'**
  String get resetFilters;

  /// No description provided for @changeFolderButton.
  ///
  /// In en, this message translates to:
  /// **'Change Folder'**
  String get changeFolderButton;

  /// No description provided for @manageFoldersButton.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get manageFoldersButton;

  /// No description provided for @projectsFolderNotSetHint.
  ///
  /// In en, this message translates to:
  /// **'Not configured (add folders in Settings)'**
  String get projectsFolderNotSetHint;

  /// No description provided for @projectsFolderMultipleHint.
  ///
  /// In en, this message translates to:
  /// **'{firstPattern} (+{extraCount, plural, =1{1 more folder} other{{extraCount} more folders}})'**
  String projectsFolderMultipleHint(String firstPattern, int extraCount);

  /// No description provided for @pickProjectsFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Select parent folder containing Flutter projects'**
  String get pickProjectsFolderTitle;

  /// No description provided for @openInFinderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reveal in Finder'**
  String get openInFinderTooltip;

  /// No description provided for @breakdownLabel.
  ///
  /// In en, this message translates to:
  /// **'Details ({active}/{total})'**
  String breakdownLabel(int active, int total);

  /// No description provided for @calculatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Scanning...'**
  String get calculatingLabel;

  /// No description provided for @deletingLabel.
  ///
  /// In en, this message translates to:
  /// **'Cleaning...'**
  String get deletingLabel;

  /// No description provided for @deleteButton.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get deleteButton;

  /// No description provided for @runningToolBadge.
  ///
  /// In en, this message translates to:
  /// **'{tool} Running'**
  String runningToolBadge(String tool);

  /// No description provided for @toolXcode.
  ///
  /// In en, this message translates to:
  /// **'Xcode'**
  String get toolXcode;

  /// No description provided for @toolAndroidStudio.
  ///
  /// In en, this message translates to:
  /// **'Android Studio'**
  String get toolAndroidStudio;

  /// No description provided for @toolGradleDaemon.
  ///
  /// In en, this message translates to:
  /// **'Gradle Daemon'**
  String get toolGradleDaemon;

  /// No description provided for @toolAndroidEmulator.
  ///
  /// In en, this message translates to:
  /// **'Android Emulator'**
  String get toolAndroidEmulator;

  /// No description provided for @impactRecommendedLabel.
  ///
  /// In en, this message translates to:
  /// **'Recommended · Safe'**
  String get impactRecommendedLabel;

  /// No description provided for @impactRecommendedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Old unused files and installer caches. Deleting them will not trigger regeneration during your active work.'**
  String get impactRecommendedTooltip;

  /// No description provided for @impactRebuildLabel.
  ///
  /// In en, this message translates to:
  /// **'Rebuilt on next build'**
  String get impactRebuildLabel;

  /// No description provided for @impactRebuildTooltip.
  ///
  /// In en, this message translates to:
  /// **'Removes leftovers from inactive projects; active projects will take longer on their next build.'**
  String get impactRebuildTooltip;

  /// No description provided for @impactRedownloadLabel.
  ///
  /// In en, this message translates to:
  /// **'Re-downloaded later'**
  String get impactRedownloadLabel;

  /// No description provided for @impactRedownloadTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clears old package versions; packages used by active projects will be re-downloaded on the next install or build.'**
  String get impactRedownloadTooltip;

  /// No description provided for @impactCautionLabel.
  ///
  /// In en, this message translates to:
  /// **'Review required'**
  String get impactCautionLabel;

  /// No description provided for @impactCautionTooltip.
  ///
  /// In en, this message translates to:
  /// **'May remove release archives or reset simulator data. Verify nothing important is needed before running.'**
  String get impactCautionTooltip;

  /// No description provided for @footerSelectedPrefix.
  ///
  /// In en, this message translates to:
  /// **'Selected ({count}): '**
  String footerSelectedPrefix(int count);

  /// No description provided for @footerReclaimable.
  ///
  /// In en, this message translates to:
  /// **'{size} reclaimable'**
  String footerReclaimable(String size);

  /// No description provided for @cancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelButton;

  /// No description provided for @cancelingButton.
  ///
  /// In en, this message translates to:
  /// **'Canceling...'**
  String get cancelingButton;

  /// No description provided for @stopButton.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopButton;

  /// No description provided for @stoppingButton.
  ///
  /// In en, this message translates to:
  /// **'Stopping...'**
  String get stoppingButton;

  /// No description provided for @batchProgress.
  ///
  /// In en, this message translates to:
  /// **'Cleaning ({processed} / {total})...'**
  String batchProgress(int processed, int total);

  /// No description provided for @batchCleanButton.
  ///
  /// In en, this message translates to:
  /// **'🚀 Clean Selected Items'**
  String get batchCleanButton;

  /// No description provided for @bannerSuccess.
  ///
  /// In en, this message translates to:
  /// **'Cleanup completed (~{size} freed)'**
  String bannerSuccess(String size);

  /// No description provided for @bannerPartialWarning.
  ///
  /// In en, this message translates to:
  /// **'Cleanup finished with errors ({success} succeeded / {failure} failed · ~{size} freed)'**
  String bannerPartialWarning(int success, int failure, String size);

  /// No description provided for @bannerFailureWithFreed.
  ///
  /// In en, this message translates to:
  /// **'Cleanup failed ({failure} failed · ~{size} freed)'**
  String bannerFailureWithFreed(int failure, String size);

  /// No description provided for @bannerFailure.
  ///
  /// In en, this message translates to:
  /// **'Cleanup failed ({failure} error(s) — check items for details)'**
  String bannerFailure(int failure);

  /// No description provided for @bannerCanceled.
  ///
  /// In en, this message translates to:
  /// **'Cleanup canceled ({completed} done / {remaining} remaining · ~{size} freed)'**
  String bannerCanceled(int completed, int remaining, String size);

  /// No description provided for @itemCleaningStatus.
  ///
  /// In en, this message translates to:
  /// **'Cleaning...'**
  String get itemCleaningStatus;

  /// No description provided for @itemCanceledStatus.
  ///
  /// In en, this message translates to:
  /// **'Canceled by user'**
  String get itemCanceledStatus;

  /// No description provided for @confirmSingleTitle.
  ///
  /// In en, this message translates to:
  /// **'Clean \"{title}\"?'**
  String confirmSingleTitle(String title);

  /// No description provided for @confirmBatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Clean {count} selected items?'**
  String confirmBatchTitle(int count);

  /// No description provided for @confirmBatchMessage.
  ///
  /// In en, this message translates to:
  /// **'The following commands and {action} operations will run (~{size} reclaimable):'**
  String confirmBatchMessage(String action, String size);

  /// No description provided for @confirmActionTrash.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash'**
  String get confirmActionTrash;

  /// No description provided for @confirmActionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get confirmActionDelete;

  /// No description provided for @confirmActionRunCleanup.
  ///
  /// In en, this message translates to:
  /// **'Run Cleanup'**
  String get confirmActionRunCleanup;

  /// No description provided for @confirmActionTrashNoun.
  ///
  /// In en, this message translates to:
  /// **'move-to-Trash'**
  String get confirmActionTrashNoun;

  /// No description provided for @confirmActionDeleteNoun.
  ///
  /// In en, this message translates to:
  /// **'deletion'**
  String get confirmActionDeleteNoun;

  /// No description provided for @confirmBatchTrashButton.
  ///
  /// In en, this message translates to:
  /// **'Move Selected to Trash'**
  String get confirmBatchTrashButton;

  /// No description provided for @confirmBatchDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'Run Batch Cleanup'**
  String get confirmBatchDeleteButton;

  /// No description provided for @confirmRunningToolsWarning.
  ///
  /// In en, this message translates to:
  /// **'Running developer tools detected: {tools} — this may interrupt builds or cause file lock errors.'**
  String confirmRunningToolsWarning(String tools);

  /// No description provided for @confirmTrashCliNote.
  ///
  /// In en, this message translates to:
  /// **'Note: Items cleaned via CLI commands are deleted directly and not moved to Trash.'**
  String get confirmTrashCliNote;

  /// No description provided for @fallbackRmComment.
  ///
  /// In en, this message translates to:
  /// **'# Fallback if command fails: {command}'**
  String fallbackRmComment(String command);

  /// No description provided for @confirmActionVerbTrash.
  ///
  /// In en, this message translates to:
  /// **'move to Trash'**
  String get confirmActionVerbTrash;

  /// No description provided for @confirmActionVerbDelete.
  ///
  /// In en, this message translates to:
  /// **'delete'**
  String get confirmActionVerbDelete;

  /// No description provided for @confirmDetailSimulators.
  ///
  /// In en, this message translates to:
  /// **'All iOS Simulator data will be reset to factory state (estimated savings: {size}):'**
  String confirmDetailSimulators(String size);

  /// No description provided for @confirmDetailVersioned.
  ///
  /// In en, this message translates to:
  /// **'The latest {keepCount} version(s) will be kept and the following {count} older item(s) will be processed ({action}, estimated savings: {size}):'**
  String confirmDetailVersioned(
    int keepCount,
    int count,
    String action,
    String size,
  );

  /// No description provided for @confirmDetailRuntimes.
  ///
  /// In en, this message translates to:
  /// **'The latest {keepCount} runtime(s) per platform and bundled runtimes are protected. The following {count} older runtime(s) will be deleted (estimated savings: {size}):'**
  String confirmDetailRuntimes(int keepCount, int count, String size);

  /// No description provided for @confirmDetailSystemImages.
  ///
  /// In en, this message translates to:
  /// **'System images used by existing AVDs are protected. The following {count} unused image(s) will be processed ({action}, estimated savings: {size}):'**
  String confirmDetailSystemImages(int count, String action, String size);

  /// No description provided for @confirmDetailAvdCache.
  ///
  /// In en, this message translates to:
  /// **'AVD instances and app data are protected. Only the following {count} snapshot/cache item(s) will be processed ({action}, estimated savings: {size}):'**
  String confirmDetailAvdCache(int count, String action, String size);

  /// No description provided for @confirmDetailBuildDirs.
  ///
  /// In en, this message translates to:
  /// **'The following {count} build/ directorie(s) will be processed ({action}, estimated savings: {size}):'**
  String confirmDetailBuildDirs(int count, String action, String size);

  /// No description provided for @confirmDetailDartToolBuild.
  ///
  /// In en, this message translates to:
  /// **'package_config.json is protected. The following {count} .dart_tool/build/ directorie(s) will be processed ({action}, estimated savings: {size}):'**
  String confirmDetailDartToolBuild(int count, String action, String size);

  /// No description provided for @confirmDetailAndroidGradleDirs.
  ///
  /// In en, this message translates to:
  /// **'The following {count} android/.gradle/ directorie(s) will be processed ({action}, estimated savings: {size}):'**
  String confirmDetailAndroidGradleDirs(int count, String action, String size);

  /// No description provided for @confirmDetailPodsDirs.
  ///
  /// In en, this message translates to:
  /// **'The following {count} Pods/ directorie(s) will be processed ({action}; restored on next pod install, estimated savings: {size}):'**
  String confirmDetailPodsDirs(int count, String action, String size);

  /// No description provided for @confirmDetailUnavailableSims.
  ///
  /// In en, this message translates to:
  /// **'Unavailable simulators and old dyld shared caches will be processed ({action}, estimated savings: {size}):'**
  String confirmDetailUnavailableSims(String action, String size);

  /// No description provided for @confirmDetailUnavailableSimsTrash.
  ///
  /// In en, this message translates to:
  /// **'Unavailable simulators will be deleted directly and old dyld shared caches will be moved to Trash (estimated savings: {size}):'**
  String confirmDetailUnavailableSimsTrash(String size);

  /// No description provided for @confirmDetailGeneric.
  ///
  /// In en, this message translates to:
  /// **'Estimated savings: {size}\nRequired files will be regenerated automatically on the next build or run.'**
  String confirmDetailGeneric(String size);

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsMoveToTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash (~/.Trash)'**
  String get settingsMoveToTrashTitle;

  /// No description provided for @settingsMoveToTrashSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Move files and folders to Trash instead of deleting permanently (CLI commands still delete directly)'**
  String get settingsMoveToTrashSubtitle;

  /// No description provided for @settingsKeepLatestTitle.
  ///
  /// In en, this message translates to:
  /// **'Versions to Keep'**
  String get settingsKeepLatestTitle;

  /// No description provided for @settingsKeepLatestSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Number of latest versions to protect for DeviceSupport, Gradle, FVM, Archives, etc.'**
  String get settingsKeepLatestSubtitle;

  /// No description provided for @settingsKeepLatestItem.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 version} other{{count} versions}}'**
  String settingsKeepLatestItem(int count);

  /// No description provided for @settingsProjectsRootTitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter Project Folders'**
  String get settingsProjectsRootTitle;

  /// No description provided for @settingsProjectsRootSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add one or more parent folders containing Flutter projects (auto-detects common dev folders by default)'**
  String get settingsProjectsRootSubtitle;

  /// No description provided for @settingsAddFolderButton.
  ///
  /// In en, this message translates to:
  /// **'Add Folder'**
  String get settingsAddFolderButton;

  /// No description provided for @settingsAutoDetectFoldersButton.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect'**
  String get settingsAutoDetectFoldersButton;

  /// No description provided for @settingsProjectsRootEmpty.
  ///
  /// In en, this message translates to:
  /// **'No folders configured. Add a folder to scan project caches.'**
  String get settingsProjectsRootEmpty;

  /// No description provided for @settingsRemoveFolderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove folder'**
  String get settingsRemoveFolderTooltip;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsThemeTitle;

  /// No description provided for @settingsThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Light, Dark, or follow macOS system appearance'**
  String get settingsThemeSubtitle;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the display language for BuildFlush'**
  String get settingsLanguageSubtitle;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageJapanese.
  ///
  /// In en, this message translates to:
  /// **'日本語'**
  String get settingsLanguageJapanese;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// No description provided for @changeButton.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeButton;

  /// No description provided for @saveButton.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveButton;

  /// No description provided for @catIosDeviceSupportTitle.
  ///
  /// In en, this message translates to:
  /// **'iOS DeviceSupport (Old Symbol Data)'**
  String get catIosDeviceSupportTitle;

  /// No description provided for @catIosDeviceSupportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Symbol caches for connected iOS devices (latest version protected automatically)'**
  String get catIosDeviceSupportSubtitle;

  /// No description provided for @catIosUnavailableSimsTitle.
  ///
  /// In en, this message translates to:
  /// **'Unavailable iOS Simulators & Old dyld Caches'**
  String get catIosUnavailableSimsTitle;

  /// No description provided for @catIosUnavailableSimsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove unavailable simulators and old dyld shared caches (latest OS protected)'**
  String get catIosUnavailableSimsSubtitle;

  /// No description provided for @catGradleWrapperDistsTitle.
  ///
  /// In en, this message translates to:
  /// **'Gradle Wrapper (Old Gradle Distributions)'**
  String get catGradleWrapperDistsTitle;

  /// No description provided for @catGradleWrapperDistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Previously downloaded Gradle distributions (latest version protected automatically)'**
  String get catGradleWrapperDistsSubtitle;

  /// No description provided for @catGradleDaemonLogsTitle.
  ///
  /// In en, this message translates to:
  /// **'Gradle Daemon Logs (Old Versions)'**
  String get catGradleDaemonLogsTitle;

  /// No description provided for @catGradleDaemonLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Historical Gradle daemon execution logs (latest version protected automatically)'**
  String get catGradleDaemonLogsSubtitle;

  /// No description provided for @catAndroidStudioCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Android Studio Old Caches & Logs'**
  String get catAndroidStudioCacheTitle;

  /// No description provided for @catAndroidStudioCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Caches and logs from previous Android Studio versions (latest version protected)'**
  String get catAndroidStudioCacheSubtitle;

  /// No description provided for @catXcodeDocCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Xcode DocumentationCache'**
  String get catXcodeDocCacheTitle;

  /// No description provided for @catXcodeDocCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Offline Xcode documentation caches (latest version protected automatically)'**
  String get catXcodeDocCacheSubtitle;

  /// No description provided for @catXcodeLogsTitle.
  ///
  /// In en, this message translates to:
  /// **'Xcode / CoreSimulator Logs'**
  String get catXcodeLogsTitle;

  /// No description provided for @catXcodeLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Device crash logs and simulator diagnostic logs'**
  String get catXcodeLogsSubtitle;

  /// No description provided for @catHomebrewCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Homebrew Cache'**
  String get catHomebrewCacheTitle;

  /// No description provided for @catHomebrewCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Downloaded bottle and archive caches from brew install / upgrade'**
  String get catHomebrewCacheSubtitle;

  /// No description provided for @catXcodeDerivedDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Xcode DerivedData'**
  String get catXcodeDerivedDataTitle;

  /// No description provided for @catXcodeDerivedDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Xcode intermediate build artifacts and index caches'**
  String get catXcodeDerivedDataSubtitle;

  /// No description provided for @catXcodePreviewsTitle.
  ///
  /// In en, this message translates to:
  /// **'Xcode Previews (SwiftUI Preview Cache)'**
  String get catXcodePreviewsTitle;

  /// No description provided for @catXcodePreviewsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Dedicated simulator and cache data for SwiftUI Previews'**
  String get catXcodePreviewsSubtitle;

  /// No description provided for @catAndroidBuildCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Android Build Cache'**
  String get catAndroidBuildCacheTitle;

  /// No description provided for @catAndroidBuildCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Build caches under ~/.android (keystores and AVDs are excluded)'**
  String get catAndroidBuildCacheSubtitle;

  /// No description provided for @catFlutterDartToolBuildTitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter Project .dart_tool/build/'**
  String get catFlutterDartToolBuildTitle;

  /// No description provided for @catFlutterDartToolBuildSubtitle.
  ///
  /// In en, this message translates to:
  /// **'build_runner caches under the selected folder (package_config.json protected)'**
  String get catFlutterDartToolBuildSubtitle;

  /// No description provided for @catFlutterAndroidGradleDirsTitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter Project android/.gradle/'**
  String get catFlutterAndroidGradleDirsTitle;

  /// No description provided for @catFlutterAndroidGradleDirsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Per-project Android Gradle caches under the selected folder'**
  String get catFlutterAndroidGradleDirsSubtitle;

  /// No description provided for @catCocoapodsTitle.
  ///
  /// In en, this message translates to:
  /// **'CocoaPods Cache'**
  String get catCocoapodsTitle;

  /// No description provided for @catCocoapodsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pod specs and downloaded library caches'**
  String get catCocoapodsSubtitle;

  /// No description provided for @catCocoapodsReposTitle.
  ///
  /// In en, this message translates to:
  /// **'CocoaPods Spec Repo Cache'**
  String get catCocoapodsReposTitle;

  /// No description provided for @catCocoapodsReposSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local spec repository caches under ~/.cocoapods/repos'**
  String get catCocoapodsReposSubtitle;

  /// No description provided for @catSwiftPmTitle.
  ///
  /// In en, this message translates to:
  /// **'Swift Package Manager (SPM) Cache'**
  String get catSwiftPmTitle;

  /// No description provided for @catSwiftPmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Swift package repository and build caches'**
  String get catSwiftPmSubtitle;

  /// No description provided for @catGradleTitle.
  ///
  /// In en, this message translates to:
  /// **'Android Gradle Cache'**
  String get catGradleTitle;

  /// No description provided for @catGradleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Accumulated Gradle dependency and build caches'**
  String get catGradleSubtitle;

  /// No description provided for @catPubCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Dart / Flutter Package Cache'**
  String get catPubCacheTitle;

  /// No description provided for @catPubCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local cache of packages fetched from pub.dev'**
  String get catPubCacheSubtitle;

  /// No description provided for @catNodePackageCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'npm / Yarn / pnpm Cache'**
  String get catNodePackageCacheTitle;

  /// No description provided for @catNodePackageCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Caches for Node.js package managers (npm, Yarn, pnpm)'**
  String get catNodePackageCacheSubtitle;

  /// No description provided for @catFlutterBuildDirsTitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter Project build/ Directories'**
  String get catFlutterBuildDirsTitle;

  /// No description provided for @catFlutterBuildDirsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find and clean build/ directories across Flutter projects under the selected folder'**
  String get catFlutterBuildDirsSubtitle;

  /// No description provided for @catFlutterPodsDirsTitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter Project ios/Pods & macos/Pods'**
  String get catFlutterPodsDirsTitle;

  /// No description provided for @catFlutterPodsDirsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find and clean Pods/ directories (restored on next pod install)'**
  String get catFlutterPodsDirsSubtitle;

  /// No description provided for @catFvmVersionsTitle.
  ///
  /// In en, this message translates to:
  /// **'FVM (Old Flutter SDK Versions)'**
  String get catFvmVersionsTitle;

  /// No description provided for @catFvmVersionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Older SDK versions in ~/fvm/versions (latest, default, and channel names protected)'**
  String get catFvmVersionsSubtitle;

  /// No description provided for @catXcodeArchivesTitle.
  ///
  /// In en, this message translates to:
  /// **'Xcode Archives (Past Build Archives)'**
  String get catXcodeArchivesTitle;

  /// No description provided for @catXcodeArchivesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Past .xcarchive bundles (latest archive protected automatically)'**
  String get catXcodeArchivesSubtitle;

  /// No description provided for @catIosSimulatorRuntimesTitle.
  ///
  /// In en, this message translates to:
  /// **'iOS Simulator Runtimes (Old OS Images)'**
  String get catIosSimulatorRuntimesTitle;

  /// No description provided for @catIosSimulatorRuntimesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Old simulator OS runtimes (latest per platform and bundled runtimes protected)'**
  String get catIosSimulatorRuntimesSubtitle;

  /// No description provided for @catIosSimulatorsTitle.
  ///
  /// In en, this message translates to:
  /// **'iOS Simulator Caches & Data'**
  String get catIosSimulatorsTitle;

  /// No description provided for @catIosSimulatorsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reset all simulators to factory state (xcrun simctl erase all)'**
  String get catIosSimulatorsSubtitle;

  /// No description provided for @catAndroidSdkNdkTitle.
  ///
  /// In en, this message translates to:
  /// **'Android SDK Old NDK Versions'**
  String get catAndroidSdkNdkTitle;

  /// No description provided for @catAndroidSdkNdkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Older NDK versions (latest protected; some projects may re-download)'**
  String get catAndroidSdkNdkSubtitle;

  /// No description provided for @catAndroidSdkSystemImagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Android SDK Unused System Images'**
  String get catAndroidSdkSystemImagesTitle;

  /// No description provided for @catAndroidSdkSystemImagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only system images not referenced by any AVD (used images protected)'**
  String get catAndroidSdkSystemImagesSubtitle;

  /// No description provided for @catAndroidAvdCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Android Emulator (AVD) Snapshots & Cache'**
  String get catAndroidAvdCacheTitle;

  /// No description provided for @catAndroidAvdCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only snapshots and cache.img* inside AVDs (emulators and app data protected)'**
  String get catAndroidAvdCacheSubtitle;

  /// No description provided for @statusDirNotFound.
  ///
  /// In en, this message translates to:
  /// **'Directory not found'**
  String get statusDirNotFound;

  /// No description provided for @statusClean.
  ///
  /// In en, this message translates to:
  /// **'Already clean'**
  String get statusClean;

  /// No description provided for @statusSelectedFolderNotFound.
  ///
  /// In en, this message translates to:
  /// **'Selected folder does not exist'**
  String get statusSelectedFolderNotFound;

  /// No description provided for @statusProjectsFolderNotSet.
  ///
  /// In en, this message translates to:
  /// **'No project folders configured (add folders in Settings to scan)'**
  String get statusProjectsFolderNotSet;

  /// No description provided for @statusUnavailableCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unavailable simulator(s)'**
  String statusUnavailableCount(int count);

  /// No description provided for @statusOlderDyldCount.
  ///
  /// In en, this message translates to:
  /// **'{count} old dyld cache(s) (latest protected)'**
  String statusOlderDyldCount(int count);

  /// No description provided for @statusDetectedJoined.
  ///
  /// In en, this message translates to:
  /// **'Detected: {items}'**
  String statusDetectedJoined(String items);

  /// No description provided for @statusNoUnavailableSimulators.
  ///
  /// In en, this message translates to:
  /// **'No unavailable simulators or old caches (latest protected)'**
  String get statusNoUnavailableSimulators;

  /// No description provided for @statusRuntimesFetchFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to fetch simulator runtime information'**
  String get statusRuntimesFetchFailed;

  /// No description provided for @statusNoDeletableRuntimes.
  ///
  /// In en, this message translates to:
  /// **'No removable old runtimes{protectedSuffix}'**
  String statusNoDeletableRuntimes(String protectedSuffix);

  /// No description provided for @statusProtectedParen.
  ///
  /// In en, this message translates to:
  /// **' (protected: {labels})'**
  String statusProtectedParen(String labels);

  /// No description provided for @statusOldRuntimesDetected.
  ///
  /// In en, this message translates to:
  /// **'{protectedPrefix}{count} old runtime(s) ready to remove'**
  String statusOldRuntimesDetected(String protectedPrefix, int count);

  /// No description provided for @statusProtectedPrefix.
  ///
  /// In en, this message translates to:
  /// **'Protected: {labels} · '**
  String statusProtectedPrefix(String labels);

  /// No description provided for @statusProjectSubdirsNotFound.
  ///
  /// In en, this message translates to:
  /// **'No {label} folders found'**
  String statusProjectSubdirsNotFound(String label);

  /// No description provided for @statusProjectSubdirsFound.
  ///
  /// In en, this message translates to:
  /// **'Found {count} {label} folder(s)'**
  String statusProjectSubdirsFound(int count, String label);

  /// No description provided for @statusLatestOnlyProtected.
  ///
  /// In en, this message translates to:
  /// **'Protected (only latest {names} present)'**
  String statusLatestOnlyProtected(String names);

  /// No description provided for @statusLatestProtectedOlderFound.
  ///
  /// In en, this message translates to:
  /// **'Protected ({names}) · {count} older item(s) ready to clean'**
  String statusLatestProtectedOlderFound(String names, int count);

  /// No description provided for @statusAndroidStudioNotFound.
  ///
  /// In en, this message translates to:
  /// **'No Android Studio caches or logs found'**
  String get statusAndroidStudioNotFound;

  /// No description provided for @statusCategoryLog.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get statusCategoryLog;

  /// No description provided for @statusCategoryCache.
  ///
  /// In en, this message translates to:
  /// **'Caches'**
  String get statusCategoryCache;

  /// No description provided for @statusAvdReadFailedProtected.
  ///
  /// In en, this message translates to:
  /// **'Protected because AVD config could not be read'**
  String get statusAvdReadFailedProtected;

  /// No description provided for @statusSystemImagesNotFound.
  ///
  /// In en, this message translates to:
  /// **'No system images found'**
  String get statusSystemImagesNotFound;

  /// No description provided for @statusAllSystemImagesUsed.
  ///
  /// In en, this message translates to:
  /// **'All system images ({count}) are in use by AVDs or clean'**
  String statusAllSystemImagesUsed(int count);

  /// No description provided for @statusSystemImagesUnusedFound.
  ///
  /// In en, this message translates to:
  /// **'Protected {usedCount} in use · {unusedCount} unused ready to clean'**
  String statusSystemImagesUnusedFound(int usedCount, int unusedCount);

  /// No description provided for @statusNoAvdsFound.
  ///
  /// In en, this message translates to:
  /// **'No AVDs found'**
  String get statusNoAvdsFound;

  /// No description provided for @statusAvdCachesFound.
  ///
  /// In en, this message translates to:
  /// **'Found {targetCount} snapshot/cache item(s) across {avdCount} AVD(s)'**
  String statusAvdCachesFound(int avdCount, int targetCount);

  /// No description provided for @statusFvmProtectedOnly.
  ///
  /// In en, this message translates to:
  /// **'Only protected versions present ({labels})'**
  String statusFvmProtectedOnly(String labels);

  /// No description provided for @statusFvmOlderFound.
  ///
  /// In en, this message translates to:
  /// **'Protected ({labels}) · {count} older version(s) ready to clean'**
  String statusFvmOlderFound(String labels, int count);

  /// No description provided for @actionVerbDeleted.
  ///
  /// In en, this message translates to:
  /// **'deleted'**
  String get actionVerbDeleted;

  /// No description provided for @actionVerbMovedToTrash.
  ///
  /// In en, this message translates to:
  /// **'moved to Trash'**
  String get actionVerbMovedToTrash;

  /// No description provided for @cleanTargetUnset.
  ///
  /// In en, this message translates to:
  /// **'Target path is not set'**
  String get cleanTargetUnset;

  /// No description provided for @cleanCacheFilesDone.
  ///
  /// In en, this message translates to:
  /// **'Cache files {verb}'**
  String cleanCacheFilesDone(String verb);

  /// No description provided for @cleanXcodePreviewsDone.
  ///
  /// In en, this message translates to:
  /// **'Xcode Previews cache {verb}'**
  String cleanXcodePreviewsDone(String verb);

  /// No description provided for @cleanVersionedDone.
  ///
  /// In en, this message translates to:
  /// **'Protected latest version(s) and {verb} {count} older item(s)'**
  String cleanVersionedDone(int count, String verb);

  /// No description provided for @cleanRuntimesPartialError.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete some runtimes ({deletedCount} succeeded): {errors}'**
  String cleanRuntimesPartialError(int deletedCount, String errors);

  /// No description provided for @cleanRuntimesDone.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} old simulator runtime(s)'**
  String cleanRuntimesDone(int count);

  /// No description provided for @cleanSystemImagesDone.
  ///
  /// In en, this message translates to:
  /// **'Unused system images ({count}) {verb} (in-use protected)'**
  String cleanSystemImagesDone(int count, String verb);

  /// No description provided for @cleanEmulatorRunningError.
  ///
  /// In en, this message translates to:
  /// **'Android Emulator is running. Please close the emulator and try again.'**
  String get cleanEmulatorRunningError;

  /// No description provided for @cleanAvdCacheDone.
  ///
  /// In en, this message translates to:
  /// **'{count} AVD snapshot/cache item(s) {verb}'**
  String cleanAvdCacheDone(int count, String verb);

  /// No description provided for @cleanSimctlEraseFailed.
  ///
  /// In en, this message translates to:
  /// **'xcrun simctl erase all failed: {detail}'**
  String cleanSimctlEraseFailed(String detail);

  /// No description provided for @cleanSimulatorsDone.
  ///
  /// In en, this message translates to:
  /// **'Reset all simulators to factory state'**
  String get cleanSimulatorsDone;

  /// No description provided for @cleanSimctlDeleteUnavailableFailed.
  ///
  /// In en, this message translates to:
  /// **'xcrun simctl delete unavailable failed: {detail}'**
  String cleanSimctlDeleteUnavailableFailed(String detail);

  /// No description provided for @cleanUnavailableSimsDone.
  ///
  /// In en, this message translates to:
  /// **'Unavailable simulators and old dyld caches {verb} (latest protected)'**
  String cleanUnavailableSimsDone(String verb);

  /// No description provided for @cleanWithSimctlWarning.
  ///
  /// In en, this message translates to:
  /// **'{base} (simctl warning: {detail})'**
  String cleanWithSimctlWarning(String base, String detail);

  /// No description provided for @cleanCocoapodsDone.
  ///
  /// In en, this message translates to:
  /// **'CocoaPods cache {verb}'**
  String cleanCocoapodsDone(String verb);

  /// No description provided for @cleanPubCacheDone.
  ///
  /// In en, this message translates to:
  /// **'Dart / Flutter package cache {verb}'**
  String cleanPubCacheDone(String verb);

  /// No description provided for @cleanPubCacheDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted Dart / Flutter package cache'**
  String get cleanPubCacheDeleted;

  /// No description provided for @cleanProjectBuildDone.
  ///
  /// In en, this message translates to:
  /// **'{count} build/ directorie(s) {verb}'**
  String cleanProjectBuildDone(int count, String verb);

  /// No description provided for @cleanProjectDartToolBuildDone.
  ///
  /// In en, this message translates to:
  /// **'{count} .dart_tool/build/ directorie(s) {verb}'**
  String cleanProjectDartToolBuildDone(int count, String verb);

  /// No description provided for @cleanProjectGradleDone.
  ///
  /// In en, this message translates to:
  /// **'{count} android/.gradle/ directorie(s) {verb}'**
  String cleanProjectGradleDone(int count, String verb);

  /// No description provided for @cleanProjectPodsDone.
  ///
  /// In en, this message translates to:
  /// **'{count} Pods/ directorie(s) {verb}'**
  String cleanProjectPodsDone(int count, String verb);

  /// No description provided for @cleanHomebrewDone.
  ///
  /// In en, this message translates to:
  /// **'Homebrew cache {verb}'**
  String cleanHomebrewDone(String verb);

  /// No description provided for @cleanXcodeLogsDone.
  ///
  /// In en, this message translates to:
  /// **'Xcode / CoreSimulator logs {verb}'**
  String cleanXcodeLogsDone(String verb);

  /// No description provided for @cleanAndroidBuildCacheDone.
  ///
  /// In en, this message translates to:
  /// **'Android build cache {verb}'**
  String cleanAndroidBuildCacheDone(String verb);

  /// No description provided for @cleanNodeCacheDone.
  ///
  /// In en, this message translates to:
  /// **'npm / Yarn / pnpm cache {verb}'**
  String cleanNodeCacheDone(String verb);

  /// No description provided for @cleanPartialPathError.
  ///
  /// In en, this message translates to:
  /// **'Failed to {action} some items ({deleted} succeeded / {failed} failed): {sample}{suffix}'**
  String cleanPartialPathError(
    String action,
    int deleted,
    int failed,
    String sample,
    String suffix,
  );

  /// No description provided for @cleanActionLabelTrash.
  ///
  /// In en, this message translates to:
  /// **'move to Trash'**
  String get cleanActionLabelTrash;

  /// No description provided for @cleanActionLabelDelete.
  ///
  /// In en, this message translates to:
  /// **'delete'**
  String get cleanActionLabelDelete;

  /// No description provided for @cleanMoreSuffix.
  ///
  /// In en, this message translates to:
  /// **' and more'**
  String get cleanMoreSuffix;

  /// No description provided for @cleanAllSkippedError.
  ///
  /// In en, this message translates to:
  /// **'Could not {action} due to permissions or locked files ({count} skipped{cmdNote})'**
  String cleanAllSkippedError(String action, int count, String cmdNote);

  /// No description provided for @cleanCmdFailureNote.
  ///
  /// In en, this message translates to:
  /// **' · command failed: {detail}'**
  String cleanCmdFailureNote(String detail);

  /// No description provided for @cleanSkippedNote.
  ///
  /// In en, this message translates to:
  /// **'{count} item(s) skipped (in use or locked)'**
  String cleanSkippedNote(int count);

  /// No description provided for @cleanCmdWarningNote.
  ///
  /// In en, this message translates to:
  /// **'command warning: {detail}'**
  String cleanCmdWarningNote(String detail);

  /// No description provided for @cleanWithNotes.
  ///
  /// In en, this message translates to:
  /// **'{base} ({notes})'**
  String cleanWithNotes(String base, String notes);

  /// No description provided for @listSeparator.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get listSeparator;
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
      <String>['en', 'ja'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
