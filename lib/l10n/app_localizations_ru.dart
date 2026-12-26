// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String readerForFormat(String format) {
    return 'Приложение для $format';
  }

  @override
  String get builtInReader => 'Встроенное приложение';

  @override
  String get askEveryTime => 'Спрашивать каждый раз';

  @override
  String get systemDefaultReader => 'Приложение по умолчанию';

  @override
  String get readerSaveFailed =>
      'Не удалось сохранить выбор приложения. Повторите попытку.';

  @override
  String get readerLoadFailed =>
      'Не удалось загрузить приложение. Нажмите, чтобы повторить.';

  @override
  String get readerListFailed =>
      'Не удалось получить список установленных приложений.';

  @override
  String get readerListLoading => 'Загрузка установленных приложений…';

  @override
  String get readerOpenHint => 'Используется при нажатии «Открыть».';

  @override
  String get readerLoading => 'Загрузка приложения…';

  @override
  String get readerUnavailable => 'Приложение недоступно';

  @override
  String get readerOpenFailed =>
      'Не удалось открыть выбранное приложение. Выберите другое в настройках.';

  @override
  String get noDescriptionAvailable => 'Описание отсутствует';

  @override
  String get searchSource => 'Источник поиска';

  @override
  String get automaticSource => 'Автоматически (включённые источники)';

  @override
  String get appTitle => 'BookFinder';

  @override
  String get navHome => 'Главная';

  @override
  String get navSearch => 'Поиск';

  @override
  String get navMyLibrary => 'Загрузки';

  @override
  String get navSettings => 'Настройки';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get add => 'Добавить';

  @override
  String get delete => 'Удалить';

  @override
  String get retry => 'Повторить';

  @override
  String get advancedSearch => 'Расширенный поиск';

  @override
  String get author => 'Автор';

  @override
  String get publisher => 'Издатель';

  @override
  String get searchLibraryHint =>
      'Поиск по загрузкам (название, автор, формат)';

  @override
  String get newCollection => 'Новая коллекция';

  @override
  String get noResultsFound => 'Ничего не найдено';

  @override
  String resultsFor(String query) {
    return 'Результаты по запросу «$query»';
  }

  @override
  String get followSystem => 'Как в системе';

  @override
  String get lightTheme => 'Светлая тема';

  @override
  String get darkTheme => 'Тёмная тема';

  @override
  String get languageSetting => 'Язык';

  @override
  String get systemLanguage => 'Системный по умолчанию';

  @override
  String get enableNotifications => 'Включить уведомления';

  @override
  String get notificationsExplanation =>
      'OpenlibExtended нужен доступ к уведомлениям, чтобы показывать прогресс загрузки в фоне. Так вы сможете следить за загрузкой книг, даже когда приложение свёрнуто.';

  @override
  String get maybeLater => 'Позже';

  @override
  String get enable => 'Включить';

  @override
  String get statusUnread => 'Не прочитано';

  @override
  String get statusInProgress => 'В процессе';

  @override
  String get statusCompleted => 'Прочитано';

  @override
  String get collectionNameHint => 'например, Избранное, Фантастика';

  @override
  String get manageCollectionsHint =>
      'Нажмите и удерживайте книгу, чтобы управлять её коллекциями';

  @override
  String get results => 'Результаты';

  @override
  String get loading => 'Загрузка...';

  @override
  String get unknown => 'Неизвестно';

  @override
  String get about => 'О приложении';

  @override
  String get aboutDescription =>
      'Приложение с открытым исходным кодом для поиска и скачивания электронных книг из разных источников.';

  @override
  String get aboutForkNote =>
      'Это форк, который warreth поддерживает для личного использования и обновлений сообщества.';

  @override
  String get aboutOriginalNote =>
      'Оригинальное приложение от dstark5 (https://github.com/dstark5/Openlib).';

  @override
  String get version => 'Версия';

  @override
  String get github => 'Github';

  @override
  String get thisForkByWarreth => 'Этот форк (от warreth)';

  @override
  String get reportAnIssue => 'Сообщить о проблеме';

  @override
  String get originalProject => 'Оригинальный проект (от dstark5)';

  @override
  String get licence => 'Лицензия';

  @override
  String get gplLicense => 'Лицензия GPL v3.0';

  @override
  String couldNotLaunch(String url) {
    return 'Не удалось открыть $url';
  }

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get searchProvidersSection => 'Источники поиска';

  @override
  String get libraryInstancesSection => 'Библиотека и экземпляры';

  @override
  String get appearanceSection => 'Внешний вид';

  @override
  String get generalSection => 'Общие';

  @override
  String get readerSection => 'Читалка';

  @override
  String get advancedSection => 'Дополнительно';

  @override
  String get backupSection => 'Резервная копия';

  @override
  String get updatesSection => 'Обновления';

  @override
  String get aboutSection => 'О приложении';

  @override
  String get archiveInstance => 'Экземпляр архива';

  @override
  String get mirrorsAndProviders => 'Зеркала и источники';

  @override
  String get fontSizeTitle => 'Размер шрифта';

  @override
  String scaleValue(String value) {
    return 'Масштаб: ${value}x';
  }

  @override
  String get preview => 'Предпросмотр';

  @override
  String get storageLocation => 'Место хранения';

  @override
  String get openPdfExternally => 'Открывать PDF во внешней программе';

  @override
  String get useDefaultPdfViewer =>
      'Использовать программу просмотра PDF по умолчанию';

  @override
  String get openEpubExternally => 'Открывать EPUB во внешней программе';

  @override
  String get useDefaultEpubReader =>
      'Использовать программу чтения EPUB по умолчанию';

  @override
  String get manualDownloadButton => 'Кнопка ручной загрузки';

  @override
  String get backgroundVerification => 'Проверять задания в фоне';

  @override
  String get backgroundVerificationHint =>
      'Решать проверки DDoS незаметно. На некоторых устройствах это не работает — отключите, чтобы проходить проверку в видимом окне';

  @override
  String get backgroundVerificationFix =>
      'Если проверка продолжает сбоить, попробуйте отключить «Проверять задания в фоне» в настройках — некоторые устройства не могут решать проверки незаметно.';

  @override
  String get showManualDownloadHint =>
      'Показывать кнопку для ручного запуска загрузки';

  @override
  String get aboutOpenlib => 'Об OpenlibExtended';

  @override
  String get redoOnboarding => 'Пройти первоначальную настройку заново';

  @override
  String get resetAppSetup => 'Сбросить настройки приложения и начать заново';

  @override
  String get exportLogs => 'Экспорт журналов';

  @override
  String get shareDiagnosticLogs =>
      'Поделиться диагностическими журналами (последние 5 мин)';

  @override
  String failedExportLogs(String error) {
    return 'Не удалось экспортировать журналы: $error';
  }

  @override
  String get instanceChanged => 'Экземпляр успешно изменён';

  @override
  String rankingFailed(String error) {
    return 'Не удалось выполнить ранжирование: $error';
  }

  @override
  String get autoRankInstances => 'Автоматически ранжировать экземпляры';

  @override
  String get sortBySpeedOnStartup => 'Сортировать по скорости при запуске';

  @override
  String get rankInstancesNow => 'Ранжировать экземпляры сейчас';

  @override
  String onLatestVersion(String version) {
    return 'У вас последняя версия ($version)';
  }

  @override
  String failedCheckUpdates(String error) {
    return 'Не удалось проверить обновления: $error';
  }

  @override
  String get includeBetaUpdates => 'Включать бета-обновления';

  @override
  String get getPreReleaseVersions => 'Получать предварительные версии';

  @override
  String get checkForUpdates => 'Проверить обновления';

  @override
  String get backupSaved => 'Резервная копия сохранена';

  @override
  String failedExportBackup(String error) {
    return 'Не удалось экспортировать резервную копию: $error';
  }

  @override
  String get backupRestored => 'Резервная копия восстановлена';

  @override
  String failedImportBackup(String error) {
    return 'Не удалось импортировать резервную копию: $error';
  }

  @override
  String get atLeastOneSource => 'Нужен хотя бы один источник поиска';

  @override
  String rankedFastest(String name, String time) {
    return 'Готово! Самый быстрый: $name ($time мс)';
  }

  @override
  String get rankingComplete => 'Ранжирование завершено';

  @override
  String get providerLibgenCatalog => 'Быстрые прямые загрузки — ищется первым';

  @override
  String get providerZlibMirrors =>
      'Зеркала меняются; может потребоваться вход';

  @override
  String get themeTitle => 'Тема';

  @override
  String get saveBackupTitle => 'Сохранить резервную копию';

  @override
  String get pickBackupFile => 'Выберите файл резервной копии';

  @override
  String get notABackup =>
      'Этот файл не является резервной копией OpenlibExtended';

  @override
  String get mirrorsTestedRanked =>
      'Зеркала проверены и отсортированы по скорости';

  @override
  String testingFailed(String error) {
    return 'Проверка не удалась: $error';
  }

  @override
  String get addCustomMirror => 'Добавить своё зеркало';

  @override
  String get nameLabel => 'Название';

  @override
  String get nameHint => 'например, моё зеркало LibGen';

  @override
  String get serviceLabel => 'Сервис';

  @override
  String get urlLabel => 'URL';

  @override
  String get urlHint => 'https://example.com';

  @override
  String get pleaseFillAllFields => 'Заполните все поля';

  @override
  String get enterValidUrl => 'Введите корректный URL с http:// или https://';

  @override
  String get mirrorAdded => 'Зеркало успешно добавлено';

  @override
  String get deleteMirror => 'Удалить зеркало';

  @override
  String deleteMirrorConfirm(String name) {
    return 'Вы уверены, что хотите удалить «$name»?';
  }

  @override
  String get mirrorDeleted => 'Зеркало удалено';

  @override
  String get cannotDeleteDefaultMirrors => 'Нельзя удалить стандартные зеркала';

  @override
  String get manageMirrors => 'Управление зеркалами';

  @override
  String get noMirrorsAvailable => 'Нет доступных зеркал';

  @override
  String errorLabel(String error) {
    return 'Ошибка: $error';
  }

  @override
  String get addMirror => 'Добавить зеркало';

  @override
  String get testRankMirrors => 'Проверить и отсортировать зеркала по скорости';

  @override
  String get unreachable => 'недоступно';

  @override
  String get open => 'Открыть';

  @override
  String get unableToOpenFile => 'Не удалось открыть файл!';

  @override
  String get openInSite => 'Открыть на сайте';

  @override
  String get bookDeleted => 'Книга удалена!';

  @override
  String get deleteBook => 'Удалить книгу';

  @override
  String get deletePermanentWarning => 'Это действие необратимо';

  @override
  String get tryAgain => 'Повторить';

  @override
  String get showBlockedContent =>
      'Показать содержимое заблокированной страницы';

  @override
  String get verifyInBrowser => 'Проверить в браузере';

  @override
  String get manualVerificationRequired => 'Требуется ручная проверка';

  @override
  String get systemBrowser => 'Системный браузер';

  @override
  String get embeddedBrowser => 'Встроенный браузер';

  @override
  String get unableToOpenVerification =>
      'Не удалось открыть страницу проверки — URL недоступен';

  @override
  String get blockedPageContent => 'Содержимое заблокированной страницы';

  @override
  String get copiedToClipboard => 'Скопировано в буфер обмена';

  @override
  String get gotIt => 'Понятно!';

  @override
  String get copy => 'Копировать';

  @override
  String get tryUsingVpn => 'Попробуйте VPN';

  @override
  String get trending => 'Популярное';

  @override
  String get genres => 'Жанры';

  @override
  String get copiedBookPath => 'Путь к книге скопирован в буфер обмена';

  @override
  String get pauseDownload => 'Приостановить загрузку';

  @override
  String get resumeDownload => 'Продолжить загрузку';

  @override
  String get cancelDownload => 'Отменить загрузку';

  @override
  String get copiedBookLink => 'Ссылка на книгу скопирована в буфер обмена';

  @override
  String get noMirrors => 'Нет доступных зеркал!';

  @override
  String get downloadLinksFailed =>
      'Не удалось получить ссылки для скачивания. Повторите попытку или выберите другой источник.';

  @override
  String get addToMyLibrary => 'Скачать';

  @override
  String get downloadStartedBackground => 'Загрузка началась в фоне';

  @override
  String get bookDownloaded => 'Книга загружена!';

  @override
  String get selectStorageToContinue =>
      'Выберите папку для хранения, чтобы продолжить';

  @override
  String get getStarted => 'Начать';

  @override
  String get next => 'Далее';

  @override
  String get welcomeTitle => 'Добро пожаловать в OpenlibExtended';

  @override
  String get welcomeSubtitle =>
      'Ваш личный портал в мир знаний. Давайте всё настроим.';

  @override
  String get whereToStoreBooks => 'Где хранить ваши книги?';

  @override
  String get noPathSelected => 'Путь не выбран';

  @override
  String get selectFolder => 'Выбрать папку';

  @override
  String get storageScanNote =>
      'Мы будем искать только файлы PDF/EPUB в этой папке. Подпапки не сканируются.';

  @override
  String get automaticUpdates => 'Автоматические обновления';

  @override
  String get enableAutoUpdates => 'Включить автообновления';

  @override
  String get autoUpdatesFdroidNote =>
      'Не рекомендуется при установке через F-Droid (F-Droid сам управляет обновлениями).';

  @override
  String get enableBetaUpdatesOnboarding => 'Включить бета-обновления';

  @override
  String get betaUpdatesNote =>
      'Получать предварительные версии (бета-обновления), когда они доступны.';

  @override
  String get supportThisApp => 'Поддержать это приложение';

  @override
  String get sponsorPitch =>
      'Если вам нравится приложение, подумайте о поддержке его разработки. Это поможет мне уделять ему больше времени!';

  @override
  String get sponsorOnGithub => 'Поддержать на GitHub';

  @override
  String get stayUpdated => 'Будьте в курсе';

  @override
  String get notifyOnComplete => 'Получать уведомления о завершении загрузок.';

  @override
  String get chooseTheme => 'Выберите тему';

  @override
  String get lightThemeShort => 'Светлая';

  @override
  String get darkThemeShort => 'Тёмная';

  @override
  String get verifyingAccess => 'Проверка доступа';

  @override
  String get done => 'Готово';

  @override
  String get nothingToRead => 'На этой странице нечего читать';

  @override
  String get noVoiceAvailable => 'Нет голоса для чтения вслух';

  @override
  String get pauseReadingAloud => 'Приостановить чтение вслух';

  @override
  String get resumeReadingAloud => 'Читать вслух';

  @override
  String get stopReadingAloud => 'Остановить чтение вслух';

  @override
  String get speechSpeed => 'Скорость речи';

  @override
  String get decreaseFontSize => 'Уменьшить размер шрифта';

  @override
  String get increaseFontSize => 'Увеличить размер шрифта';

  @override
  String get close => 'Закрыть';

  @override
  String get sortLibrary => 'Сортировать библиотеку';

  @override
  String get reloadHealthData => 'Обновить данные о состоянии';

  @override
  String addServiceMirror(String title) {
    return 'Добавить зеркало $title';
  }

  @override
  String get deleteMirrorTooltip => 'Удалить зеркало';

  @override
  String get ttsEngineMissing =>
      'Синтезатор речи не найден. Установите его (например, Speech Services) в настройках системы.';

  @override
  String get previousPage => 'Предыдущая страница';

  @override
  String get nextPage => 'Следующая страница';

  @override
  String searchingOn(String source) {
    return 'Результаты от $source';
  }

  @override
  String get sourceLibgen => 'LibGen';

  @override
  String get sourceZlib => 'Z-Library';

  @override
  String downloadFrom(String source) {
    return 'Загрузка с $source';
  }

  @override
  String get tryingNextSource =>
      'Здесь ничего не найдено, пробуем следующий источник…';

  @override
  String get slowMirrorsSkipped => 'Используются более быстрые зеркала';

  @override
  String whatsNewTitle(String version) {
    return 'Что нового в $version';
  }

  @override
  String get whatsNewIntro => 'OpenlibExtended обновлено. Вот что изменилось.';

  @override
  String get whatsNewTabFeatures => 'Новые функции';

  @override
  String get whatsNewTabSources => 'Источники и зеркала';

  @override
  String get whatsNewProvidersHint =>
      'В этом выпуске добавлены новые источники поиска и зеркала. Обновите список, чтобы убрать неработающие зеркала и добавить новые; все три источника поиска будут включены.';

  @override
  String get whatsNewUpdateInstances => 'Обновить список зеркал';

  @override
  String get whatsNewInstancesUpdated => 'Список зеркал обновлён';

  @override
  String get whatsNewContinue => 'Продолжить';

  @override
  String get whatsNewFeatureSpeed =>
      'Загрузки начинаются быстрее: без проверки зеркал, сначала быстрые хосты, медленные шлюзы IPFS в конце.';

  @override
  String get whatsNewFeatureSourceLabels =>
      'Теперь у каждого результата поиска и загрузки видно, из какого каталога он получен.';

  @override
  String get whatsNewFeatureCovers =>
      'Недостающие обложки LibGen загружаются со страницы книги.';

  @override
  String get mirrorsTitle => 'Зеркала';

  @override
  String get automaticMirrorOrder => 'Автоматический порядок зеркал';

  @override
  String get automaticMirrorOrderSubtitle =>
      'Сначала без защиты, затем самые быстрые доступные. Рекомендуется.';

  @override
  String get manualMirrorOrderSubtitle =>
      'Вручную: используйте стрелки для настройки порядка.';

  @override
  String get mirrorLibgenSubtitle =>
      'Быстрые загрузки без проверки при рабочем зеркале';

  @override
  String get mirrorZlibSubtitle => 'Зеркала DiamWall решаются в фоне';

  @override
  String get mirrorWelibSubtitle =>
      'Резервный каталог (для поиска требуется капча в браузере)';

  @override
  String get mirrorListUpToDate => 'Список зеркал актуален';

  @override
  String mirrorListUpdatedCount(int count) {
    return 'Список зеркал обновлён: $count изм.';
  }

  @override
  String get mirrorCatalogUnreachable => 'Каталоги зеркал недоступны';

  @override
  String refreshFailed(String error) {
    return 'Ошибка обновления: $error';
  }

  @override
  String get noMirrorsReported => 'Зеркала не найдены';

  @override
  String get noMirrorsReportedSubtitle =>
      'Каталог пуст или недоступен в текущей сети.';

  @override
  String get couldNotLoadMirrors => 'Не удалось загрузить зеркала';

  @override
  String get reportedDownNeverContacted => 'недоступно · пропускается';

  @override
  String get mirrorFooterNote =>
      'Источники зеркал: open-slum.org, open-slum.pages.dev, Awesome-Zlibrary и ваши закреплённые зеркала.';

  @override
  String get moveUp => 'Вверх';

  @override
  String get moveDown => 'Вниз';

  @override
  String get probeMirrorsTooltip => 'Проверить доступность зеркал';

  @override
  String get probingMirrors => 'Проверка локальной доступности зеркал…';

  @override
  String probeSummary(int reachable, int total) {
    return 'Доступно зеркал: $reachable/$total';
  }

  @override
  String get customPinnedBadge => 'Закреплено';

  @override
  String get circuitTrippedBadge => 'Пауза';

  @override
  String get locallyUnreachableBadge => 'Недоступно';

  @override
  String get protectionDiamwall => 'DiamWall';

  @override
  String get protectionDdosGuard => 'DDoS-Guard';

  @override
  String get protectionCloudflare => 'Cloudflare';

  @override
  String get protectionUnknown => 'Защита';

  @override
  String get slumStatusUp => 'РАБОТАЕТ';

  @override
  String get slumStatusProtected => 'ЗАЩИЩЕНО';

  @override
  String get slumStatusDegraded => 'НЕСТАБИЛЬНО';

  @override
  String get slumStatusDown => 'ОТКЛЮЧЕНО';

  @override
  String get slumStatusUnknown => 'НЕИЗВЕСТНО';

  @override
  String get searchHint => 'Поиск';

  @override
  String get filterTypeLabel => 'Тип';

  @override
  String get filterSortLabel => 'Сортировка';

  @override
  String get filterFileTypeLabel => 'Формат';

  @override
  String get filterLanguageLabel => 'Язык';

  @override
  String get filterYearLabel => 'Год издания';

  @override
  String get filterAll => 'Все';

  @override
  String get filterLanguageChinese => '中文 (Китайский)';

  @override
  String get syncTraditionalSimplified => 'Упр./Трад.';

  @override
  String get syncTraditionalSimplifiedHint =>
      'Искать варианты упрощённого и традиционного китайского';

  @override
  String get clearFilters => 'Сбросить фильтры';

  @override
  String get streamingSearching => 'Параллельный поиск по активным каталогам…';

  @override
  String get providerStatusSearching => 'Поиск';

  @override
  String providerStatusResults(int count) {
    return '$count';
  }

  @override
  String get providerStatusFailed => 'Ошибка';

  @override
  String providerStatusRateLimited(int seconds) {
    return 'Лимит (${seconds}s)';
  }

  @override
  String activeFiltersBar(String summary) {
    return 'Фильтры: $summary';
  }

  @override
  String get exportBackupTitle => 'Экспорт копии';

  @override
  String get exportBackupSubtitle => 'Сохранить данные в файл';

  @override
  String get importBackupTitle => 'Импорт копии';

  @override
  String get importBackupSubtitle => 'Восстановить данные из файла';

  @override
  String get downloadsHeader => 'Загрузки';

  @override
  String get downloadVerify => 'Проверить';

  @override
  String get downloadStatusQueued => 'В очереди';

  @override
  String get downloadStatusFetchingMirrors => 'Поиск зеркал…';

  @override
  String get downloadStatusDownloadingMirrors => 'Получение ссылки…';

  @override
  String get downloadStatusDownloading => 'Загрузка';

  @override
  String get downloadStatusPaused => 'Пауза';

  @override
  String get downloadStatusVerifying => 'Проверка';

  @override
  String get downloadStatusCompleted => 'Завершено';

  @override
  String get downloadStatusFailed => 'Ошибка';

  @override
  String get downloadStatusCancelled => 'Отменено';

  @override
  String get errorTitleNoInternet => 'Нет подключения к сети';

  @override
  String get errorTitleCloudflare => 'Доступ ограничен';

  @override
  String get errorTitleForbidden => 'Доступ запрещён';

  @override
  String get errorTitleTimeout => 'Таймаут соединения';

  @override
  String get errorTitleServerUnavailable => 'Сервис недоступен';

  @override
  String get errorTitleRateLimited => 'Слишком много запросов (429)';

  @override
  String get errorTitleDns => 'Ошибка DNS';

  @override
  String get errorTitleSsl => 'Ошибка защищённого соединения';

  @override
  String get errorTitleUnknown => 'Произошла ошибка';

  @override
  String errorMsgRateLimited(int seconds) {
    return 'Слишком много запросов (HTTP 429). Пауза $seconds с.';
  }

  @override
  String get errorSolutionRateLimited =>
      '• Дождитесь окончания паузы\n• Выберите другой источник поиска выше\n• Избегайте частых повторных запросов';

  @override
  String get errorSolutionNoInternet =>
      '• Проверьте Wi-Fi или мобильную сеть\n• При использовании прокси/VPN проверьте соединение';

  @override
  String get errorSolutionCloudflare =>
      '• Нажмите «Проверить в браузере» ниже\n• Выберите другое зеркало в Настройки > Зеркала';

  @override
  String get errorSolutionTimeout =>
      '• Проверьте доступность зеркал в Настройках\n• Добавьте рабочее пользовательское зеркало';

  @override
  String get errorSolutionDns =>
      '• Домен может быть заблокирован в вашей сети\n• Проверьте зеркала или добавьте своё зеркало';

  @override
  String get suggestedSolutions => 'Рекомендации';

  @override
  String technicalDetailsLabel(String details) {
    return 'Ошибка: $details';
  }

  @override
  String get mirrorAlreadyExists => 'Зеркало закреплено с высшим приоритетом';

  @override
  String get customMirrorUrlHint =>
      'напр. z-lib.example.com или https://mirror.example';

  @override
  String get zlibAccountTitle => 'Аккаунт и квота Z-Library';

  @override
  String get zlibNotSignedIn => 'Z-Library: гостевой режим (нажмите для входа)';

  @override
  String get zlibLoginTitle => 'Вход в Z-Library';

  @override
  String get zlibEmailLabel => 'Email';

  @override
  String get zlibPasswordLabel => 'Пароль';

  @override
  String get zlibSignInButton => 'Войти';

  @override
  String get zlibSignOutButton => 'Выйти';

  @override
  String get zlibWebLoginTab => 'Браузер';

  @override
  String get zlibTokenLoginTab => 'Токен';

  @override
  String get zlibPasswordLoginTab => 'Пароль';

  @override
  String get zlibUserIdLabel => 'User ID (remix_userid)';

  @override
  String get zlibUserKeyLabel => 'User Key (remix_userkey)';

  @override
  String zlibQuotaSummary(int used, int limit, int remaining) {
    return 'Осталось: $remaining / $limit сегодня (использовано $used)';
  }

  @override
  String zlibQuotaPremiumSummary(int used, int limit, int remaining) {
    return 'Premium · Осталось: $remaining / $limit (исп. $used)';
  }

  @override
  String get zlibQuotaStaleTag => 'кэш';

  @override
  String get zlibQuotaExhaustedHint =>
      'Дневной лимит исчерпан — используйте LibGen или дождитесь сброса';

  @override
  String get zlibQuotaPending => 'Вход выполнен · Нажмите для обновления квоты';

  @override
  String get zlibLoginSuccess => 'Выполнен вход в Z-Library';

  @override
  String zlibLoginFailed(String error) {
    return 'Ошибка входа: $error';
  }

  @override
  String get zlibRefreshQuota => 'Обновить квоту';

  @override
  String get zlibWebLoginHint =>
      'Войдите на зеркале ниже; данные будут зашифрованы через Android Keystore.';

  @override
  String get zlibWebCheckCookieButton => 'Считать сессию сейчас';

  @override
  String get zlibTokenLoginHint =>
      'Вставьте remix_userid и remix_userkey. Хранятся локально в зашифрованном виде.';

  @override
  String zlibSignedInAccount(String account) {
    return 'Аккаунт: $account';
  }

  @override
  String zlibRateLimitCooldown(int seconds) {
    return 'Пауза Z-Library: $seconds с';
  }

  @override
  String get refusalTitleLoginRequired => 'Z-Library требует вход в аккаунт';

  @override
  String get refusalTitleDailyLimit => 'Дневной лимит скачиваний исчерпан';

  @override
  String get refusalTitleFirewall517 => 'Зеркало заблокировано (517)';

  @override
  String get refusalTitleRateLimited => 'Слишком много запросов (429)';

  @override
  String get refusalActionSignIn => 'Войти в Z-Library';

  @override
  String get refusalActionSwitchLibgen => 'Искать на LibGen без лимита';

  @override
  String get refusalActionSwitchMirror => 'Сменить и проверить зеркало';

  @override
  String get refusalActionOpenMirrors => 'Настройки зеркал';

  @override
  String get einkModeTitle => 'Режим экрана E-Ink';

  @override
  String get einkModeSubtitle =>
      'Чисто белый фон, черный текст и рамки, без анимаций, постраничные списки, обновление прогресса 3с';

  @override
  String get reduceAnimationsTitle => 'Отключить анимации';

  @override
  String get reduceAnimationsSubtitle =>
      'Отключает переходы экранов и постоянные индикаторы';

  @override
  String get reduceAnimationsAutoLowRam =>
      'Включено автоматически при ОЗУ менее 6 ГБ';

  @override
  String get einkHideCoversTitle => 'Скрывать обложки в режиме E-Ink';

  @override
  String get einkHideCoversSubtitle =>
      'Скрывать миниатюры только в списках (на странице книги обложка всегда видна)';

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
    return 'Стр. $current / $total';
  }

  @override
  String get einkPrevPage => 'Назад';

  @override
  String get einkNextPage => 'Далее';

  @override
  String get einkDownloadedTag => 'Скачано';

  @override
  String get displayModeSetupTitle => 'Выберите режим экрана';

  @override
  String get displayModeColorOption => 'Цветной телефон / планшет';

  @override
  String get displayModeEinkOption => 'E-Ink ридер';

  @override
  String get useDefaultFolderFallback => 'Использовать папку приложения';

  @override
  String get createDownloadsFolderButton =>
      'Разрешить и создать Download/BookFinder';

  @override
  String get pickOtherFolderButton => 'Выбрать другую папку';

  @override
  String get storagePermissionRequired =>
      'Предоставьте доступ к памяти или выберите другую папку ниже.';

  @override
  String get previousStep => 'Назад';

  @override
  String get storageFolderRequiredHint =>
      'Выберите удобную папку для сохранения книг.';

  @override
  String get storageSelectedSafHint =>
      'Доступ к папке сохранён через Android SAF.';

  @override
  String get probeLocalReachable => 'Доступно';

  @override
  String get probeChallengeSolvable => 'Проверка решаема';

  @override
  String get probeFirewall517 => 'Файрвол (517)';

  @override
  String get manualVerifyBanner =>
      'Пройдите проверку ниже. Если возврат не произойдёт автоматически, нажмите «Готово».';

  @override
  String get manualVerifyMirrorTooltip => 'Ручная проверка в WebView';

  @override
  String get manualVerifySuccess =>
      'Проверка пройдена; зеркало отмечено как доступное.';

  @override
  String get downloadPreparing => 'Подготовка ссылки на скачивание, подождите…';

  @override
  String get downloadPreparingButton => 'Подготовка…';

  @override
  String downloadInProgressPercent(int percent) {
    return 'Скачивание $percent%';
  }

  @override
  String get downloadAlreadyInProgress => 'Эта книга уже скачивается';

  @override
  String get fastDownloadStartedBackground =>
      'Быстрая загрузка началась в фоне';

  @override
  String get manualDownload => 'Скачать вручную';

  @override
  String get emptyDownloadHistory => 'Загруженных книг пока нет';

  @override
  String get noMatchingDownloads => 'Нет загрузок, соответствующих запросу';

  @override
  String get openWithReader => 'Открыть в читалке';

  @override
  String get viewDetails => 'Подробнее';

  @override
  String get sortDateNewest => 'Сначала новые';

  @override
  String get sortDateOldest => 'Сначала старые';

  @override
  String get sortTitleAZ => 'Название (А–Я / A–Z)';

  @override
  String get sortTitleZA => 'Название (Я–А / Z–A)';

  @override
  String get sortAuthorAZ => 'Автор (А–Я / A–Z)';

  @override
  String get sortSizeLargest => 'Размер (по убыванию)';

  @override
  String get sortSizeSmallest => 'Размер (по возрастанию)';

  @override
  String get bookLanguageLabel => 'Язык';

  @override
  String get providerStatusChallenge => 'Проверка';

  @override
  String get providerHaodooSubtitle =>
      'Бесплатная китайская классика без входа (прямые EPUB)';

  @override
  String get providerKgbookSubtitle =>
      'Современные китайские книги без входа (прямые EPUB/PDF)';

  @override
  String downloadWaitingQueueSeconds(int seconds) {
    return 'Ожидание в очереди ($seconds с)...';
  }

  @override
  String get waitInBackground => 'Ждать в фоне';

  @override
  String waitInBackgroundBanner(int seconds) {
    return 'Проверено · Ожидание (~$seconds с). Можно продолжить в фоне.';
  }

  @override
  String get waitInBackgroundBannerUnknown =>
      'Проверено · Ожидание ссылки. Можно продолжить в фоне.';

  @override
  String get backgroundWaitResumed => 'Ожидание продолжено в фоне';

  @override
  String downloadQueueWaiting(int seconds) {
    return 'Waiting ${seconds}s — you can keep browsing';
  }

  @override
  String get downloadWaitInBackground => 'Wait in background';

  @override
  String get navRankings => 'Рейтинги';

  @override
  String get edit => 'Изменить';

  @override
  String get mirrorTestButton => 'Тест';

  @override
  String get mirrorTestTitle => 'Тест зеркал и узлов';

  @override
  String get sourceDisabledLabel => 'Отключен';

  @override
  String get mirrorStatusReady => 'Доступен';

  @override
  String get mirrorStatusOnline => 'В сети';

  @override
  String get mirrorStatusUntested => 'Не проверен';

  @override
  String get mirrorStatusProbing => 'Проверка…';

  @override
  String get mirrorStatusRestricted => 'Недоступен';

  @override
  String mirrorSummaryReachable(int reachable, int total, int latency) {
    return '$reachable/$total доступно · ${latency}ms';
  }

  @override
  String mirrorSummaryReachableNoLatency(int reachable, int total) {
    return '$reachable/$total доступно';
  }

  @override
  String mirrorSummaryChallenge(int count, int total) {
    return '$count/$total узлов требуют проверки';
  }

  @override
  String mirrorSummaryOnline(int count, int total) {
    return '$count/$total узлов в списке';
  }

  @override
  String directSiteReachable(String host, int latency) {
    return 'Прямой · $host · ${latency}ms';
  }

  @override
  String directSiteUntested(String host) {
    return 'Прямой сайт · $host';
  }

  @override
  String directSiteUnreachable(String host) {
    return 'Прямой · $host недоступен';
  }

  @override
  String get directSourcesSection => 'Прямые китайские источники';

  @override
  String get searchFiltersTitle => 'Фильтры поиска';

  @override
  String get accountAndDownloadsSection => 'Аккаунт и загрузки';

  @override
  String get descriptionHeading => 'Описание';

  @override
  String get aboutThisEbook => 'Об этой электронной книге';

  @override
  String get runSpeedTest => 'Проверить скорость';

  @override
  String get allSourcesTab => 'Все';

  @override
  String get filtersButtonLabel => 'Фильтры';

  @override
  String filtersActiveCount(int count) {
    return 'Фильтры ($count)';
  }

  @override
  String get searchPromptEmpty => 'Введите название, автора или ключевое слово';

  @override
  String noResultsInSource(String source) {
    return 'Нет результатов от $source';
  }

  @override
  String get showAllResults => 'Показать все результаты';

  @override
  String get settingsDownloadsAndReader => 'Загрузки и ридер';

  @override
  String get settingsDisplayAndEink => 'Оформление и E-Ink';

  @override
  String get settingsAboutAndLogs => 'О приложении и логи';

  @override
  String get mirrorNodesButton => 'Узлы';

  @override
  String probeSingleSourceTooltip(String source) {
    return 'Проверить $source';
  }

  @override
  String get zlibGuestCompact => 'Гость · Войдите';

  @override
  String zlibQuotaCompact(int remaining, int limit) {
    return 'Осталось $remaining/$limit';
  }

  @override
  String get zlibQuotaExhaustedCompact => 'Лимит исчерпан';

  @override
  String zlibPremiumCompact(int remaining, int limit) {
    return 'Premium · $remaining/$limit';
  }

  @override
  String get zlibSignedInCompact => 'Вход выполнен';

  @override
  String get probingShort => 'Тест...';

  @override
  String sourceNodesAvailable(int reachable, int total) {
    return '$reachable/$total узлов';
  }

  @override
  String get platformWeRead => 'WeRead';

  @override
  String get platformDouban => 'Douban';

  @override
  String get platformFanqie => 'Fanqie';

  @override
  String get copyLink => 'Копировать ссылку';

  @override
  String get cloudDriveBadge => 'Облако';

  @override
  String get openYabookWebDownload => 'Открыть на Yabook';

  @override
  String get noCoverLabel => 'Нет обложки';

  @override
  String get metaFormatLabel => 'Формат';

  @override
  String get metaSizeLabel => 'Размер';

  @override
  String get metaYearLabel => 'Год';
}
