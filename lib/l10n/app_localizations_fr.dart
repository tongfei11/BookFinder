// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String readerForFormat(String format) {
    return 'Lecteur $format';
  }

  @override
  String get builtInReader => 'Lecteur intégré';

  @override
  String get askEveryTime => 'Toujours demander';

  @override
  String get systemDefaultReader => 'Application par défaut du système';

  @override
  String get readerSaveFailed =>
      'Impossible d’enregistrer le lecteur. Réessayez.';

  @override
  String get readerLoadFailed =>
      'Impossible de charger le lecteur. Appuyez pour réessayer.';

  @override
  String get readerListFailed => 'Impossible de lister les lecteurs installés.';

  @override
  String get readerListLoading => 'Chargement des lecteurs installés…';

  @override
  String get readerOpenHint => 'Utilisé lorsque vous appuyez sur Ouvrir.';

  @override
  String get readerLoading => 'Chargement du lecteur…';

  @override
  String get readerUnavailable => 'Lecteur indisponible';

  @override
  String get readerOpenFailed =>
      'Impossible d’ouvrir le lecteur sélectionné. Choisissez-en un autre dans les paramètres.';

  @override
  String get noDescriptionAvailable => 'Aucune description disponible';

  @override
  String get searchSource => 'Source de recherche';

  @override
  String get automaticSource => 'Automatique (sources activées)';

  @override
  String get appTitle => 'BookFinder';

  @override
  String get navHome => 'Accueil';

  @override
  String get navSearch => 'Rechercher';

  @override
  String get navMyLibrary => 'Téléchargements';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get cancel => 'Annuler';

  @override
  String get save => 'Enregistrer';

  @override
  String get add => 'Ajouter';

  @override
  String get delete => 'Supprimer';

  @override
  String get retry => 'Réessayer';

  @override
  String get advancedSearch => 'Recherche avancée';

  @override
  String get author => 'Auteur';

  @override
  String get publisher => 'Éditeur';

  @override
  String get searchLibraryHint =>
      'Rechercher dans les téléchargements (titre, auteur, format)';

  @override
  String get newCollection => 'Nouvelle collection';

  @override
  String get noResultsFound => 'Aucun résultat trouvé';

  @override
  String resultsFor(String query) {
    return 'Résultats pour « $query »';
  }

  @override
  String get followSystem => 'Suivre le système';

  @override
  String get lightTheme => 'Thème clair';

  @override
  String get darkTheme => 'Thème sombre';

  @override
  String get languageSetting => 'Langue';

  @override
  String get systemLanguage => 'Langue du système';

  @override
  String get enableNotifications => 'Activer les notifications';

  @override
  String get notificationsExplanation =>
      'OpenlibExtended a besoin de l\'autorisation de notification pour afficher la progression des téléchargements en arrière-plan. Vous pouvez ainsi suivre vos téléchargements de livres même lorsque l\'application est réduite.';

  @override
  String get maybeLater => 'Peut-être plus tard';

  @override
  String get enable => 'Activer';

  @override
  String get statusUnread => 'Non lu';

  @override
  String get statusInProgress => 'En cours';

  @override
  String get statusCompleted => 'Terminé';

  @override
  String get collectionNameHint => 'ex. Favoris, Science-fiction';

  @override
  String get manageCollectionsHint =>
      'Appuyez longuement sur un livre pour gérer ses collections';

  @override
  String get results => 'Résultats';

  @override
  String get loading => 'Chargement...';

  @override
  String get unknown => 'Inconnu';

  @override
  String get about => 'À propos';

  @override
  String get aboutDescription =>
      'Une application open-source pour rechercher et télécharger des livres numériques depuis plusieurs sources.';

  @override
  String get aboutForkNote =>
      'Version forkée maintenue par warreth pour un usage personnel et des mises à jour communautaires.';

  @override
  String get aboutOriginalNote =>
      'Application originale de dstark5 (https://github.com/dstark5/Openlib).';

  @override
  String get version => 'Version';

  @override
  String get github => 'Github';

  @override
  String get thisForkByWarreth => 'Ce fork (par warreth)';

  @override
  String get reportAnIssue => 'Signaler un problème';

  @override
  String get originalProject => 'Projet original (par dstark5)';

  @override
  String get licence => 'Licence';

  @override
  String get gplLicense => 'Licence GPL v3.0';

  @override
  String couldNotLaunch(String url) {
    return 'Impossible d\'ouvrir $url';
  }

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get searchProvidersSection => 'Sources de recherche';

  @override
  String get libraryInstancesSection => 'Bibliothèque et instances';

  @override
  String get appearanceSection => 'Apparence';

  @override
  String get generalSection => 'Général';

  @override
  String get readerSection => 'Lecteur';

  @override
  String get advancedSection => 'Avancé';

  @override
  String get backupSection => 'Sauvegarde';

  @override
  String get updatesSection => 'Mises à jour';

  @override
  String get aboutSection => 'À propos';

  @override
  String get archiveInstance => 'Instance d\'archive';

  @override
  String get mirrorsAndProviders => 'Miroirs et sources';

  @override
  String get fontSizeTitle => 'Taille de police';

  @override
  String scaleValue(String value) {
    return 'Échelle : ${value}x';
  }

  @override
  String get preview => 'Aperçu';

  @override
  String get storageLocation => 'Emplacement de stockage';

  @override
  String get openPdfExternally => 'Ouvrir les PDF à l\'extérieur';

  @override
  String get useDefaultPdfViewer => 'Utiliser votre lecteur PDF par défaut';

  @override
  String get openEpubExternally => 'Ouvrir les EPUB à l\'extérieur';

  @override
  String get useDefaultEpubReader => 'Utiliser votre lecteur EPUB par défaut';

  @override
  String get manualDownloadButton => 'Bouton de téléchargement manuel';

  @override
  String get backgroundVerification => 'Vérifier en arrière-plan';

  @override
  String get backgroundVerificationHint =>
      'Résout les vérifications DDoS de façon invisible. Échoue sur certains appareils - désactivez-le pour vérifier dans une fenêtre visible';

  @override
  String get backgroundVerificationFix =>
      'Si la vérification échoue sans arrêt, désactivez « Vérifier en arrière-plan » dans les paramètres - certains appareils ne peuvent pas résoudre les vérifications de façon invisible.';

  @override
  String get showManualDownloadHint =>
      'Afficher le bouton pour lancer les téléchargements manuellement';

  @override
  String get aboutOpenlib => 'À propos d\'OpenlibExtended';

  @override
  String get redoOnboarding => 'Refaire l\'introduction';

  @override
  String get resetAppSetup => 'Réinitialiser la configuration et recommencer';

  @override
  String get exportLogs => 'Exporter les journaux';

  @override
  String get shareDiagnosticLogs =>
      'Partager les journaux de diagnostic (5 dernières min.)';

  @override
  String failedExportLogs(String error) {
    return 'Échec de l\'export des journaux : $error';
  }

  @override
  String get instanceChanged => 'Instance modifiée avec succès';

  @override
  String rankingFailed(String error) {
    return 'Échec du classement : $error';
  }

  @override
  String get autoRankInstances => 'Classement automatique des instances';

  @override
  String get sortBySpeedOnStartup =>
      'Trier automatiquement par vitesse au démarrage';

  @override
  String get rankInstancesNow => 'Classer les instances maintenant';

  @override
  String onLatestVersion(String version) {
    return 'Vous utilisez la dernière version ($version)';
  }

  @override
  String failedCheckUpdates(String error) {
    return 'Échec de la vérification des mises à jour : $error';
  }

  @override
  String get includeBetaUpdates => 'Inclure les versions bêta';

  @override
  String get getPreReleaseVersions => 'Recevoir les préversions';

  @override
  String get checkForUpdates => 'Vérifier les mises à jour';

  @override
  String get backupSaved => 'Sauvegarde enregistrée';

  @override
  String failedExportBackup(String error) {
    return 'Échec de l\'export de la sauvegarde : $error';
  }

  @override
  String get backupRestored => 'Sauvegarde restaurée';

  @override
  String failedImportBackup(String error) {
    return 'Échec de l\'import de la sauvegarde : $error';
  }

  @override
  String get atLeastOneSource =>
      'Au moins une source de recherche est nécessaire';

  @override
  String rankedFastest(String name, String time) {
    return 'Classé ! Plus rapide : $name (${time}ms)';
  }

  @override
  String get rankingComplete => 'Classement terminé';

  @override
  String get providerLibgenCatalog =>
      'Téléchargements rapides et directs - recherché en premier';

  @override
  String get providerZlibMirrors =>
      'Les miroirs tournent ; connexion parfois requise';

  @override
  String get themeTitle => 'Thème';

  @override
  String get saveBackupTitle => 'Enregistrer la sauvegarde';

  @override
  String get pickBackupFile => 'Choisir un fichier de sauvegarde';

  @override
  String get notABackup =>
      'Ce fichier n\'est pas une sauvegarde OpenlibExtended';

  @override
  String get mirrorsTestedRanked => 'Miroirs testés et classés par vitesse';

  @override
  String testingFailed(String error) {
    return 'Échec du test : $error';
  }

  @override
  String get addCustomMirror => 'Ajouter un miroir personnalisé';

  @override
  String get nameLabel => 'Nom';

  @override
  String get nameHint => 'ex. Mon miroir LibGen';

  @override
  String get serviceLabel => 'Service';

  @override
  String get urlLabel => 'URL';

  @override
  String get urlHint => 'https://example.com';

  @override
  String get pleaseFillAllFields => 'Veuillez remplir tous les champs';

  @override
  String get enterValidUrl =>
      'Veuillez saisir une URL valide avec http:// ou https://';

  @override
  String get mirrorAdded => 'Miroir ajouté avec succès';

  @override
  String get deleteMirror => 'Supprimer le miroir';

  @override
  String deleteMirrorConfirm(String name) {
    return 'Voulez-vous vraiment supprimer « $name » ?';
  }

  @override
  String get mirrorDeleted => 'Miroir supprimé';

  @override
  String get cannotDeleteDefaultMirrors =>
      'Impossible de supprimer les miroirs par défaut';

  @override
  String get manageMirrors => 'Gérer les miroirs';

  @override
  String get noMirrorsAvailable => 'Aucun miroir disponible';

  @override
  String errorLabel(String error) {
    return 'Erreur : $error';
  }

  @override
  String get addMirror => 'Ajouter un miroir';

  @override
  String get testRankMirrors => 'Tester et classer les miroirs par vitesse';

  @override
  String get unreachable => 'inaccessible';

  @override
  String get open => 'Ouvrir';

  @override
  String get unableToOpenFile => 'Impossible d\'ouvrir le fichier !';

  @override
  String get openInSite => 'Ouvrir sur le site';

  @override
  String get bookDeleted => 'Livre supprimé !';

  @override
  String get deleteBook => 'Supprimer le livre';

  @override
  String get deletePermanentWarning =>
      'Cette action est définitive et ne peut pas être annulée';

  @override
  String get tryAgain => 'Réessayer';

  @override
  String get showBlockedContent => 'Afficher le contenu de la page bloquée';

  @override
  String get verifyInBrowser => 'Vérifier dans le navigateur';

  @override
  String get manualVerificationRequired => 'Vérification manuelle requise';

  @override
  String get systemBrowser => 'Navigateur système';

  @override
  String get embeddedBrowser => 'Navigateur intégré';

  @override
  String get unableToOpenVerification =>
      'Impossible d\'ouvrir la page de vérification - aucune URL disponible';

  @override
  String get blockedPageContent => 'Contenu de la page bloquée';

  @override
  String get copiedToClipboard => 'Copié dans le presse-papiers';

  @override
  String get gotIt => 'Compris !';

  @override
  String get copy => 'Copier';

  @override
  String get tryUsingVpn => 'Essayez d\'utiliser un VPN';

  @override
  String get trending => 'Tendances';

  @override
  String get genres => 'Genres';

  @override
  String get copiedBookPath => 'Chemin du livre copié dans le presse-papiers';

  @override
  String get pauseDownload => 'Mettre le téléchargement en pause';

  @override
  String get resumeDownload => 'Reprendre le téléchargement';

  @override
  String get cancelDownload => 'Annuler le téléchargement';

  @override
  String get copiedBookLink => 'Lien du livre copié dans le presse-papiers';

  @override
  String get noMirrors => 'Aucun miroir disponible !';

  @override
  String get downloadLinksFailed =>
      'Impossible de récupérer les liens de téléchargement. Réessayez ou choisissez une autre source.';

  @override
  String get addToMyLibrary => 'Télécharger';

  @override
  String get downloadStartedBackground =>
      'Téléchargement lancé en arrière-plan';

  @override
  String get bookDownloaded => 'Livre téléchargé !';

  @override
  String get selectStorageToContinue =>
      'Veuillez sélectionner un dossier de stockage pour continuer';

  @override
  String get getStarted => 'Commencer';

  @override
  String get next => 'Suivant';

  @override
  String get welcomeTitle => 'Bienvenue sur OpenlibExtended';

  @override
  String get welcomeSubtitle =>
      'Votre porte d\'entrée personnelle vers un monde de connaissances. Préparons tout.';

  @override
  String get whereToStoreBooks => 'Où devons-nous stocker vos livres ?';

  @override
  String get noPathSelected => 'Aucun chemin sélectionné';

  @override
  String get selectFolder => 'Choisir un dossier';

  @override
  String get storageScanNote =>
      'Nous ne chercherons que des fichiers PDF/EPUB dans ce dossier. Aucun scan récursif des sous-dossiers.';

  @override
  String get automaticUpdates => 'Mises à jour automatiques';

  @override
  String get enableAutoUpdates => 'Activer les mises à jour automatiques';

  @override
  String get autoUpdatesFdroidNote =>
      'Déconseillé si vous avez installé via F-Droid (F-Droid gère les mises à jour).';

  @override
  String get enableBetaUpdatesOnboarding => 'Activer les versions bêta';

  @override
  String get betaUpdatesNote =>
      'Recevoir les préversions (bêta) quand elles sont disponibles.';

  @override
  String get supportThisApp => 'Soutenir cette application';

  @override
  String get sponsorPitch =>
      'Si vous aimez cette application, pensez à soutenir son développement. Cela m\'aide à y consacrer plus de temps !';

  @override
  String get sponsorOnGithub => 'Sponsoriser sur GitHub';

  @override
  String get stayUpdated => 'Rester informé';

  @override
  String get notifyOnComplete =>
      'Être notifié lorsque les téléchargements se terminent.';

  @override
  String get chooseTheme => 'Choisir un thème';

  @override
  String get lightThemeShort => 'Clair';

  @override
  String get darkThemeShort => 'Sombre';

  @override
  String get verifyingAccess => 'Vérification de l\'accès';

  @override
  String get done => 'Terminé';

  @override
  String get nothingToRead => 'Rien à lire sur cette page';

  @override
  String get noVoiceAvailable =>
      'Aucune voix disponible pour la lecture à voix haute';

  @override
  String get pauseReadingAloud => 'Mettre la lecture en pause';

  @override
  String get resumeReadingAloud => 'Lire à voix haute';

  @override
  String get stopReadingAloud => 'Arrêter la lecture';

  @override
  String get speechSpeed => 'Vitesse de la voix';

  @override
  String get decreaseFontSize => 'Réduire la taille de police';

  @override
  String get increaseFontSize => 'Augmenter la taille de police';

  @override
  String get close => 'Fermer';

  @override
  String get sortLibrary => 'Trier la bibliothèque';

  @override
  String get reloadHealthData => 'Recharger les données de santé';

  @override
  String addServiceMirror(String title) {
    return 'Ajouter un miroir $title';
  }

  @override
  String get deleteMirrorTooltip => 'Supprimer le miroir';

  @override
  String get ttsEngineMissing =>
      'Aucun moteur de synthèse vocale trouvé. Installez-en un (ex. Services vocaux) dans les paramètres système.';

  @override
  String get previousPage => 'Page précédente';

  @override
  String get nextPage => 'Page suivante';

  @override
  String searchingOn(String source) {
    return 'Résultats de $source';
  }

  @override
  String get sourceLibgen => 'LibGen';

  @override
  String get sourceZlib => 'Z-Library';

  @override
  String downloadFrom(String source) {
    return 'Téléchargement depuis $source';
  }

  @override
  String get tryingNextSource =>
      'Aucun résultat ici, essai de la source suivante…';

  @override
  String get slowMirrorsSkipped => 'Utilisation de miroirs plus rapides';

  @override
  String whatsNewTitle(String version) {
    return 'Nouveautés de $version';
  }

  @override
  String get whatsNewIntro =>
      'OpenlibExtended a été mis à jour. Voici ce qui a changé.';

  @override
  String get whatsNewTabFeatures => 'Nouvelles fonctionnalités';

  @override
  String get whatsNewTabSources => 'Sources et miroirs';

  @override
  String get whatsNewProvidersHint =>
      'Cette version ajoute de nouveaux fournisseurs de recherche et de nouveaux miroirs. Mettez à jour votre liste pour supprimer les miroirs morts et ajouter les nouveaux ; les trois fournisseurs seront activés.';

  @override
  String get whatsNewUpdateInstances => 'Mettre à jour la liste des miroirs';

  @override
  String get whatsNewInstancesUpdated => 'Liste des miroirs mise à jour';

  @override
  String get whatsNewContinue => 'Continuer';

  @override
  String get whatsNewFeatureSpeed =>
      'Les téléchargements démarrent plus vite : plus de sondage des miroirs, serveurs rapides d\'abord, passerelles IPFS lentes en dernier.';

  @override
  String get whatsNewFeatureSourceLabels =>
      'Chaque résultat de recherche et chaque téléchargement indique maintenant son catalogue d\'origine.';

  @override
  String get whatsNewFeatureCovers =>
      'Les couvertures LibGen manquantes sont récupérées depuis la page détaillée du livre.';

  @override
  String get mirrorsTitle => 'Miroirs';

  @override
  String get automaticMirrorOrder => 'Ordre automatique des miroirs';

  @override
  String get automaticMirrorOrderSubtitle =>
      'Protection la plus simple d’abord, puis miroir joignable le plus rapide. Recommandé.';

  @override
  String get manualMirrorOrderSubtitle =>
      'Manuel : utilisez les flèches pour définir votre ordre.';

  @override
  String get mirrorLibgenSubtitle =>
      'Téléchargements rapides sans vérification lorsqu’un miroir est actif';

  @override
  String get mirrorZlibSubtitle =>
      'Les miroirs DiamWall sont résolus automatiquement';

  @override
  String get mirrorWelibSubtitle =>
      'Grand catalogue de secours (captcha requis pour la recherche)';

  @override
  String get mirrorListUpToDate => 'La liste des miroirs est à jour';

  @override
  String mirrorListUpdatedCount(int count) {
    return 'Liste mise à jour : $count changement(s)';
  }

  @override
  String get mirrorCatalogUnreachable => 'Annuaires de miroirs injoignables';

  @override
  String refreshFailed(String error) {
    return 'Échec de l’actualisation : $error';
  }

  @override
  String get noMirrorsReported => 'Aucun miroir signalé';

  @override
  String get noMirrorsReportedSubtitle => 'L’annuaire est vide ou injoignable.';

  @override
  String get couldNotLoadMirrors => 'Impossible de charger les miroirs';

  @override
  String get reportedDownNeverContacted => 'hors ligne · ignoré';

  @override
  String get mirrorFooterNote =>
      'Miroirs issus d’open-slum.org, open-slum.pages.dev, Awesome-Zlibrary et vos miroirs épinglés.';

  @override
  String get moveUp => 'Monter';

  @override
  String get moveDown => 'Descendre';

  @override
  String get probeMirrorsTooltip => 'Tester la connectivité locale';

  @override
  String get probingMirrors => 'Test de connectivité des miroirs…';

  @override
  String probeSummary(int reachable, int total) {
    return '$reachable/$total miroirs joignables localement';
  }

  @override
  String get customPinnedBadge => 'Épinglé';

  @override
  String get circuitTrippedBadge => 'En pause';

  @override
  String get locallyUnreachableBadge => 'Bloqué';

  @override
  String get protectionDiamwall => 'DiamWall';

  @override
  String get protectionDdosGuard => 'DDoS-Guard';

  @override
  String get protectionCloudflare => 'Cloudflare';

  @override
  String get protectionUnknown => 'Protégé';

  @override
  String get slumStatusUp => 'ACTIF';

  @override
  String get slumStatusProtected => 'PROTÉGÉ';

  @override
  String get slumStatusDegraded => 'DÉGRADÉ';

  @override
  String get slumStatusDown => 'HORS LIGNE';

  @override
  String get slumStatusUnknown => 'INCONNU';

  @override
  String get searchHint => 'Rechercher';

  @override
  String get filterTypeLabel => 'Type';

  @override
  String get filterSortLabel => 'Trier par';

  @override
  String get filterFileTypeLabel => 'Format';

  @override
  String get filterLanguageLabel => 'Langue';

  @override
  String get filterYearLabel => 'Année de publication';

  @override
  String get filterAll => 'Tous';

  @override
  String get filterLanguageChinese => '中文 (Chinois)';

  @override
  String get syncTraditionalSimplified => 'Simp/Trad';

  @override
  String get syncTraditionalSimplifiedHint =>
      'Rechercher aussi les variantes simplifiées/traditionnelles';

  @override
  String get clearFilters => 'Effacer les filtres';

  @override
  String get streamingSearching =>
      'Recherche simultanée sur les sources activées…';

  @override
  String get providerStatusSearching => 'Recherche';

  @override
  String providerStatusResults(int count) {
    return '$count';
  }

  @override
  String get providerStatusFailed => 'Échec';

  @override
  String providerStatusRateLimited(int seconds) {
    return 'Limite (${seconds}s)';
  }

  @override
  String activeFiltersBar(String summary) {
    return 'Filtres : $summary';
  }

  @override
  String get exportBackupTitle => 'Exporter la sauvegarde';

  @override
  String get exportBackupSubtitle => 'Enregistrer les données dans un fichier';

  @override
  String get importBackupTitle => 'Importer la sauvegarde';

  @override
  String get importBackupSubtitle => 'Restaurer depuis un fichier';

  @override
  String get downloadsHeader => 'Téléchargements';

  @override
  String get downloadVerify => 'Vérifier';

  @override
  String get downloadStatusQueued => 'En attente';

  @override
  String get downloadStatusFetchingMirrors => 'Recherche de miroirs…';

  @override
  String get downloadStatusDownloadingMirrors => 'Résolution du lien…';

  @override
  String get downloadStatusDownloading => 'Téléchargement';

  @override
  String get downloadStatusPaused => 'En pause';

  @override
  String get downloadStatusVerifying => 'Vérification';

  @override
  String get downloadStatusCompleted => 'Terminé';

  @override
  String get downloadStatusFailed => 'Échec';

  @override
  String get downloadStatusCancelled => 'Annulé';

  @override
  String get errorTitleNoInternet => 'Aucune connexion Internet';

  @override
  String get errorTitleCloudflare => 'Accès bloqué';

  @override
  String get errorTitleForbidden => 'Accès interdit';

  @override
  String get errorTitleTimeout => 'Délai dépassé';

  @override
  String get errorTitleServerUnavailable => 'Service indisponible';

  @override
  String get errorTitleRateLimited => 'Trop de requêtes (429)';

  @override
  String get errorTitleDns => 'Échec de résolution DNS';

  @override
  String get errorTitleSsl => 'Échec de connexion sécurisée';

  @override
  String get errorTitleUnknown => 'Une erreur est survenue';

  @override
  String errorMsgRateLimited(int seconds) {
    return 'Trop de requêtes (HTTP 429). Pause de ${seconds}s.';
  }

  @override
  String get errorSolutionRateLimited =>
      '• Attendez la fin du délai\n• Essayez une autre source ci-dessus\n• Évitez les recherches répétées rapides';

  @override
  String get errorSolutionNoInternet =>
      '• Vérifiez le Wi-Fi ou les données mobiles\n• Vérifiez votre proxy/VPN s’il est actif';

  @override
  String get errorSolutionCloudflare =>
      '• Appuyez sur Vérifier dans le navigateur ci-dessous\n• Changez de miroir dans Paramètres > Miroirs';

  @override
  String get errorSolutionTimeout =>
      '• Testez les miroirs dans Paramètres > Miroirs\n• Ajoutez un miroir personnalisé accessible';

  @override
  String get errorSolutionDns =>
      '• Domaine peut-être bloqué sur ce réseau\n• Testez les miroirs ou ajoutez un miroir personnalisé';

  @override
  String get suggestedSolutions => 'Solutions suggérées';

  @override
  String technicalDetailsLabel(String details) {
    return 'Erreur : $details';
  }

  @override
  String get mirrorAlreadyExists => 'Miroir épinglé en priorité maximale';

  @override
  String get customMirrorUrlHint =>
      'ex. z-lib.example.com ou https://mirror.example';

  @override
  String get zlibAccountTitle => 'Compte & quota Z-Library';

  @override
  String get zlibNotSignedIn =>
      'Z-Library : mode invité (appuyer pour se connecter)';

  @override
  String get zlibLoginTitle => 'Connexion à Z-Library';

  @override
  String get zlibEmailLabel => 'E-mail';

  @override
  String get zlibPasswordLabel => 'Mot de passe';

  @override
  String get zlibSignInButton => 'Se connecter';

  @override
  String get zlibSignOutButton => 'Déconnexion';

  @override
  String get zlibWebLoginTab => 'WebView';

  @override
  String get zlibTokenLoginTab => 'Jeton';

  @override
  String get zlibPasswordLoginTab => 'Mot de passe';

  @override
  String get zlibUserIdLabel => 'User ID (remix_userid)';

  @override
  String get zlibUserKeyLabel => 'User Key (remix_userkey)';

  @override
  String zlibQuotaSummary(int used, int limit, int remaining) {
    return 'Restant : $remaining / $limit aujourd’hui (utilisés $used)';
  }

  @override
  String zlibQuotaPremiumSummary(int used, int limit, int remaining) {
    return 'Premium · Restant : $remaining / $limit (utilisés $used)';
  }

  @override
  String get zlibQuotaStaleTag => 'en cache';

  @override
  String get zlibQuotaExhaustedHint =>
      'Quota quotidien épuisé — essayez LibGen ou attendez la réinitialisation';

  @override
  String get zlibQuotaPending => 'Connecté · Appuyer pour actualiser le quota';

  @override
  String get zlibLoginSuccess => 'Connecté à Z-Library';

  @override
  String zlibLoginFailed(String error) {
    return 'Échec de connexion : $error';
  }

  @override
  String get zlibRefreshQuota => 'Actualiser le quota';

  @override
  String get zlibWebLoginHint =>
      'Connectez-vous ci-dessous ; les identifiants sont chiffrés via Android Keystore.';

  @override
  String get zlibWebCheckCookieButton => 'Lire la session maintenant';

  @override
  String get zlibTokenLoginHint =>
      'Collez remix_userid et remix_userkey. Stockés chiffrés localement.';

  @override
  String zlibSignedInAccount(String account) {
    return 'Connecté : $account';
  }

  @override
  String zlibRateLimitCooldown(int seconds) {
    return 'Pause Z-Library : ${seconds}s';
  }

  @override
  String get refusalTitleLoginRequired => 'Connexion Z-Library requise';

  @override
  String get refusalTitleDailyLimit => 'Quota quotidien atteint';

  @override
  String get refusalTitleFirewall517 => 'Miroir bloqué par pare-feu (517)';

  @override
  String get refusalTitleRateLimited => 'Trop de requêtes (429)';

  @override
  String get refusalActionSignIn => 'Se connecter à Z-Library';

  @override
  String get refusalActionSwitchLibgen => 'Chercher sur LibGen sans quota';

  @override
  String get refusalActionSwitchMirror => 'Changer et tester les miroirs';

  @override
  String get refusalActionOpenMirrors => 'Gérer les miroirs';

  @override
  String get einkModeTitle => 'Mode écran E-Ink';

  @override
  String get einkModeSubtitle =>
      'Fond blanc pur, texte et bordures noirs, sans animations, listes paginées, progression 3s';

  @override
  String get reduceAnimationsTitle => 'Réduire les animations';

  @override
  String get reduceAnimationsSubtitle =>
      'Désactive les transitions et indicateurs animés';

  @override
  String get reduceAnimationsAutoLowRam =>
      'Activé automatiquement sous 6 Go de RAM';

  @override
  String get einkHideCoversTitle => 'Masquer les couvertures en mode E-Ink';

  @override
  String get einkHideCoversSubtitle =>
      'Masquer les miniatures uniquement dans les listes (les détails affichent toujours la couverture)';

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
    return 'Page $current / $total';
  }

  @override
  String get einkPrevPage => 'Préc.';

  @override
  String get einkNextPage => 'Suiv.';

  @override
  String get einkDownloadedTag => 'Téléchargé';

  @override
  String get displayModeSetupTitle => 'Choisir le mode d’affichage';

  @override
  String get displayModeColorOption => 'Smartphone / Tablette couleur';

  @override
  String get displayModeEinkOption => 'Liseuse E-Ink';

  @override
  String get useDefaultFolderFallback => 'Utiliser le dossier par défaut';

  @override
  String get createDownloadsFolderButton =>
      'Autoriser et créer Download/BookFinder';

  @override
  String get pickOtherFolderButton => 'Choisir un autre dossier';

  @override
  String get storagePermissionRequired =>
      'Veuillez accorder l\'accès au stockage ou choisir un autre dossier ci-dessous.';

  @override
  String get previousStep => 'Précédent';

  @override
  String get storageFolderRequiredHint =>
      'Choisissez un dossier visible pour vos livres.';

  @override
  String get storageSelectedSafHint =>
      'Accès persistant enregistré via Android SAF.';

  @override
  String get probeLocalReachable => 'Accessible';

  @override
  String get probeChallengeSolvable => 'Défi résoluble';

  @override
  String get probeFirewall517 => 'Pare-feu (517)';

  @override
  String get manualVerifyBanner =>
      'Complétez la vérification ci-dessous. Sans retour automatique après validation, appuyez sur Terminé.';

  @override
  String get manualVerifyMirrorTooltip => 'Vérification manuelle WebView';

  @override
  String get manualVerifySuccess =>
      'Vérification terminée ; le miroir a été placé en priorité.';

  @override
  String get downloadPreparing =>
      'Préparation du lien de téléchargement, veuillez patienter…';

  @override
  String get downloadPreparingButton => 'Préparation…';

  @override
  String downloadInProgressPercent(int percent) {
    return 'Téléchargement $percent%';
  }

  @override
  String get downloadAlreadyInProgress =>
      'Ce livre est déjà en cours de téléchargement';

  @override
  String get fastDownloadStartedBackground =>
      'Téléchargement rapide lancé en arrière-plan';

  @override
  String get manualDownload => 'Téléchargement manuel';

  @override
  String get emptyDownloadHistory => 'Aucun livre téléchargé pour le moment';

  @override
  String get noMatchingDownloads =>
      'Aucun téléchargement ne correspond à votre recherche';

  @override
  String get openWithReader => 'Ouvrir avec le lecteur';

  @override
  String get viewDetails => 'Voir les détails';

  @override
  String get sortDateNewest => 'Plus récents d\'abord';

  @override
  String get sortDateOldest => 'Plus anciens d\'abord';

  @override
  String get sortTitleAZ => 'Titre (A-Z)';

  @override
  String get sortTitleZA => 'Titre (Z-A)';

  @override
  String get sortAuthorAZ => 'Auteur (A-Z)';

  @override
  String get sortSizeLargest => 'Taille (décroissante)';

  @override
  String get sortSizeSmallest => 'Taille (croissante)';

  @override
  String get bookLanguageLabel => 'Langue';

  @override
  String get providerStatusChallenge => 'Vérifier';

  @override
  String get providerHaodooSubtitle =>
      'Classiques chinois gratuits sans connexion (EPUB direct)';

  @override
  String get providerKgbookSubtitle =>
      'Livres chinois modernes sans connexion (EPUB/PDF direct)';

  @override
  String downloadWaitingQueueSeconds(int seconds) {
    return 'En file d\'attente (${seconds}s)...';
  }

  @override
  String get waitInBackground => 'Attendre en arrière-plan';

  @override
  String waitInBackgroundBanner(int seconds) {
    return 'Vérifié · File d\'attente (~${seconds}s). Vous pouvez attendre en arrière-plan.';
  }

  @override
  String get waitInBackgroundBannerUnknown =>
      'Vérifié · En attente du lien. Vous pouvez attendre en arrière-plan.';

  @override
  String get backgroundWaitResumed => 'Attente poursuivie en arrière-plan';

  @override
  String downloadQueueWaiting(int seconds) {
    return 'Waiting ${seconds}s — you can keep browsing';
  }

  @override
  String get downloadWaitInBackground => 'Wait in background';

  @override
  String get navRankings => 'Classements';

  @override
  String get edit => 'Modifier';

  @override
  String get mirrorTestButton => 'Tester';

  @override
  String get mirrorTestTitle => 'Test des miroirs et nœuds';

  @override
  String get sourceDisabledLabel => 'Désactivé';

  @override
  String get mirrorStatusReady => 'Disponible';

  @override
  String get mirrorStatusOnline => 'En ligne';

  @override
  String get mirrorStatusUntested => 'Non testé';

  @override
  String get mirrorStatusProbing => 'Test en cours…';

  @override
  String get mirrorStatusRestricted => 'Indisponible';

  @override
  String mirrorSummaryReachable(int reachable, int total, int latency) {
    return '$reachable/$total joignables · ${latency}ms';
  }

  @override
  String mirrorSummaryReachableNoLatency(int reachable, int total) {
    return '$reachable/$total joignables';
  }

  @override
  String mirrorSummaryChallenge(int count, int total) {
    return '$count/$total miroirs nécessitent une vérification';
  }

  @override
  String mirrorSummaryOnline(int count, int total) {
    return '$count/$total miroirs en ligne';
  }

  @override
  String directSiteReachable(String host, int latency) {
    return 'Direct · $host · ${latency}ms';
  }

  @override
  String directSiteUntested(String host) {
    return 'Site direct · $host';
  }

  @override
  String directSiteUnreachable(String host) {
    return 'Direct · $host inaccessible';
  }

  @override
  String get directSourcesSection => 'Sources chinoises directes';

  @override
  String get searchFiltersTitle => 'Filtres de recherche';

  @override
  String get accountAndDownloadsSection => 'Compte et téléchargements';

  @override
  String get descriptionHeading => 'Description';

  @override
  String get aboutThisEbook => 'À propos de cet ebook';

  @override
  String get runSpeedTest => 'Lancer le test';

  @override
  String get allSourcesTab => 'Tous';

  @override
  String get filtersButtonLabel => 'Filtres';

  @override
  String filtersActiveCount(int count) {
    return 'Filtres ($count)';
  }

  @override
  String get searchPromptEmpty => 'Entrez un titre, auteur ou mot-clé';

  @override
  String noResultsInSource(String source) {
    return 'Aucun résultat sur $source';
  }

  @override
  String get showAllResults => 'Afficher tous les résultats';

  @override
  String get settingsDownloadsAndReader => 'Téléchargements et lecteur';

  @override
  String get settingsDisplayAndEink => 'Apparence et E-Ink';

  @override
  String get settingsAboutAndLogs => 'À propos et diagnostic';

  @override
  String get mirrorNodesButton => 'Nœuds';

  @override
  String probeSingleSourceTooltip(String source) {
    return 'Tester $source';
  }

  @override
  String get zlibGuestCompact => 'Invité · Appuyer pour se connecter';

  @override
  String zlibQuotaCompact(int remaining, int limit) {
    return 'Restant $remaining/$limit';
  }

  @override
  String get zlibQuotaExhaustedCompact => 'Limite atteinte';

  @override
  String zlibPremiumCompact(int remaining, int limit) {
    return 'Premium · $remaining/$limit';
  }

  @override
  String get zlibSignedInCompact => 'Connecté';

  @override
  String get probingShort => 'Test...';

  @override
  String sourceNodesAvailable(int reachable, int total) {
    return '$reachable/$total nœuds';
  }

  @override
  String get platformWeRead => 'WeRead';

  @override
  String get platformDouban => 'Douban';

  @override
  String get platformFanqie => 'Fanqie';

  @override
  String get copyLink => 'Copier le lien';

  @override
  String get cloudDriveBadge => 'Cloud';

  @override
  String get openYabookWebDownload => 'Ouvrir sur Yabook';

  @override
  String get noCoverLabel => 'Sans couverture';

  @override
  String get metaFormatLabel => 'Format';

  @override
  String get metaSizeLabel => 'Taille';

  @override
  String get metaYearLabel => 'Année';
}
