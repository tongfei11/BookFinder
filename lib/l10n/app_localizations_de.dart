// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String readerForFormat(String format) {
    return '$format-Lese-App';
  }

  @override
  String get builtInReader => 'Integrierte Lese-App';

  @override
  String get askEveryTime => 'Jedes Mal fragen';

  @override
  String get systemDefaultReader => 'Standard-App des Systems';

  @override
  String get readerSaveFailed =>
      'Die Lese-App konnte nicht gespeichert werden. Bitte erneut versuchen.';

  @override
  String get readerLoadFailed =>
      'Die Lese-App konnte nicht geladen werden. Zum Wiederholen tippen.';

  @override
  String get readerListFailed =>
      'Installierte Lese-Apps konnten nicht aufgelistet werden.';

  @override
  String get readerListLoading => 'Installierte Lese-Apps werden geladen…';

  @override
  String get readerOpenHint => 'Wird beim Tippen auf Öffnen verwendet.';

  @override
  String get readerLoading => 'Lese-App wird geladen…';

  @override
  String get readerUnavailable => 'Lese-App nicht verfügbar';

  @override
  String get readerOpenFailed =>
      'Die ausgewählte Lese-App konnte nicht geöffnet werden. Bitte in den Einstellungen eine andere wählen.';

  @override
  String get noDescriptionAvailable => 'Keine Beschreibung verfügbar';

  @override
  String get searchSource => 'Suchquelle';

  @override
  String get automaticSource => 'Automatisch (aktivierte Quellen)';

  @override
  String get appTitle => 'BookFinder';

  @override
  String get navHome => 'Start';

  @override
  String get navSearch => 'Suche';

  @override
  String get navMyLibrary => 'Downloads';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String get add => 'Hinzufügen';

  @override
  String get delete => 'Löschen';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get advancedSearch => 'Erweiterte Suche';

  @override
  String get author => 'Autor';

  @override
  String get publisher => 'Verlag';

  @override
  String get searchLibraryHint =>
      'Downloads durchsuchen (Titel, Autor, Format)';

  @override
  String get newCollection => 'Neue Sammlung';

  @override
  String get noResultsFound => 'Keine Ergebnisse gefunden';

  @override
  String resultsFor(String query) {
    return 'Ergebnisse für \'$query\'';
  }

  @override
  String get followSystem => 'Dem System folgen';

  @override
  String get lightTheme => 'Helles Design';

  @override
  String get darkTheme => 'Dunkles Design';

  @override
  String get languageSetting => 'Sprache';

  @override
  String get systemLanguage => 'Systemstandard';

  @override
  String get enableNotifications => 'Benachrichtigungen aktivieren';

  @override
  String get notificationsExplanation =>
      'OpenlibExtended benötigt die Berechtigung für Benachrichtigungen, um den Download-Fortschritt im Hintergrund anzuzeigen. So behalten Sie Ihre Buch-Downloads auch im minimierten Zustand im Blick.';

  @override
  String get maybeLater => 'Vielleicht später';

  @override
  String get enable => 'Aktivieren';

  @override
  String get statusUnread => 'Ungelesen';

  @override
  String get statusInProgress => 'In Bearbeitung';

  @override
  String get statusCompleted => 'Fertig';

  @override
  String get collectionNameHint => 'z. B. Favoriten, Science-Fiction';

  @override
  String get manageCollectionsHint =>
      'Halten Sie ein Buch lange gedrückt, um seine Sammlungen zu verwalten';

  @override
  String get results => 'Ergebnisse';

  @override
  String get loading => 'Wird geladen...';

  @override
  String get unknown => 'Unbekannt';

  @override
  String get about => 'Über';

  @override
  String get aboutDescription =>
      'Eine Open-Source-App zum Suchen und Herunterladen von E-Books aus mehreren Quellen.';

  @override
  String get aboutForkNote =>
      'Dies ist eine Fork-Version, gepflegt von warreth für den persönlichen Gebrauch und Community-Updates.';

  @override
  String get aboutOriginalNote =>
      'Original-App von dstark5 (https://github.com/dstark5/Openlib).';

  @override
  String get version => 'Version';

  @override
  String get github => 'Github';

  @override
  String get thisForkByWarreth => 'Dieser Fork (von warreth)';

  @override
  String get reportAnIssue => 'Problem melden';

  @override
  String get originalProject => 'Original-Projekt (von dstark5)';

  @override
  String get licence => 'Lizenz';

  @override
  String get gplLicense => 'GPL v3.0 Lizenz';

  @override
  String couldNotLaunch(String url) {
    return 'Konnte $url nicht öffnen';
  }

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get searchProvidersSection => 'Suchanbieter';

  @override
  String get libraryInstancesSection => 'Bibliothek & Instanzen';

  @override
  String get appearanceSection => 'Erscheinungsbild';

  @override
  String get generalSection => 'Allgemein';

  @override
  String get readerSection => 'Leser';

  @override
  String get advancedSection => 'Erweitert';

  @override
  String get backupSection => 'Sicherung';

  @override
  String get updatesSection => 'Updates';

  @override
  String get aboutSection => 'Über';

  @override
  String get archiveInstance => 'Archiv-Instanz';

  @override
  String get mirrorsAndProviders => 'Spiegel & Anbieter';

  @override
  String get fontSizeTitle => 'Schriftgröße';

  @override
  String scaleValue(String value) {
    return 'Skalierung: ${value}x';
  }

  @override
  String get preview => 'Vorschau';

  @override
  String get storageLocation => 'Speicherort';

  @override
  String get openPdfExternally => 'PDF extern öffnen';

  @override
  String get useDefaultPdfViewer => 'Standard-PDF-Viewer verwenden';

  @override
  String get openEpubExternally => 'EPUB extern öffnen';

  @override
  String get useDefaultEpubReader => 'Standard-EPUB-Reader verwenden';

  @override
  String get manualDownloadButton => 'Manuelle Download-Schaltfläche';

  @override
  String get backgroundVerification => 'Verifizierung im Hintergrund';

  @override
  String get backgroundVerificationHint =>
      'Löst DDoS-Prüfungen unsichtbar. Auf manchen Geräten schlägt das fehl - ausschalten, um stattdessen in einem sichtbaren Fenster zu prüfen';

  @override
  String get backgroundVerificationFix =>
      'Falls die Verifizierung immer wieder fehlschlägt, deaktiviere \"Verifizierung im Hintergrund\" in den Einstellungen - manche Geräte können Prüfungen nicht unsichtbar lösen.';

  @override
  String get showManualDownloadHint =>
      'Schaltfläche zum manuellen Starten von Downloads anzeigen';

  @override
  String get aboutOpenlib => 'Über OpenlibExtended';

  @override
  String get redoOnboarding => 'Onboarding wiederholen';

  @override
  String get resetAppSetup => 'App-Setup zurücksetzen und neu starten';

  @override
  String get exportLogs => 'Protokolle exportieren';

  @override
  String get shareDiagnosticLogs => 'Diagnoseprotokolle teilen (letzte 5 Min.)';

  @override
  String failedExportLogs(String error) {
    return 'Protokolle konnten nicht exportiert werden: $error';
  }

  @override
  String get instanceChanged => 'Instanz erfolgreich geändert';

  @override
  String rankingFailed(String error) {
    return 'Rangfolge fehlgeschlagen: $error';
  }

  @override
  String get autoRankInstances => 'Instanzen automatisch sortieren';

  @override
  String get sortBySpeedOnStartup =>
      'Beim Start automatisch nach Geschwindigkeit sortieren';

  @override
  String get rankInstancesNow => 'Instanzen jetzt sortieren';

  @override
  String onLatestVersion(String version) {
    return 'Sie nutzen die neueste Version ($version)';
  }

  @override
  String failedCheckUpdates(String error) {
    return 'Update-Prüfung fehlgeschlagen: $error';
  }

  @override
  String get includeBetaUpdates => 'Beta-Updates einbeziehen';

  @override
  String get getPreReleaseVersions => 'Vorabversionen erhalten';

  @override
  String get checkForUpdates => 'Nach Updates suchen';

  @override
  String get backupSaved => 'Sicherung gespeichert';

  @override
  String failedExportBackup(String error) {
    return 'Sicherung konnte nicht exportiert werden: $error';
  }

  @override
  String get backupRestored => 'Sicherung wiederhergestellt';

  @override
  String failedImportBackup(String error) {
    return 'Sicherung konnte nicht importiert werden: $error';
  }

  @override
  String get atLeastOneSource => 'Mindestens eine Suchquelle ist erforderlich';

  @override
  String rankedFastest(String name, String time) {
    return 'Sortiert! Schnellste: $name (${time}ms)';
  }

  @override
  String get rankingComplete => 'Sortierung abgeschlossen';

  @override
  String get providerLibgenCatalog =>
      'Schnelle, direkte Downloads - wird zuerst durchsucht';

  @override
  String get providerZlibMirrors =>
      'Spiegel wechseln; Anmeldung kann nötig sein';

  @override
  String get themeTitle => 'Design';

  @override
  String get saveBackupTitle => 'Sicherung speichern';

  @override
  String get pickBackupFile => 'Sicherungsdatei auswählen';

  @override
  String get notABackup => 'Diese Datei ist keine OpenlibExtended-Sicherung';

  @override
  String get mirrorsTestedRanked =>
      'Spiegel getestet und nach Geschwindigkeit sortiert';

  @override
  String testingFailed(String error) {
    return 'Test fehlgeschlagen: $error';
  }

  @override
  String get addCustomMirror => 'Benutzerdefinierten Spiegel hinzufügen';

  @override
  String get nameLabel => 'Name';

  @override
  String get nameHint => 'z. B. Mein LibGen-Spiegel';

  @override
  String get serviceLabel => 'Dienst';

  @override
  String get urlLabel => 'URL';

  @override
  String get urlHint => 'https://example.com';

  @override
  String get pleaseFillAllFields => 'Bitte alle Felder ausfüllen';

  @override
  String get enterValidUrl =>
      'Bitte eine gültige URL mit http:// oder https:// eingeben';

  @override
  String get mirrorAdded => 'Spiegel erfolgreich hinzugefügt';

  @override
  String get deleteMirror => 'Spiegel löschen';

  @override
  String deleteMirrorConfirm(String name) {
    return 'Möchten Sie \"$name\" wirklich löschen?';
  }

  @override
  String get mirrorDeleted => 'Spiegel gelöscht';

  @override
  String get cannotDeleteDefaultMirrors =>
      'Standard-Spiegel können nicht gelöscht werden';

  @override
  String get manageMirrors => 'Spiegel verwalten';

  @override
  String get noMirrorsAvailable => 'Keine Spiegel verfügbar';

  @override
  String errorLabel(String error) {
    return 'Fehler: $error';
  }

  @override
  String get addMirror => 'Spiegel hinzufügen';

  @override
  String get testRankMirrors =>
      'Spiegel testen und nach Geschwindigkeit sortieren';

  @override
  String get unreachable => 'nicht erreichbar';

  @override
  String get open => 'Öffnen';

  @override
  String get unableToOpenFile => 'Datei konnte nicht geöffnet werden!';

  @override
  String get openInSite => 'Auf der Seite öffnen';

  @override
  String get bookDeleted => 'Buch wurde gelöscht!';

  @override
  String get deleteBook => 'Buch löschen';

  @override
  String get deletePermanentWarning =>
      'Dies ist dauerhaft und kann nicht rückgängig gemacht werden';

  @override
  String get tryAgain => 'Erneut versuchen';

  @override
  String get showBlockedContent => 'Gesperrten Seiteninhalt anzeigen';

  @override
  String get verifyInBrowser => 'Im Browser verifizieren';

  @override
  String get manualVerificationRequired =>
      'Manuelle Verifizierung erforderlich';

  @override
  String get systemBrowser => 'Systembrowser';

  @override
  String get embeddedBrowser => 'Eingebetteter Browser';

  @override
  String get unableToOpenVerification =>
      'Verifizierungsseite konnte nicht geöffnet werden – keine URL verfügbar';

  @override
  String get blockedPageContent => 'Gesperrter Seiteninhalt';

  @override
  String get copiedToClipboard => 'In die Zwischenablage kopiert';

  @override
  String get gotIt => 'Verstanden!';

  @override
  String get copy => 'Kopieren';

  @override
  String get tryUsingVpn => 'Versuchen Sie ein VPN';

  @override
  String get trending => 'Beliebt';

  @override
  String get genres => 'Genres';

  @override
  String get copiedBookPath => 'Buchpfad in die Zwischenablage kopiert';

  @override
  String get pauseDownload => 'Download anhalten';

  @override
  String get resumeDownload => 'Download fortsetzen';

  @override
  String get cancelDownload => 'Download abbrechen';

  @override
  String get copiedBookLink => 'Buchlink in die Zwischenablage kopiert';

  @override
  String get noMirrors => 'Keine Spiegel verfügbar!';

  @override
  String get downloadLinksFailed =>
      'Download-Links konnten nicht geladen werden. Versuche es erneut oder wähle eine andere Quelle.';

  @override
  String get addToMyLibrary => 'Herunterladen';

  @override
  String get downloadStartedBackground => 'Download im Hintergrund gestartet';

  @override
  String get bookDownloaded => 'Buch wurde heruntergeladen!';

  @override
  String get selectStorageToContinue =>
      'Bitte wählen Sie einen Speicherordner aus, um fortzufahren';

  @override
  String get getStarted => 'Loslegen';

  @override
  String get next => 'Weiter';

  @override
  String get welcomeTitle => 'Willkommen bei OpenlibExtended';

  @override
  String get welcomeSubtitle =>
      'Ihr persönliches Tor zu einer Welt voller Wissen. Lassen Sie uns alles einrichten.';

  @override
  String get whereToStoreBooks => 'Wo sollen Ihre Bücher gespeichert werden?';

  @override
  String get noPathSelected => 'Kein Pfad ausgewählt';

  @override
  String get selectFolder => 'Ordner auswählen';

  @override
  String get storageScanNote =>
      'Wir durchsuchen diesen Ordner nur nach PDF-/EPUB-Dateien. Unterordner werden nicht eingescannt.';

  @override
  String get automaticUpdates => 'Automatische Updates';

  @override
  String get enableAutoUpdates => 'Auto-Updates aktivieren';

  @override
  String get autoUpdatesFdroidNote =>
      'Nicht empfohlen bei Installation über F-Droid (F-Droid verwaltet die Updates).';

  @override
  String get enableBetaUpdatesOnboarding => 'Beta-Updates aktivieren';

  @override
  String get betaUpdatesNote =>
      'Vorabversionen (Beta-Updates) erhalten, wenn verfügbar.';

  @override
  String get supportThisApp => 'Diese App unterstützen';

  @override
  String get sponsorPitch =>
      'Wenn Ihnen diese App gefällt, ziehen Sie in Betracht, die Entwicklung zu unterstützen. So kann ich mehr Zeit in die Verbesserung stecken!';

  @override
  String get sponsorOnGithub => 'Auf GitHub sponsern';

  @override
  String get stayUpdated => 'Auf dem Laufenden bleiben';

  @override
  String get notifyOnComplete =>
      'Benachrichtigung erhalten, wenn Downloads abgeschlossen sind.';

  @override
  String get chooseTheme => 'Design wählen';

  @override
  String get lightThemeShort => 'Hell';

  @override
  String get darkThemeShort => 'Dunkel';

  @override
  String get verifyingAccess => 'Zugriff wird verifiziert';

  @override
  String get done => 'Fertig';

  @override
  String get nothingToRead => 'Nichts auf dieser Seite zu lesen';

  @override
  String get noVoiceAvailable => 'Keine Stimme für das Vorlesen verfügbar';

  @override
  String get pauseReadingAloud => 'Vorlesen anhalten';

  @override
  String get resumeReadingAloud => 'Vorlesen';

  @override
  String get stopReadingAloud => 'Vorlesen beenden';

  @override
  String get speechSpeed => 'Sprechgeschwindigkeit';

  @override
  String get decreaseFontSize => 'Schriftgröße verkleinern';

  @override
  String get increaseFontSize => 'Schriftgröße vergrößern';

  @override
  String get close => 'Schließen';

  @override
  String get sortLibrary => 'Bibliothek sortieren';

  @override
  String get reloadHealthData => 'Gesundheitsdaten neu laden';

  @override
  String addServiceMirror(String title) {
    return '$title-Spiegel hinzufügen';
  }

  @override
  String get deleteMirrorTooltip => 'Spiegel löschen';

  @override
  String get ttsEngineMissing =>
      'Keine Sprachausgabe-Engine gefunden. Installiere eine (z.B. Sprachdienste) in den Systemeinstellungen.';

  @override
  String get previousPage => 'Vorherige Seite';

  @override
  String get nextPage => 'Nächste Seite';

  @override
  String searchingOn(String source) {
    return 'Ergebnisse von $source';
  }

  @override
  String get sourceLibgen => 'LibGen';

  @override
  String get sourceZlib => 'Z-Library';

  @override
  String downloadFrom(String source) {
    return 'Download von $source';
  }

  @override
  String get tryingNextSource =>
      'Keine Ergebnisse, nächste Quelle wird versucht…';

  @override
  String get slowMirrorsSkipped => 'Schnellere Spiegel werden verwendet';

  @override
  String whatsNewTitle(String version) {
    return 'Neu in $version';
  }

  @override
  String get whatsNewIntro =>
      'OpenlibExtended wurde aktualisiert. Das hat sich geändert.';

  @override
  String get whatsNewTabFeatures => 'Neue Funktionen';

  @override
  String get whatsNewTabSources => 'Quellen & Mirror';

  @override
  String get whatsNewProvidersHint =>
      'Dieses Release fügt neue Suchanbieter und Mirror hinzu. Aktualisiere deine Liste, um tote Mirror zu entfernen und die neuen hinzuzufügen; alle drei Suchanbieter werden aktiviert.';

  @override
  String get whatsNewUpdateInstances => 'Mirror-Liste aktualisieren';

  @override
  String get whatsNewInstancesUpdated => 'Mirror-Liste aktualisiert';

  @override
  String get whatsNewContinue => 'Weiter';

  @override
  String get whatsNewFeatureSpeed =>
      'Downloads starten schneller: keine Mirror-Prüfung mehr, schnelle Hosts zuerst, langsame IPFS-Gateways zuletzt.';

  @override
  String get whatsNewFeatureSourceLabels =>
      'Jedes Suchergebnis und jeder Download zeigt jetzt, aus welchem Katalog er stammt.';

  @override
  String get whatsNewFeatureCovers =>
      'Fehlende LibGen-Cover werden von der Detailseite des Buchs geladen.';

  @override
  String get mirrorsTitle => 'Spiegelserver';

  @override
  String get automaticMirrorOrder => 'Automatische Spiegelreihenfolge';

  @override
  String get automaticMirrorOrderSubtitle =>
      'Einfachster Schutz zuerst, dann schnellster erreichbarer Server. Empfohlen.';

  @override
  String get manualMirrorOrderSubtitle =>
      'Manuell: Reihenfolge mit den Pfeilen festlegen.';

  @override
  String get mirrorLibgenSubtitle =>
      'Schnelle Downloads ohne Prüfung, wenn ein Spiegel online ist';

  @override
  String get mirrorZlibSubtitle =>
      'DiamWall-Spiegel werden im Hintergrund gelöst';

  @override
  String get mirrorWelibSubtitle =>
      'Großer Ersatzkatalog (Suche erfordert Browser-Prüfung)';

  @override
  String get mirrorListUpToDate => 'Spiegelliste ist aktuell';

  @override
  String mirrorListUpdatedCount(int count) {
    return 'Spiegelliste aktualisiert: $count Änderung(en)';
  }

  @override
  String get mirrorCatalogUnreachable =>
      'Spiegelverzeichnisse nicht erreichbar – keine Liste verfügbar';

  @override
  String refreshFailed(String error) {
    return 'Aktualisierung fehlgeschlagen: $error';
  }

  @override
  String get noMirrorsReported => 'Keine Spiegel gemeldet';

  @override
  String get noMirrorsReportedSubtitle =>
      'Verzeichnis hat noch keinen Eintrag oder ist nicht erreichbar.';

  @override
  String get couldNotLoadMirrors => 'Spiegel konnten nicht geladen werden';

  @override
  String get reportedDownNeverContacted =>
      'als offline gemeldet – wird übersprungen';

  @override
  String get mirrorFooterNote =>
      'Spiegeladressen stammen aus open-slum.org, open-slum.pages.dev, Awesome-Zlibrary und Ihren angepinnten URLs. Offline- oder blockierte Spiegel werden übersprungen.';

  @override
  String get moveUp => 'Nach oben';

  @override
  String get moveDown => 'Nach unten';

  @override
  String get probeMirrorsTooltip => 'Lokale Erreichbarkeit testen';

  @override
  String get probingMirrors => 'Teste Spiegelverbindungen…';

  @override
  String probeSummary(int reachable, int total) {
    return '$reachable/$total Spiegel lokal erreichbar';
  }

  @override
  String get customPinnedBadge => 'Angepinnt';

  @override
  String get circuitTrippedBadge => 'Abkühlung';

  @override
  String get locallyUnreachableBadge => 'Blockiert';

  @override
  String get protectionDiamwall => 'DiamWall';

  @override
  String get protectionDdosGuard => 'DDoS-Guard';

  @override
  String get protectionCloudflare => 'Cloudflare';

  @override
  String get protectionUnknown => 'Geschützt';

  @override
  String get slumStatusUp => 'ONLINE';

  @override
  String get slumStatusProtected => 'GESCHÜTZT';

  @override
  String get slumStatusDegraded => 'EINGESCHRÄNKT';

  @override
  String get slumStatusDown => 'OFFLINE';

  @override
  String get slumStatusUnknown => 'UNBEKANNT';

  @override
  String get searchHint => 'Suchen';

  @override
  String get filterTypeLabel => 'Typ';

  @override
  String get filterSortLabel => 'Sortieren nach';

  @override
  String get filterFileTypeLabel => 'Dateityp';

  @override
  String get filterLanguageLabel => 'Sprache';

  @override
  String get filterYearLabel => 'Erscheinungsjahr';

  @override
  String get filterAll => 'Alle';

  @override
  String get filterLanguageChinese => '中文 (Chinesisch)';

  @override
  String get syncTraditionalSimplified => 'Kurz/Langzeichen';

  @override
  String get syncTraditionalSimplifiedHint =>
      'Auch nach traditionellen/vereinfachten Zeichen suchen';

  @override
  String get clearFilters => 'Filter zurücksetzen';

  @override
  String get streamingSearching =>
      'Durchsuche aktivierte Quellen gleichzeitig…';

  @override
  String get providerStatusSearching => 'Suche…';

  @override
  String providerStatusResults(int count) {
    return '$count';
  }

  @override
  String get providerStatusFailed => 'Fehler';

  @override
  String providerStatusRateLimited(int seconds) {
    return 'Limit (${seconds}s)';
  }

  @override
  String activeFiltersBar(String summary) {
    return 'Filter: $summary';
  }

  @override
  String get exportBackupTitle => 'Backup exportieren';

  @override
  String get exportBackupSubtitle => 'Daten in eine Datei sichern';

  @override
  String get importBackupTitle => 'Backup importieren';

  @override
  String get importBackupSubtitle => 'Daten aus einer Datei wiederherstellen';

  @override
  String get downloadsHeader => 'Downloads';

  @override
  String get downloadVerify => 'Prüfen';

  @override
  String get downloadStatusQueued => 'Warteschlange';

  @override
  String get downloadStatusFetchingMirrors => 'Lade Spiegel…';

  @override
  String get downloadStatusDownloadingMirrors => 'Suche Spiegel…';

  @override
  String get downloadStatusDownloading => 'Lädt herunter';

  @override
  String get downloadStatusPaused => 'Pausiert';

  @override
  String get downloadStatusVerifying => 'Überprüfe…';

  @override
  String get downloadStatusCompleted => 'Abgeschlossen';

  @override
  String get downloadStatusFailed => 'Fehlgeschlagen';

  @override
  String get downloadStatusCancelled => 'Abgebrochen';

  @override
  String get errorTitleNoInternet => 'Keine Internetverbindung';

  @override
  String get errorTitleCloudflare => 'Zugriff blockiert';

  @override
  String get errorTitleForbidden => 'Zugriff verweigert';

  @override
  String get errorTitleTimeout => 'Zeitüberschreitung';

  @override
  String get errorTitleServerUnavailable => 'Dienst nicht verfügbar';

  @override
  String get errorTitleRateLimited => 'Zu viele Anfragen (429)';

  @override
  String get errorTitleDns => 'DNS-Auflösung fehlgeschlagen';

  @override
  String get errorTitleSsl => 'Sichere Verbindung fehlgeschlagen';

  @override
  String get errorTitleUnknown => 'Etwas ist schiefgelaufen';

  @override
  String errorMsgRateLimited(int seconds) {
    return 'Zu viele Anfragen (HTTP 429). Abkühlzeit: ${seconds}s.';
  }

  @override
  String get errorSolutionRateLimited =>
      '• Warten Sie das Ende der Abkühlzeit ab\n• Wechseln Sie oben zu einer anderen Suchquelle\n• Vermeiden Sie schnelle Wiederholungsanfragen';

  @override
  String get errorSolutionNoInternet =>
      '• WLAN oder mobile Daten prüfen\n• Bei aktivem VPN/Proxy Verbindung überprüfen';

  @override
  String get errorSolutionCloudflare =>
      '• Unten auf „Im Browser verifizieren“ tippen\n• In den Einstellungen einen anderen Spiegel testen';

  @override
  String get errorSolutionTimeout =>
      '• Spiegel in den Einstellungen lokal testen\n• Erreichbaren benutzerdefinierten Spiegel hinzufügen';

  @override
  String get errorSolutionDns =>
      '• Domain in aktuellem Netz evtl. blockiert\n• Spiegel testen oder benutzerdefinierten Spiegel anpinnen';

  @override
  String get suggestedSolutions => 'Lösungsvorschläge';

  @override
  String technicalDetailsLabel(String details) {
    return 'Fehler: $details';
  }

  @override
  String get mirrorAlreadyExists => 'Spiegel mit höchster Priorität angepinnt';

  @override
  String get customMirrorUrlHint =>
      'z.B. z-lib.example.com oder https://mirror.example';

  @override
  String get zlibAccountTitle => 'Z-Library Konto & Kontingent';

  @override
  String get zlibNotSignedIn => 'Z-Library: Gastmodus (zum Anmelden tippen)';

  @override
  String get zlibLoginTitle => 'Bei Z-Library anmelden';

  @override
  String get zlibEmailLabel => 'E-Mail';

  @override
  String get zlibPasswordLabel => 'Passwort';

  @override
  String get zlibSignInButton => 'Anmelden';

  @override
  String get zlibSignOutButton => 'Abmelden';

  @override
  String get zlibWebLoginTab => 'WebView';

  @override
  String get zlibTokenLoginTab => 'Token';

  @override
  String get zlibPasswordLoginTab => 'Passwort';

  @override
  String get zlibUserIdLabel => 'User ID (remix_userid)';

  @override
  String get zlibUserKeyLabel => 'User Key (remix_userkey)';

  @override
  String zlibQuotaSummary(int used, int limit, int remaining) {
    return 'Verbleibend: $remaining / $limit heute ($used genutzt)';
  }

  @override
  String zlibQuotaPremiumSummary(int used, int limit, int remaining) {
    return 'Premium · Verbleibend: $remaining / $limit ($used genutzt)';
  }

  @override
  String get zlibQuotaStaleTag => 'zwischengespeichert';

  @override
  String get zlibQuotaExhaustedHint =>
      'Tageskontingent erschöpft – LibGen nutzen oder auf Reset warten';

  @override
  String get zlibQuotaPending => 'Angemeldet · Tippen zum Aktualisieren';

  @override
  String get zlibLoginSuccess => 'Bei Z-Library angemeldet';

  @override
  String zlibLoginFailed(String error) {
    return 'Anmeldung fehlgeschlagen: $error';
  }

  @override
  String get zlibRefreshQuota => 'Kontingent aktualisieren';

  @override
  String get zlibWebLoginHint =>
      'Melden Sie sich auf einem Spiegel an; Zugangsdaten werden via Android Keystore verschlüsselt gespeichert.';

  @override
  String get zlibWebCheckCookieButton => 'Sitzung jetzt lesen';

  @override
  String get zlibTokenLoginHint =>
      'remix_userid und remix_userkey direkt einfügen. Werden lokal verschlüsselt und nie an CDNs gesendet.';

  @override
  String zlibSignedInAccount(String account) {
    return 'Angemeldet: $account';
  }

  @override
  String zlibRateLimitCooldown(int seconds) {
    return 'Z-Library Pause: noch ${seconds}s';
  }

  @override
  String get refusalTitleLoginRequired => 'Z-Library erfordert Anmeldung';

  @override
  String get refusalTitleDailyLimit => 'Tageslimit erreicht';

  @override
  String get refusalTitleFirewall517 =>
      'Spiegel durch Firewall blockiert (517)';

  @override
  String get refusalTitleRateLimited => 'Zu viele Anfragen (429)';

  @override
  String get refusalActionSignIn => 'Bei Z-Library anmelden';

  @override
  String get refusalActionSwitchLibgen => 'Auf LibGen ohne Limit suchen';

  @override
  String get refusalActionSwitchMirror => 'Spiegel wechseln & testen';

  @override
  String get refusalActionOpenMirrors => 'Spiegel verwalten';

  @override
  String get einkModeTitle => 'E-Ink-Anzeigemodus';

  @override
  String get einkModeSubtitle =>
      'Reinweißer Hintergrund, schwarzer Text und Rahmen, ohne Animationen, seitenweise Listen, 3s Fortschritt';

  @override
  String get reduceAnimationsTitle => 'Animationen reduzieren';

  @override
  String get reduceAnimationsSubtitle =>
      'Seitenübergänge, Ripples und Spinner deaktivieren';

  @override
  String get reduceAnimationsAutoLowRam =>
      'Automatisch aktiviert bei unter 6 GB RAM';

  @override
  String get einkHideCoversTitle => 'Cover im E-Ink-Modus ausblenden';

  @override
  String get einkHideCoversSubtitle =>
      'Cover-Vorschaubilder nur in Listen ausblenden (Details zeigen immer ein Cover)';

  @override
  String get lowSpecModeTitle => 'Low-Spec Performance Mode';

  @override
  String get lowSpecModeSubtitle =>
      'Cap image cache to 10 MB, limit search concurrency, skip startup mirror probing, and disable background WebView';

  @override
  String get lowSpecModeAutoRam =>
      'Enabled automatically for devices under 1.5 GB RAM';

  @override
  String get uiVersionTitle => 'Interface Version';

  @override
  String get uiVersionLite => 'Lite';

  @override
  String get uiVersionFull => 'Full';

  @override
  String get uiVersionLiteOption => 'Lite Mode (E-Ink / Low-RAM)';

  @override
  String get checkForUpdatesSubtitle =>
      'Check GitHub Releases for a newer version';

  @override
  String get checkingForUpdates => 'Checking for updates...';

  @override
  String upToDateMessage(String version) {
    return 'You are already on the latest version ($version)';
  }

  @override
  String newVersionAvailable(String version) {
    return 'New version available: $version';
  }

  @override
  String updateCheckFailed(String error) {
    return 'Failed to check for updates: $error';
  }

  @override
  String get downloadUpdate => 'Open Download Page';

  @override
  String einkPageIndicator(int current, int total) {
    return 'Seite $current / $total';
  }

  @override
  String get einkPrevPage => 'Zurück';

  @override
  String get einkNextPage => 'Weiter';

  @override
  String get einkDownloadedTag => 'Heruntergeladen';

  @override
  String get displayModeSetupTitle => 'Anzeigemodus wählen';

  @override
  String get displayModeColorOption => 'Farb-Smartphone / Tablet';

  @override
  String get displayModeEinkOption => 'E-Ink-Reader';

  @override
  String get useDefaultFolderFallback => 'Standardordner der App verwenden';

  @override
  String get createDownloadsFolderButton =>
      'Berechtigung erteilen & Download/BookFinder erstellen';

  @override
  String get pickOtherFolderButton => 'Anderen Ordner wählen';

  @override
  String get storagePermissionRequired =>
      'Bitte Speicherberechtigung erteilen oder unten einen anderen Ordner wählen.';

  @override
  String get previousStep => 'Zurück';

  @override
  String get storageFolderRequiredHint =>
      'Wählen Sie einen sichtbaren Ordner für Ihre Bücher.';

  @override
  String get storageSelectedSafHint =>
      'Ordnerzugriff über Android SAF dauerhaft gespeichert.';

  @override
  String get probeLocalReachable => 'Erreichbar';

  @override
  String get probeChallengeSolvable => 'Prüfung lösbar';

  @override
  String get probeFirewall517 => 'Firewall (517)';

  @override
  String get manualVerifyBanner =>
      'Bestätige unten die Prüfung. Falls keine automatische Rückkehr erfolgt, tippe auf Fertig.';

  @override
  String get manualVerifyMirrorTooltip => 'Manuelle WebView-Prüfung';

  @override
  String get manualVerifySuccess =>
      'Prüfung abgeschlossen; Spiegel wurde priorisiert.';

  @override
  String get downloadPreparing =>
      'Download-Link wird vorbereitet, bitte warten…';

  @override
  String get downloadPreparingButton => 'Vorbereitung…';

  @override
  String downloadInProgressPercent(int percent) {
    return 'Wird heruntergeladen $percent%';
  }

  @override
  String get downloadAlreadyInProgress =>
      'Dieses Buch wird bereits heruntergeladen';

  @override
  String get fastDownloadStartedBackground =>
      'Schneller Download im Hintergrund gestartet';

  @override
  String get manualDownload => 'Manueller Download';

  @override
  String get emptyDownloadHistory => 'Noch keine heruntergeladenen Bücher';

  @override
  String get noMatchingDownloads => 'Keine Downloads entsprechen deiner Suche';

  @override
  String get openWithReader => 'Mit Lese-App öffnen';

  @override
  String get viewDetails => 'Details anzeigen';

  @override
  String get sortDateNewest => 'Neueste zuerst';

  @override
  String get sortDateOldest => 'Älteste zuerst';

  @override
  String get sortTitleAZ => 'Titel (A-Z)';

  @override
  String get sortTitleZA => 'Titel (Z-A)';

  @override
  String get sortAuthorAZ => 'Autor (A-Z)';

  @override
  String get sortSizeLargest => 'Größe (absteigend)';

  @override
  String get sortSizeSmallest => 'Größe (aufsteigend)';

  @override
  String get bookLanguageLabel => 'Sprache';

  @override
  String get providerStatusChallenge => 'Prüfen';

  @override
  String get providerHaodooSubtitle =>
      'Klassische chinesische Bücher ohne Login (direkte EPUB-Links)';

  @override
  String get providerKgbookSubtitle =>
      'Moderne chinesische Bücher ohne Login (EPUB/PDF direkt)';

  @override
  String downloadWaitingQueueSeconds(int seconds) {
    return 'Warteschlange (${seconds}s)...';
  }

  @override
  String get waitInBackground => 'Im Hintergrund warten';

  @override
  String waitInBackgroundBanner(int seconds) {
    return 'Verifiziert · Warteschlange (~${seconds}s). Sie können im Hintergrund warten.';
  }

  @override
  String get waitInBackgroundBannerUnknown =>
      'Verifiziert · Warte auf Download-Link. Sie können im Hintergrund warten.';

  @override
  String get backgroundWaitResumed => 'Wartezeit läuft im Hintergrund weiter';

  @override
  String downloadQueueWaiting(int seconds) {
    return 'Waiting ${seconds}s — you can keep browsing';
  }

  @override
  String get downloadWaitInBackground => 'Wait in background';

  @override
  String get navRankings => 'Bestenlisten';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get mirrorTestButton => 'Testen';

  @override
  String get mirrorTestTitle => 'Mirror-Test & Knoten';

  @override
  String get sourceDisabledLabel => 'Deaktiviert';

  @override
  String get mirrorStatusReady => 'Verfügbar';

  @override
  String get mirrorStatusOnline => 'Online';

  @override
  String get mirrorStatusUntested => 'Ungetestet';

  @override
  String get mirrorStatusProbing => 'Wird getestet…';

  @override
  String get mirrorStatusRestricted => 'Nicht verfügbar';

  @override
  String mirrorSummaryReachable(int reachable, int total, int latency) {
    return '$reachable/$total erreichbar · ${latency}ms';
  }

  @override
  String mirrorSummaryReachableNoLatency(int reachable, int total) {
    return '$reachable/$total erreichbar';
  }

  @override
  String mirrorSummaryChallenge(int count, int total) {
    return '$count/$total Spiegel erfordern Prüfung';
  }

  @override
  String mirrorSummaryOnline(int count, int total) {
    return '$count/$total Spiegel gelistet';
  }

  @override
  String directSiteReachable(String host, int latency) {
    return 'Direkt · $host · ${latency}ms';
  }

  @override
  String directSiteUntested(String host) {
    return 'Direkt · $host';
  }

  @override
  String directSiteUnreachable(String host) {
    return 'Direkt · $host nicht erreichbar';
  }

  @override
  String get directSourcesSection => 'Direkte chinesische Quellen';

  @override
  String get searchFiltersTitle => 'Suchfilter';

  @override
  String get accountAndDownloadsSection => 'Konto & Downloads';

  @override
  String get descriptionHeading => 'Beschreibung';

  @override
  String get aboutThisEbook => 'Über dieses E-Book';

  @override
  String get runSpeedTest => 'Geschwindigkeitstest';

  @override
  String get allSourcesTab => 'Alle';

  @override
  String get filtersButtonLabel => 'Filter';

  @override
  String filtersActiveCount(int count) {
    return 'Filter ($count)';
  }

  @override
  String get searchPromptEmpty => 'Titel, Autor oder Stichwort eingeben';

  @override
  String noResultsInSource(String source) {
    return 'Keine Ergebnisse von $source';
  }

  @override
  String get showAllResults => 'Alle Ergebnisse anzeigen';

  @override
  String get settingsDownloadsAndReader => 'Downloads & Reader';

  @override
  String get settingsDisplayAndEink => 'Darstellung & E-Ink';

  @override
  String get settingsAboutAndLogs => 'Info & Diagnose';

  @override
  String get mirrorNodesButton => 'Knoten';

  @override
  String probeSingleSourceTooltip(String source) {
    return '$source testen';
  }

  @override
  String get zlibGuestCompact => 'Gast · Zum Anmelden tippen';

  @override
  String zlibQuotaCompact(int remaining, int limit) {
    return 'Verbleibend $remaining/$limit';
  }

  @override
  String get zlibQuotaExhaustedCompact => 'Limit erreicht';

  @override
  String zlibPremiumCompact(int remaining, int limit) {
    return 'Premium · $remaining/$limit';
  }

  @override
  String get zlibSignedInCompact => 'Angemeldet';

  @override
  String get probingShort => 'Teste...';

  @override
  String sourceNodesAvailable(int reachable, int total) {
    return '$reachable/$total Knoten';
  }

  @override
  String get platformWeRead => 'WeRead';

  @override
  String get platformDouban => 'Douban';

  @override
  String get platformFanqie => 'Fanqie';

  @override
  String get copyLink => 'Link kopieren';

  @override
  String get cloudDriveBadge => 'Cloud';

  @override
  String get openYabookWebDownload => 'Auf Yabook öffnen';

  @override
  String get noCoverLabel => 'Kein Cover';

  @override
  String get metaFormatLabel => 'Format';

  @override
  String get metaSizeLabel => 'Größe';

  @override
  String get metaYearLabel => 'Jahr';
}
