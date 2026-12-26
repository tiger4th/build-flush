// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'BuildFlush';

  @override
  String get appBadge => 'macOS Developer Cleaner';

  @override
  String get appTagline =>
      'Safely inspect and clean Xcode, iOS Simulator, CocoaPods, Gradle, and Flutter developer caches';

  @override
  String get trashModeBadge => 'Trash Mode';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get rescanTooltip => 'Rescan (⌘R)';

  @override
  String get rescanLabel => 'Rescan';

  @override
  String get scanningLabel => 'Scanning...';

  @override
  String get storageTitle => 'Mac Storage (Macintosh HD)';

  @override
  String storageSummary(String available, String total, String usedPercent) {
    return 'Available: $available / Total: $total ($usedPercent% used)';
  }

  @override
  String get storageLoading => 'Fetching storage info...';

  @override
  String storageTooltipOtherUsed(String size) {
    return 'Other used space: $size';
  }

  @override
  String storageTooltipUnselectedCache(String size) {
    return 'Developer caches (unselected): $size';
  }

  @override
  String storageTooltipSelectedCache(String size) {
    return 'Selected caches to clean: $size';
  }

  @override
  String legendOtherUsed(String size) {
    return 'Other used: $size';
  }

  @override
  String get legendOtherUsedUnknown => 'Other used: --';

  @override
  String legendDetectedCacheWithPct(
    String size,
    String totalPct,
    String usedPct,
  ) {
    return 'Detected caches: $size ($totalPct% of total / $usedPct% of used)';
  }

  @override
  String legendDetectedCache(String size) {
    return 'Detected caches: $size';
  }

  @override
  String legendSelected(String size) {
    return 'Selected: $size';
  }

  @override
  String legendAvailable(String size) {
    return 'Free: $size';
  }

  @override
  String toolbarTitleAll(int count) {
    return 'Cleanup Targets ($count)';
  }

  @override
  String toolbarTitleFiltered(int visible, int total) {
    return 'Cleanup Targets ($visible / $total)';
  }

  @override
  String get selectRecommended => 'Select Recommended';

  @override
  String get selectAll => 'Select All';

  @override
  String get deselectAll => 'Deselect All';

  @override
  String get searchHint => 'Search name or path...';

  @override
  String get filterAll => 'All';

  @override
  String get filterRecommended => 'Recommended';

  @override
  String get filterRebuild => 'Rebuild';

  @override
  String get filterRedownload => 'Redownload';

  @override
  String get filterCaution => 'Caution';

  @override
  String get hideZeroSize => 'Hide 0 MB';

  @override
  String get sortImpactOrder => 'By Impact';

  @override
  String get sortSizeDesc => 'By Size';

  @override
  String get sortEcosystemOrder => 'By Ecosystem';

  @override
  String get ecosystemXcode => 'Xcode';

  @override
  String get ecosystemAndroid => 'Android';

  @override
  String get ecosystemFlutter => 'Flutter';

  @override
  String get ecosystemCliTools => 'CLI';

  @override
  String get filterAllEcosystems => 'All Ecosystems';

  @override
  String get emptyFilterResult => 'No items match the current filters';

  @override
  String get resetFilters => 'Reset Filters';

  @override
  String get changeFolderButton => 'Change Folder';

  @override
  String get manageFoldersButton => 'Folders';

  @override
  String get projectsFolderNotSetHint =>
      'Not configured (add folders in Settings)';

  @override
  String projectsFolderMultipleHint(String firstPattern, int extraCount) {
    String _temp0 = intl.Intl.pluralLogic(
      extraCount,
      locale: localeName,
      other: '$extraCount more folders',
      one: '1 more folder',
    );
    return '$firstPattern (+$_temp0)';
  }

  @override
  String get pickProjectsFolderTitle =>
      'Select parent folder containing Flutter projects';

  @override
  String get openInFinderTooltip => 'Reveal in Finder';

  @override
  String breakdownLabel(int active, int total) {
    return 'Details ($active/$total)';
  }

  @override
  String get calculatingLabel => 'Scanning...';

  @override
  String get deletingLabel => 'Cleaning...';

  @override
  String get deleteButton => 'Clean';

  @override
  String runningToolBadge(String tool) {
    return '$tool Running';
  }

  @override
  String get toolXcode => 'Xcode';

  @override
  String get toolAndroidStudio => 'Android Studio';

  @override
  String get toolGradleDaemon => 'Gradle Daemon';

  @override
  String get toolAndroidEmulator => 'Android Emulator';

  @override
  String get impactRecommendedLabel => 'Recommended · Safe';

  @override
  String get impactRecommendedTooltip =>
      'Old unused files and installer caches. Deleting them will not trigger regeneration during your active work.';

  @override
  String get impactRebuildLabel => 'Rebuilt on next build';

  @override
  String get impactRebuildTooltip =>
      'Removes leftovers from inactive projects; active projects will take longer on their next build.';

  @override
  String get impactRedownloadLabel => 'Re-downloaded later';

  @override
  String get impactRedownloadTooltip =>
      'Clears old package versions; packages used by active projects will be re-downloaded on the next install or build.';

  @override
  String get impactCautionLabel => 'Review required';

  @override
  String get impactCautionTooltip =>
      'May remove release archives or reset simulator data. Verify nothing important is needed before running.';

  @override
  String footerSelectedPrefix(int count) {
    return 'Selected ($count): ';
  }

  @override
  String footerReclaimable(String size) {
    return '$size reclaimable';
  }

  @override
  String get cancelButton => 'Cancel';

  @override
  String get cancelingButton => 'Canceling...';

  @override
  String get stopButton => 'Stop';

  @override
  String get stoppingButton => 'Stopping...';

  @override
  String batchProgress(int processed, int total) {
    return 'Cleaning ($processed / $total)...';
  }

  @override
  String get batchCleanButton => '🚀 Clean Selected Items';

  @override
  String bannerSuccess(String size) {
    return 'Cleanup completed (~$size freed)';
  }

  @override
  String bannerPartialWarning(int success, int failure, String size) {
    return 'Cleanup finished with errors ($success succeeded / $failure failed · ~$size freed)';
  }

  @override
  String bannerFailureWithFreed(int failure, String size) {
    return 'Cleanup failed ($failure failed · ~$size freed)';
  }

  @override
  String bannerFailure(int failure) {
    return 'Cleanup failed ($failure error(s) — check items for details)';
  }

  @override
  String bannerCanceled(int completed, int remaining, String size) {
    return 'Cleanup canceled ($completed done / $remaining remaining · ~$size freed)';
  }

  @override
  String get itemCleaningStatus => 'Cleaning...';

  @override
  String get itemCanceledStatus => 'Canceled by user';

  @override
  String confirmSingleTitle(String title) {
    return 'Clean \"$title\"?';
  }

  @override
  String confirmBatchTitle(int count) {
    return 'Clean $count selected items?';
  }

  @override
  String confirmBatchMessage(String action, String size) {
    return 'The following commands and $action operations will run (~$size reclaimable):';
  }

  @override
  String get confirmActionTrash => 'Move to Trash';

  @override
  String get confirmActionDelete => 'Delete';

  @override
  String get confirmActionRunCleanup => 'Run Cleanup';

  @override
  String get confirmActionTrashNoun => 'move-to-Trash';

  @override
  String get confirmActionDeleteNoun => 'deletion';

  @override
  String get confirmBatchTrashButton => 'Move Selected to Trash';

  @override
  String get confirmBatchDeleteButton => 'Run Batch Cleanup';

  @override
  String confirmRunningToolsWarning(String tools) {
    return 'Running developer tools detected: $tools — this may interrupt builds or cause file lock errors.';
  }

  @override
  String get confirmTrashCliNote =>
      'Note: Items cleaned via CLI commands are deleted directly and not moved to Trash.';

  @override
  String fallbackRmComment(String command) {
    return '# Fallback if command fails: $command';
  }

  @override
  String get confirmActionVerbTrash => 'move to Trash';

  @override
  String get confirmActionVerbDelete => 'delete';

  @override
  String confirmDetailSimulators(String size) {
    return 'All iOS Simulator data will be reset to factory state (estimated savings: $size):';
  }

  @override
  String confirmDetailVersioned(
    int keepCount,
    int count,
    String action,
    String size,
  ) {
    return 'The latest $keepCount version(s) will be kept and the following $count older item(s) will be processed ($action, estimated savings: $size):';
  }

  @override
  String confirmDetailRuntimes(int keepCount, int count, String size) {
    return 'The latest $keepCount runtime(s) per platform and bundled runtimes are protected. The following $count older runtime(s) will be deleted (estimated savings: $size):';
  }

  @override
  String confirmDetailSystemImages(int count, String action, String size) {
    return 'System images used by existing AVDs are protected. The following $count unused image(s) will be processed ($action, estimated savings: $size):';
  }

  @override
  String confirmDetailAvdCache(int count, String action, String size) {
    return 'AVD instances and app data are protected. Only the following $count snapshot/cache item(s) will be processed ($action, estimated savings: $size):';
  }

  @override
  String confirmDetailBuildDirs(int count, String action, String size) {
    return 'The following $count build/ directorie(s) will be processed ($action, estimated savings: $size):';
  }

  @override
  String confirmDetailDartToolBuild(int count, String action, String size) {
    return 'package_config.json is protected. The following $count .dart_tool/build/ directorie(s) will be processed ($action, estimated savings: $size):';
  }

  @override
  String confirmDetailAndroidGradleDirs(int count, String action, String size) {
    return 'The following $count android/.gradle/ directorie(s) will be processed ($action, estimated savings: $size):';
  }

  @override
  String confirmDetailPodsDirs(int count, String action, String size) {
    return 'The following $count Pods/ directorie(s) will be processed ($action; restored on next pod install, estimated savings: $size):';
  }

  @override
  String confirmDetailUnavailableSims(String action, String size) {
    return 'Unavailable simulators and old dyld shared caches will be processed ($action, estimated savings: $size):';
  }

  @override
  String confirmDetailUnavailableSimsTrash(String size) {
    return 'Unavailable simulators will be deleted directly and old dyld shared caches will be moved to Trash (estimated savings: $size):';
  }

  @override
  String confirmDetailGeneric(String size) {
    return 'Estimated savings: $size\nRequired files will be regenerated automatically on the next build or run.';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsMoveToTrashTitle => 'Move to Trash (~/.Trash)';

  @override
  String get settingsMoveToTrashSubtitle =>
      'Move files and folders to Trash instead of deleting permanently (CLI commands still delete directly)';

  @override
  String get settingsKeepLatestTitle => 'Versions to Keep';

  @override
  String get settingsKeepLatestSubtitle =>
      'Number of latest versions to protect for DeviceSupport, Gradle, FVM, Archives, etc.';

  @override
  String settingsKeepLatestItem(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count versions',
      one: '1 version',
    );
    return '$_temp0';
  }

  @override
  String get settingsProjectsRootTitle => 'Flutter Project Folders';

  @override
  String get settingsProjectsRootSubtitle =>
      'Add one or more parent folders containing Flutter projects (auto-detects common dev folders by default)';

  @override
  String get settingsAddFolderButton => 'Add Folder';

  @override
  String get settingsAutoDetectFoldersButton => 'Auto-detect';

  @override
  String get settingsProjectsRootEmpty =>
      'No folders configured. Add a folder to scan project caches.';

  @override
  String get settingsRemoveFolderTooltip => 'Remove folder';

  @override
  String get settingsThemeTitle => 'Appearance';

  @override
  String get settingsThemeSubtitle =>
      'Choose Light, Dark, or follow macOS system appearance';

  @override
  String get settingsThemeSystem => 'System Default';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsLanguageSubtitle =>
      'Choose the display language for BuildFlush';

  @override
  String get settingsLanguageSystem => 'System Default';

  @override
  String get settingsLanguageJapanese => '日本語';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get changeButton => 'Change';

  @override
  String get saveButton => 'Save';

  @override
  String get catIosDeviceSupportTitle => 'iOS DeviceSupport (Old Symbol Data)';

  @override
  String get catIosDeviceSupportSubtitle =>
      'Symbol caches for connected iOS devices (latest version protected automatically)';

  @override
  String get catIosUnavailableSimsTitle =>
      'Unavailable iOS Simulators & Old dyld Caches';

  @override
  String get catIosUnavailableSimsSubtitle =>
      'Remove unavailable simulators and old dyld shared caches (latest OS protected)';

  @override
  String get catGradleWrapperDistsTitle =>
      'Gradle Wrapper (Old Gradle Distributions)';

  @override
  String get catGradleWrapperDistsSubtitle =>
      'Previously downloaded Gradle distributions (latest version protected automatically)';

  @override
  String get catGradleDaemonLogsTitle => 'Gradle Daemon Logs (Old Versions)';

  @override
  String get catGradleDaemonLogsSubtitle =>
      'Historical Gradle daemon execution logs (latest version protected automatically)';

  @override
  String get catAndroidStudioCacheTitle => 'Android Studio Old Caches & Logs';

  @override
  String get catAndroidStudioCacheSubtitle =>
      'Caches and logs from previous Android Studio versions (latest version protected)';

  @override
  String get catXcodeDocCacheTitle => 'Xcode DocumentationCache';

  @override
  String get catXcodeDocCacheSubtitle =>
      'Offline Xcode documentation caches (latest version protected automatically)';

  @override
  String get catXcodeLogsTitle => 'Xcode / CoreSimulator Logs';

  @override
  String get catXcodeLogsSubtitle =>
      'Device crash logs and simulator diagnostic logs';

  @override
  String get catHomebrewCacheTitle => 'Homebrew Cache';

  @override
  String get catHomebrewCacheSubtitle =>
      'Downloaded bottle and archive caches from brew install / upgrade';

  @override
  String get catXcodeDerivedDataTitle => 'Xcode DerivedData';

  @override
  String get catXcodeDerivedDataSubtitle =>
      'Xcode intermediate build artifacts and index caches';

  @override
  String get catXcodePreviewsTitle => 'Xcode Previews (SwiftUI Preview Cache)';

  @override
  String get catXcodePreviewsSubtitle =>
      'Dedicated simulator and cache data for SwiftUI Previews';

  @override
  String get catAndroidBuildCacheTitle => 'Android Build Cache';

  @override
  String get catAndroidBuildCacheSubtitle =>
      'Build caches under ~/.android (keystores and AVDs are excluded)';

  @override
  String get catFlutterDartToolBuildTitle =>
      'Flutter Project .dart_tool/build/';

  @override
  String get catFlutterDartToolBuildSubtitle =>
      'build_runner caches under the selected folder (package_config.json protected)';

  @override
  String get catFlutterAndroidGradleDirsTitle =>
      'Flutter Project android/.gradle/';

  @override
  String get catFlutterAndroidGradleDirsSubtitle =>
      'Per-project Android Gradle caches under the selected folder';

  @override
  String get catCocoapodsTitle => 'CocoaPods Cache';

  @override
  String get catCocoapodsSubtitle => 'Pod specs and downloaded library caches';

  @override
  String get catCocoapodsReposTitle => 'CocoaPods Spec Repo Cache';

  @override
  String get catCocoapodsReposSubtitle =>
      'Local spec repository caches under ~/.cocoapods/repos';

  @override
  String get catSwiftPmTitle => 'Swift Package Manager (SPM) Cache';

  @override
  String get catSwiftPmSubtitle => 'Swift package repository and build caches';

  @override
  String get catGradleTitle => 'Android Gradle Cache';

  @override
  String get catGradleSubtitle =>
      'Accumulated Gradle dependency and build caches';

  @override
  String get catPubCacheTitle => 'Dart / Flutter Package Cache';

  @override
  String get catPubCacheSubtitle =>
      'Local cache of packages fetched from pub.dev';

  @override
  String get catNodePackageCacheTitle => 'npm / Yarn / pnpm Cache';

  @override
  String get catNodePackageCacheSubtitle =>
      'Caches for Node.js package managers (npm, Yarn, pnpm)';

  @override
  String get catFlutterBuildDirsTitle => 'Flutter Project build/ Directories';

  @override
  String get catFlutterBuildDirsSubtitle =>
      'Find and clean build/ directories across Flutter projects under the selected folder';

  @override
  String get catFlutterPodsDirsTitle => 'Flutter Project ios/Pods & macos/Pods';

  @override
  String get catFlutterPodsDirsSubtitle =>
      'Find and clean Pods/ directories (restored on next pod install)';

  @override
  String get catFvmVersionsTitle => 'FVM (Old Flutter SDK Versions)';

  @override
  String get catFvmVersionsSubtitle =>
      'Older SDK versions in ~/fvm/versions (latest, default, and channel names protected)';

  @override
  String get catXcodeArchivesTitle => 'Xcode Archives (Past Build Archives)';

  @override
  String get catXcodeArchivesSubtitle =>
      'Past .xcarchive bundles (latest archive protected automatically)';

  @override
  String get catIosSimulatorRuntimesTitle =>
      'iOS Simulator Runtimes (Old OS Images)';

  @override
  String get catIosSimulatorRuntimesSubtitle =>
      'Old simulator OS runtimes (latest per platform and bundled runtimes protected)';

  @override
  String get catIosSimulatorsTitle => 'iOS Simulator Caches & Data';

  @override
  String get catIosSimulatorsSubtitle =>
      'Reset all simulators to factory state (xcrun simctl erase all)';

  @override
  String get catAndroidSdkNdkTitle => 'Android SDK Old NDK Versions';

  @override
  String get catAndroidSdkNdkSubtitle =>
      'Older NDK versions (latest protected; some projects may re-download)';

  @override
  String get catAndroidSdkSystemImagesTitle =>
      'Android SDK Unused System Images';

  @override
  String get catAndroidSdkSystemImagesSubtitle =>
      'Only system images not referenced by any AVD (used images protected)';

  @override
  String get catAndroidAvdCacheTitle =>
      'Android Emulator (AVD) Snapshots & Cache';

  @override
  String get catAndroidAvdCacheSubtitle =>
      'Only snapshots and cache.img* inside AVDs (emulators and app data protected)';

  @override
  String get statusDirNotFound => 'Directory not found';

  @override
  String get statusClean => 'Already clean';

  @override
  String get statusSelectedFolderNotFound => 'Selected folder does not exist';

  @override
  String get statusProjectsFolderNotSet =>
      'No project folders configured (add folders in Settings to scan)';

  @override
  String statusUnavailableCount(int count) {
    return '$count unavailable simulator(s)';
  }

  @override
  String statusOlderDyldCount(int count) {
    return '$count old dyld cache(s) (latest protected)';
  }

  @override
  String statusDetectedJoined(String items) {
    return 'Detected: $items';
  }

  @override
  String get statusNoUnavailableSimulators =>
      'No unavailable simulators or old caches (latest protected)';

  @override
  String get statusRuntimesFetchFailed =>
      'Failed to fetch simulator runtime information';

  @override
  String statusNoDeletableRuntimes(String protectedSuffix) {
    return 'No removable old runtimes$protectedSuffix';
  }

  @override
  String statusProtectedParen(String labels) {
    return ' (protected: $labels)';
  }

  @override
  String statusOldRuntimesDetected(String protectedPrefix, int count) {
    return '$protectedPrefix$count old runtime(s) ready to remove';
  }

  @override
  String statusProtectedPrefix(String labels) {
    return 'Protected: $labels · ';
  }

  @override
  String statusProjectSubdirsNotFound(String label) {
    return 'No $label folders found';
  }

  @override
  String statusProjectSubdirsFound(int count, String label) {
    return 'Found $count $label folder(s)';
  }

  @override
  String statusLatestOnlyProtected(String names) {
    return 'Protected (only latest $names present)';
  }

  @override
  String statusLatestProtectedOlderFound(String names, int count) {
    return 'Protected ($names) · $count older item(s) ready to clean';
  }

  @override
  String get statusAndroidStudioNotFound =>
      'No Android Studio caches or logs found';

  @override
  String get statusCategoryLog => 'Logs';

  @override
  String get statusCategoryCache => 'Caches';

  @override
  String get statusAvdReadFailedProtected =>
      'Protected because AVD config could not be read';

  @override
  String get statusSystemImagesNotFound => 'No system images found';

  @override
  String statusAllSystemImagesUsed(int count) {
    return 'All system images ($count) are in use by AVDs or clean';
  }

  @override
  String statusSystemImagesUnusedFound(int usedCount, int unusedCount) {
    return 'Protected $usedCount in use · $unusedCount unused ready to clean';
  }

  @override
  String get statusNoAvdsFound => 'No AVDs found';

  @override
  String statusAvdCachesFound(int avdCount, int targetCount) {
    return 'Found $targetCount snapshot/cache item(s) across $avdCount AVD(s)';
  }

  @override
  String statusFvmProtectedOnly(String labels) {
    return 'Only protected versions present ($labels)';
  }

  @override
  String statusFvmOlderFound(String labels, int count) {
    return 'Protected ($labels) · $count older version(s) ready to clean';
  }

  @override
  String get actionVerbDeleted => 'deleted';

  @override
  String get actionVerbMovedToTrash => 'moved to Trash';

  @override
  String get cleanTargetUnset => 'Target path is not set';

  @override
  String cleanCacheFilesDone(String verb) {
    return 'Cache files $verb';
  }

  @override
  String cleanXcodePreviewsDone(String verb) {
    return 'Xcode Previews cache $verb';
  }

  @override
  String cleanVersionedDone(int count, String verb) {
    return 'Protected latest version(s) and $verb $count older item(s)';
  }

  @override
  String cleanRuntimesPartialError(int deletedCount, String errors) {
    return 'Failed to delete some runtimes ($deletedCount succeeded): $errors';
  }

  @override
  String cleanRuntimesDone(int count) {
    return 'Deleted $count old simulator runtime(s)';
  }

  @override
  String cleanSystemImagesDone(int count, String verb) {
    return 'Unused system images ($count) $verb (in-use protected)';
  }

  @override
  String get cleanEmulatorRunningError =>
      'Android Emulator is running. Please close the emulator and try again.';

  @override
  String cleanAvdCacheDone(int count, String verb) {
    return '$count AVD snapshot/cache item(s) $verb';
  }

  @override
  String cleanSimctlEraseFailed(String detail) {
    return 'xcrun simctl erase all failed: $detail';
  }

  @override
  String get cleanSimulatorsDone => 'Reset all simulators to factory state';

  @override
  String cleanSimctlDeleteUnavailableFailed(String detail) {
    return 'xcrun simctl delete unavailable failed: $detail';
  }

  @override
  String cleanUnavailableSimsDone(String verb) {
    return 'Unavailable simulators and old dyld caches $verb (latest protected)';
  }

  @override
  String cleanWithSimctlWarning(String base, String detail) {
    return '$base (simctl warning: $detail)';
  }

  @override
  String cleanCocoapodsDone(String verb) {
    return 'CocoaPods cache $verb';
  }

  @override
  String cleanPubCacheDone(String verb) {
    return 'Dart / Flutter package cache $verb';
  }

  @override
  String get cleanPubCacheDeleted => 'Deleted Dart / Flutter package cache';

  @override
  String cleanProjectBuildDone(int count, String verb) {
    return '$count build/ directorie(s) $verb';
  }

  @override
  String cleanProjectDartToolBuildDone(int count, String verb) {
    return '$count .dart_tool/build/ directorie(s) $verb';
  }

  @override
  String cleanProjectGradleDone(int count, String verb) {
    return '$count android/.gradle/ directorie(s) $verb';
  }

  @override
  String cleanProjectPodsDone(int count, String verb) {
    return '$count Pods/ directorie(s) $verb';
  }

  @override
  String cleanHomebrewDone(String verb) {
    return 'Homebrew cache $verb';
  }

  @override
  String cleanXcodeLogsDone(String verb) {
    return 'Xcode / CoreSimulator logs $verb';
  }

  @override
  String cleanAndroidBuildCacheDone(String verb) {
    return 'Android build cache $verb';
  }

  @override
  String cleanNodeCacheDone(String verb) {
    return 'npm / Yarn / pnpm cache $verb';
  }

  @override
  String cleanPartialPathError(
    String action,
    int deleted,
    int failed,
    String sample,
    String suffix,
  ) {
    return 'Failed to $action some items ($deleted succeeded / $failed failed): $sample$suffix';
  }

  @override
  String get cleanActionLabelTrash => 'move to Trash';

  @override
  String get cleanActionLabelDelete => 'delete';

  @override
  String get cleanMoreSuffix => ' and more';

  @override
  String cleanAllSkippedError(String action, int count, String cmdNote) {
    return 'Could not $action due to permissions or locked files ($count skipped$cmdNote)';
  }

  @override
  String cleanCmdFailureNote(String detail) {
    return ' · command failed: $detail';
  }

  @override
  String cleanSkippedNote(int count) {
    return '$count item(s) skipped (in use or locked)';
  }

  @override
  String cleanCmdWarningNote(String detail) {
    return 'command warning: $detail';
  }

  @override
  String cleanWithNotes(String base, String notes) {
    return '$base ($notes)';
  }

  @override
  String get listSeparator => ', ';
}
