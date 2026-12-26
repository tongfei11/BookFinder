// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String readerForFormat(String format) {
    return 'Lector de $format';
  }

  @override
  String get builtInReader => 'Lector integrado';

  @override
  String get askEveryTime => 'Preguntar siempre';

  @override
  String get systemDefaultReader => 'Aplicación predeterminada del sistema';

  @override
  String get readerSaveFailed =>
      'No se pudo guardar el lector. Inténtalo de nuevo.';

  @override
  String get readerLoadFailed =>
      'No se pudo cargar el lector. Toca para reintentar.';

  @override
  String get readerListFailed =>
      'No se pudieron listar los lectores instalados.';

  @override
  String get readerListLoading => 'Cargando lectores instalados…';

  @override
  String get readerOpenHint => 'Se usa al tocar Abrir.';

  @override
  String get readerLoading => 'Cargando lector…';

  @override
  String get readerUnavailable => 'Lector no disponible';

  @override
  String get readerOpenFailed =>
      'No se pudo abrir el lector seleccionado. Elige otro en Ajustes.';

  @override
  String get noDescriptionAvailable => 'No hay descripción disponible';

  @override
  String get searchSource => 'Fuente de búsqueda';

  @override
  String get automaticSource => 'Automático (fuentes activadas)';

  @override
  String get appTitle => 'BookFinder';

  @override
  String get navHome => 'Inicio';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navMyLibrary => 'Descargas';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get add => 'Añadir';

  @override
  String get delete => 'Eliminar';

  @override
  String get retry => 'Reintentar';

  @override
  String get advancedSearch => 'Búsqueda avanzada';

  @override
  String get author => 'Autor';

  @override
  String get publisher => 'Editorial';

  @override
  String get searchLibraryHint =>
      'Buscar en descargas (título, autor, formato)';

  @override
  String get newCollection => 'Nueva colección';

  @override
  String get noResultsFound => 'No se encontraron resultados';

  @override
  String resultsFor(String query) {
    return 'Resultados para «$query»';
  }

  @override
  String get followSystem => 'Seguir el sistema';

  @override
  String get lightTheme => 'Tema claro';

  @override
  String get darkTheme => 'Tema oscuro';

  @override
  String get languageSetting => 'Idioma';

  @override
  String get systemLanguage => 'Idioma del sistema';

  @override
  String get enableNotifications => 'Activar notificaciones';

  @override
  String get notificationsExplanation =>
      'OpenlibExtended necesita el permiso de notificaciones para mostrar el progreso de las descargas en segundo plano. Así puedes seguir tus descargas de libros aunque la aplicación esté minimizada.';

  @override
  String get maybeLater => 'Quizás más tarde';

  @override
  String get enable => 'Activar';

  @override
  String get statusUnread => 'Sin leer';

  @override
  String get statusInProgress => 'En progreso';

  @override
  String get statusCompleted => 'Completado';

  @override
  String get collectionNameHint => 'p. ej., Favoritos, Ciencia ficción';

  @override
  String get manageCollectionsHint =>
      'Mantén pulsado un libro para gestionar sus colecciones';

  @override
  String get results => 'Resultados';

  @override
  String get loading => 'Cargando...';

  @override
  String get unknown => 'Desconocido';

  @override
  String get about => 'Acerca de';

  @override
  String get aboutDescription =>
      'Una aplicación de código abierto para buscar y descargar libros electrónicos de múltiples fuentes.';

  @override
  String get aboutForkNote =>
      'Versión bifurcada mantenida por warreth para uso personal y actualizaciones de la comunidad.';

  @override
  String get aboutOriginalNote =>
      'Aplicación original de dstark5 (https://github.com/dstark5/Openlib).';

  @override
  String get version => 'Versión';

  @override
  String get github => 'Github';

  @override
  String get thisForkByWarreth => 'Este fork (por warreth)';

  @override
  String get reportAnIssue => 'Informar de un problema';

  @override
  String get originalProject => 'Proyecto original (por dstark5)';

  @override
  String get licence => 'Licencia';

  @override
  String get gplLicense => 'Licencia GPL v3.0';

  @override
  String couldNotLaunch(String url) {
    return 'No se pudo abrir $url';
  }

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get searchProvidersSection => 'Fuentes de búsqueda';

  @override
  String get libraryInstancesSection => 'Biblioteca e instancias';

  @override
  String get appearanceSection => 'Apariencia';

  @override
  String get generalSection => 'General';

  @override
  String get readerSection => 'Lector';

  @override
  String get advancedSection => 'Avanzado';

  @override
  String get backupSection => 'Copia de seguridad';

  @override
  String get updatesSection => 'Actualizaciones';

  @override
  String get aboutSection => 'Acerca de';

  @override
  String get archiveInstance => 'Instancia de archivo';

  @override
  String get mirrorsAndProviders => 'Espejos y fuentes';

  @override
  String get fontSizeTitle => 'Tamaño de letra';

  @override
  String scaleValue(String value) {
    return 'Escala: ${value}x';
  }

  @override
  String get preview => 'Vista previa';

  @override
  String get storageLocation => 'Ubicación de almacenamiento';

  @override
  String get openPdfExternally => 'Abrir PDF externamente';

  @override
  String get useDefaultPdfViewer => 'Usar tu visor PDF predeterminado';

  @override
  String get openEpubExternally => 'Abrir EPUB externamente';

  @override
  String get useDefaultEpubReader => 'Usar tu lector EPUB predeterminado';

  @override
  String get manualDownloadButton => 'Botón de descarga manual';

  @override
  String get backgroundVerification => 'Verificar en segundo plano';

  @override
  String get backgroundVerificationHint =>
      'Resuelve comprobaciones DDoS de forma invisible. En algunos dispositivos falla - desactívalo para verificar en una ventana visible';

  @override
  String get backgroundVerificationFix =>
      'Si la verificación sigue fallando, desactiva \"Verificar en segundo plano\" en Ajustes: algunos dispositivos no pueden resolver comprobaciones de forma invisible.';

  @override
  String get showManualDownloadHint =>
      'Mostrar botón para iniciar descargas manualmente';

  @override
  String get aboutOpenlib => 'Acerca de OpenlibExtended';

  @override
  String get redoOnboarding => 'Repetir la introducción';

  @override
  String get resetAppSetup => 'Restablecer la configuración y empezar de nuevo';

  @override
  String get exportLogs => 'Exportar registros';

  @override
  String get shareDiagnosticLogs =>
      'Compartir registros de diagnóstico (últimos 5 min)';

  @override
  String failedExportLogs(String error) {
    return 'Error al exportar registros: $error';
  }

  @override
  String get instanceChanged => 'Instancia cambiada correctamente';

  @override
  String rankingFailed(String error) {
    return 'Error al clasificar: $error';
  }

  @override
  String get autoRankInstances => 'Clasificar instancias automáticamente';

  @override
  String get sortBySpeedOnStartup =>
      'Ordenar automáticamente por velocidad al iniciar';

  @override
  String get rankInstancesNow => 'Clasificar instancias ahora';

  @override
  String onLatestVersion(String version) {
    return 'Ya tienes la última versión ($version)';
  }

  @override
  String failedCheckUpdates(String error) {
    return 'Error al buscar actualizaciones: $error';
  }

  @override
  String get includeBetaUpdates => 'Incluir versiones beta';

  @override
  String get getPreReleaseVersions => 'Obtener versiones preliminares';

  @override
  String get checkForUpdates => 'Buscar actualizaciones';

  @override
  String get backupSaved => 'Copia de seguridad guardada';

  @override
  String failedExportBackup(String error) {
    return 'Error al exportar la copia: $error';
  }

  @override
  String get backupRestored => 'Copia de seguridad restaurada';

  @override
  String failedImportBackup(String error) {
    return 'Error al importar la copia: $error';
  }

  @override
  String get atLeastOneSource => 'Se necesita al menos una fuente de búsqueda';

  @override
  String rankedFastest(String name, String time) {
    return '¡Clasificado! Más rápida: $name (${time}ms)';
  }

  @override
  String get rankingComplete => 'Clasificación completada';

  @override
  String get providerLibgenCatalog =>
      'Descargas rápidas y directas - se busca primero';

  @override
  String get providerZlibMirrors =>
      'Los espejos rotan; puede requerir inicio de sesión';

  @override
  String get themeTitle => 'Tema';

  @override
  String get saveBackupTitle => 'Guardar copia de seguridad';

  @override
  String get pickBackupFile => 'Elegir un archivo de copia';

  @override
  String get notABackup =>
      'Ese archivo no es una copia de seguridad de OpenlibExtended';

  @override
  String get mirrorsTestedRanked =>
      'Espejos probados y clasificados por velocidad';

  @override
  String testingFailed(String error) {
    return 'Error al probar: $error';
  }

  @override
  String get addCustomMirror => 'Añadir espejo personalizado';

  @override
  String get nameLabel => 'Nombre';

  @override
  String get nameHint => 'p. ej., Mi espejo de LibGen';

  @override
  String get serviceLabel => 'Servicio';

  @override
  String get urlLabel => 'URL';

  @override
  String get urlHint => 'https://example.com';

  @override
  String get pleaseFillAllFields => 'Rellena todos los campos';

  @override
  String get enterValidUrl => 'Introduce una URL válida con http:// o https://';

  @override
  String get mirrorAdded => 'Espejo añadido correctamente';

  @override
  String get deleteMirror => 'Eliminar espejo';

  @override
  String deleteMirrorConfirm(String name) {
    return '¿Seguro que quieres eliminar «$name»?';
  }

  @override
  String get mirrorDeleted => 'Espejo eliminado';

  @override
  String get cannotDeleteDefaultMirrors =>
      'No se pueden eliminar los espejos predeterminados';

  @override
  String get manageMirrors => 'Gestionar espejos';

  @override
  String get noMirrorsAvailable => 'No hay espejos disponibles';

  @override
  String errorLabel(String error) {
    return 'Error: $error';
  }

  @override
  String get addMirror => 'Añadir espejo';

  @override
  String get testRankMirrors => 'Probar y clasificar espejos por velocidad';

  @override
  String get unreachable => 'inaccesible';

  @override
  String get open => 'Abrir';

  @override
  String get unableToOpenFile => '¡No se pudo abrir el archivo!';

  @override
  String get openInSite => 'Abrir en el sitio';

  @override
  String get bookDeleted => '¡Libro eliminado!';

  @override
  String get deleteBook => 'Eliminar libro';

  @override
  String get deletePermanentWarning =>
      'Esto es permanente y no se puede deshacer';

  @override
  String get tryAgain => 'Reintentar';

  @override
  String get showBlockedContent => 'Mostrar contenido de la página bloqueada';

  @override
  String get verifyInBrowser => 'Verificar en el navegador';

  @override
  String get manualVerificationRequired => 'Verificación manual requerida';

  @override
  String get systemBrowser => 'Navegador del sistema';

  @override
  String get embeddedBrowser => 'Navegador integrado';

  @override
  String get unableToOpenVerification =>
      'No se pudo abrir la página de verificación - no hay URL disponible';

  @override
  String get blockedPageContent => 'Contenido de la página bloqueada';

  @override
  String get copiedToClipboard => 'Copiado al portapapeles';

  @override
  String get gotIt => '¡Entendido!';

  @override
  String get copy => 'Copiar';

  @override
  String get tryUsingVpn => 'Prueba a usar una VPN';

  @override
  String get trending => 'Tendencias';

  @override
  String get genres => 'Géneros';

  @override
  String get copiedBookPath => 'Ruta del libro copiada al portapapeles';

  @override
  String get pauseDownload => 'Pausar descarga';

  @override
  String get resumeDownload => 'Reanudar descarga';

  @override
  String get cancelDownload => 'Cancelar descarga';

  @override
  String get copiedBookLink => 'Enlace del libro copiado al portapapeles';

  @override
  String get noMirrors => '¡No hay espejos disponibles!';

  @override
  String get downloadLinksFailed =>
      'No se pudieron obtener los enlaces de descarga. Inténtalo de nuevo o elige otra fuente.';

  @override
  String get addToMyLibrary => 'Descargar';

  @override
  String get downloadStartedBackground => 'Descarga iniciada en segundo plano';

  @override
  String get bookDownloaded => '¡Libro descargado!';

  @override
  String get selectStorageToContinue =>
      'Selecciona una carpeta de almacenamiento para continuar';

  @override
  String get getStarted => 'Comenzar';

  @override
  String get next => 'Siguiente';

  @override
  String get welcomeTitle => 'Bienvenido a OpenlibExtended';

  @override
  String get welcomeSubtitle =>
      'Tu puerta de entrada personal a un mundo de conocimiento. Vamos a configurarlo todo.';

  @override
  String get whereToStoreBooks => '¿Dónde guardamos tus libros?';

  @override
  String get noPathSelected => 'Ninguna ruta seleccionada';

  @override
  String get selectFolder => 'Elegir carpeta';

  @override
  String get storageScanNote =>
      'Solo buscaremos archivos PDF/EPUB en esta carpeta. No se escanean subcarpetas.';

  @override
  String get automaticUpdates => 'Actualizaciones automáticas';

  @override
  String get enableAutoUpdates => 'Activar actualizaciones automáticas';

  @override
  String get autoUpdatesFdroidNote =>
      'No se recomienda si instalaste desde F-Droid (F-Droid gestiona las actualizaciones).';

  @override
  String get enableBetaUpdatesOnboarding => 'Activar versiones beta';

  @override
  String get betaUpdatesNote =>
      'Recibir versiones preliminares (beta) cuando estén disponibles.';

  @override
  String get supportThisApp => 'Apoyar esta aplicación';

  @override
  String get sponsorPitch =>
      'Si te gusta esta aplicación, considera apoyar su desarrollo. ¡Me ayuda a dedicar más tiempo a mejorarla!';

  @override
  String get sponsorOnGithub => 'Patrocinar en GitHub';

  @override
  String get stayUpdated => 'Mantente al día';

  @override
  String get notifyOnComplete => 'Recibir aviso cuando terminen las descargas.';

  @override
  String get chooseTheme => 'Elige un tema';

  @override
  String get lightThemeShort => 'Claro';

  @override
  String get darkThemeShort => 'Oscuro';

  @override
  String get verifyingAccess => 'Verificando acceso';

  @override
  String get done => 'Hecho';

  @override
  String get nothingToRead => 'Nada que leer en esta página';

  @override
  String get noVoiceAvailable => 'No hay voz disponible para leer en voz alta';

  @override
  String get pauseReadingAloud => 'Pausar lectura en voz alta';

  @override
  String get resumeReadingAloud => 'Leer en voz alta';

  @override
  String get stopReadingAloud => 'Detener lectura en voz alta';

  @override
  String get speechSpeed => 'Velocidad del habla';

  @override
  String get decreaseFontSize => 'Reducir tamaño de letra';

  @override
  String get increaseFontSize => 'Aumentar tamaño de letra';

  @override
  String get close => 'Cerrar';

  @override
  String get sortLibrary => 'Ordenar biblioteca';

  @override
  String get reloadHealthData => 'Recargar datos de salud';

  @override
  String addServiceMirror(String title) {
    return 'Añadir un espejo de $title';
  }

  @override
  String get deleteMirrorTooltip => 'Eliminar espejo';

  @override
  String get ttsEngineMissing =>
      'No se encontró ningún motor de síntesis de voz. Instala uno (p. ej. Servicios de voz) en los ajustes del sistema.';

  @override
  String get previousPage => 'Página anterior';

  @override
  String get nextPage => 'Página siguiente';

  @override
  String searchingOn(String source) {
    return 'Resultados de $source';
  }

  @override
  String get sourceLibgen => 'LibGen';

  @override
  String get sourceZlib => 'Z-Library';

  @override
  String downloadFrom(String source) {
    return 'Descargando desde $source';
  }

  @override
  String get tryingNextSource =>
      'Sin resultados aquí, probando la siguiente fuente…';

  @override
  String get slowMirrorsSkipped => 'Usando espejos más rápidos';

  @override
  String whatsNewTitle(String version) {
    return 'Novedades de $version';
  }

  @override
  String get whatsNewIntro =>
      'OpenlibExtended se ha actualizado. Esto es lo que cambió.';

  @override
  String get whatsNewTabFeatures => 'Nuevas funciones';

  @override
  String get whatsNewTabSources => 'Fuentes y mirrors';

  @override
  String get whatsNewProvidersHint =>
      'Esta versión añade nuevos proveedores de búsqueda y mirrors. Actualiza tu lista para eliminar los mirrors muertos y añadir los nuevos; los tres proveedores quedarán activados.';

  @override
  String get whatsNewUpdateInstances => 'Actualizar lista de mirrors';

  @override
  String get whatsNewInstancesUpdated => 'Lista de mirrors actualizada';

  @override
  String get whatsNewContinue => 'Continuar';

  @override
  String get whatsNewFeatureSpeed =>
      'Las descargas empiezan más rápido: sin sondear mirrors, servidores rápidos primero y las puertas IPFS lentas al final.';

  @override
  String get whatsNewFeatureSourceLabels =>
      'Cada resultado de búsqueda y cada descarga muestra ahora de qué catálogo proviene.';

  @override
  String get whatsNewFeatureCovers =>
      'Las portadas de LibGen que faltan se obtienen de la página de detalle del libro.';

  @override
  String get mirrorsTitle => 'Espejos';

  @override
  String get automaticMirrorOrder => 'Orden automático de espejos';

  @override
  String get automaticMirrorOrderSubtitle =>
      'Primero protección más simple, luego el espejo accesible más rápido. Recomendado.';

  @override
  String get manualMirrorOrderSubtitle =>
      'Manual: usa las flechas para fijar tu propio orden.';

  @override
  String get mirrorLibgenSubtitle =>
      'Descargas rápidas sin verificación cuando hay un espejo activo';

  @override
  String get mirrorZlibSubtitle =>
      'Los espejos DiamWall se resuelven en segundo plano';

  @override
  String get mirrorWelibSubtitle =>
      'Catálogo de respaldo amplio (la búsqueda requiere captcha)';

  @override
  String get mirrorListUpToDate => 'La lista de espejos está actualizada';

  @override
  String mirrorListUpdatedCount(int count) {
    return 'Lista de espejos actualizada: $count cambio(s)';
  }

  @override
  String get mirrorCatalogUnreachable =>
      'No se pudo acceder a los directorios de espejos';

  @override
  String refreshFailed(String error) {
    return 'Error al actualizar: $error';
  }

  @override
  String get noMirrorsReported => 'Sin espejos disponibles';

  @override
  String get noMirrorsReportedSubtitle =>
      'El directorio no tiene entradas o es inaccesible.';

  @override
  String get couldNotLoadMirrors => 'No se pudieron cargar los espejos';

  @override
  String get reportedDownNeverContacted => 'caído · omitido';

  @override
  String get mirrorFooterNote =>
      'Los espejos provienen de open-slum.org, open-slum.pages.dev, Awesome-Zlibrary y tus espejos fijados.';

  @override
  String get moveUp => 'Subir';

  @override
  String get moveDown => 'Bajar';

  @override
  String get probeMirrorsTooltip => 'Probar conectividad local';

  @override
  String get probingMirrors => 'Probando conectividad de espejos…';

  @override
  String probeSummary(int reachable, int total) {
    return '$reachable/$total espejos accesibles localmente';
  }

  @override
  String get customPinnedBadge => 'Fijado';

  @override
  String get circuitTrippedBadge => 'Enfriando';

  @override
  String get locallyUnreachableBadge => 'Bloqueado';

  @override
  String get protectionDiamwall => 'DiamWall';

  @override
  String get protectionDdosGuard => 'DDoS-Guard';

  @override
  String get protectionCloudflare => 'Cloudflare';

  @override
  String get protectionUnknown => 'Protegido';

  @override
  String get slumStatusUp => 'ACTIVO';

  @override
  String get slumStatusProtected => 'PROTEGIDO';

  @override
  String get slumStatusDegraded => 'INESTABLE';

  @override
  String get slumStatusDown => 'CAÍDO';

  @override
  String get slumStatusUnknown => 'DESCONOCIDO';

  @override
  String get searchHint => 'Buscar';

  @override
  String get filterTypeLabel => 'Tipo';

  @override
  String get filterSortLabel => 'Ordenar por';

  @override
  String get filterFileTypeLabel => 'Formato';

  @override
  String get filterLanguageLabel => 'Idioma';

  @override
  String get filterYearLabel => 'Año de publicación';

  @override
  String get filterAll => 'Todos';

  @override
  String get filterLanguageChinese => '中文 (Chino)';

  @override
  String get syncTraditionalSimplified => 'Simp/Trad';

  @override
  String get syncTraditionalSimplifiedHint =>
      'Buscar variantes en chino simplificado y tradicional';

  @override
  String get clearFilters => 'Limpiar filtros';

  @override
  String get streamingSearching => 'Buscando fuentes habilitadas en paralelo…';

  @override
  String get providerStatusSearching => 'Buscando';

  @override
  String providerStatusResults(int count) {
    return '$count';
  }

  @override
  String get providerStatusFailed => 'Error';

  @override
  String providerStatusRateLimited(int seconds) {
    return 'Límite (${seconds}s)';
  }

  @override
  String activeFiltersBar(String summary) {
    return 'Filtros: $summary';
  }

  @override
  String get exportBackupTitle => 'Exportar copia';

  @override
  String get exportBackupSubtitle => 'Guardar datos en un archivo';

  @override
  String get importBackupTitle => 'Importar copia';

  @override
  String get importBackupSubtitle => 'Restaurar datos desde un archivo';

  @override
  String get downloadsHeader => 'Descargas';

  @override
  String get downloadVerify => 'Verificar';

  @override
  String get downloadStatusQueued => 'En cola';

  @override
  String get downloadStatusFetchingMirrors => 'Buscando espejos…';

  @override
  String get downloadStatusDownloadingMirrors => 'Resolviendo enlace…';

  @override
  String get downloadStatusDownloading => 'Descargando';

  @override
  String get downloadStatusPaused => 'Pausado';

  @override
  String get downloadStatusVerifying => 'Verificando';

  @override
  String get downloadStatusCompleted => 'Completado';

  @override
  String get downloadStatusFailed => 'Error';

  @override
  String get downloadStatusCancelled => 'Cancelado';

  @override
  String get errorTitleNoInternet => 'Sin conexión a Internet';

  @override
  String get errorTitleCloudflare => 'Acceso bloqueado';

  @override
  String get errorTitleForbidden => 'Acceso denegado';

  @override
  String get errorTitleTimeout => 'Tiempo de espera agotado';

  @override
  String get errorTitleServerUnavailable => 'Servicio no disponible';

  @override
  String get errorTitleRateLimited => 'Demasiadas solicitudes (429)';

  @override
  String get errorTitleDns => 'Error de resolución DNS';

  @override
  String get errorTitleSsl => 'Error de conexión segura';

  @override
  String get errorTitleUnknown => 'Algo salió mal';

  @override
  String errorMsgRateLimited(int seconds) {
    return 'Demasiadas solicitudes (HTTP 429). Esperando ${seconds}s.';
  }

  @override
  String get errorSolutionRateLimited =>
      '• Espere a que finalice el tiempo de espera\n• Cambie temporalmente a otra fuente arriba\n• Evite búsquedas repetidas rápidas';

  @override
  String get errorSolutionNoInternet =>
      '• Compruebe Wi-Fi o datos móviles\n• Si usa proxy/VPN, verifique la conexión';

  @override
  String get errorSolutionCloudflare =>
      '• Pulse Verificar en navegador abajo\n• Pruebe otro espejo en Ajustes > Espejos';

  @override
  String get errorSolutionTimeout =>
      '• Pruebe la conectividad en Ajustes > Espejos\n• Añada un espejo personalizado accesible';

  @override
  String get errorSolutionDns =>
      '• Dominio posiblemente bloqueado o con fallo DNS\n• Pruebe espejos o añada uno personalizado';

  @override
  String get suggestedSolutions => 'Soluciones sugeridas';

  @override
  String technicalDetailsLabel(String details) {
    return 'Error: $details';
  }

  @override
  String get mirrorAlreadyExists => 'Espejo fijado con máxima prioridad';

  @override
  String get customMirrorUrlHint =>
      'ej. z-lib.example.com o https://mirror.example';

  @override
  String get zlibAccountTitle => 'Cuenta y cuota de Z-Library';

  @override
  String get zlibNotSignedIn =>
      'Z-Library: modo invitado (toca para iniciar sesión)';

  @override
  String get zlibLoginTitle => 'Iniciar sesión en Z-Library';

  @override
  String get zlibEmailLabel => 'Correo electrónico';

  @override
  String get zlibPasswordLabel => 'Contraseña';

  @override
  String get zlibSignInButton => 'Iniciar sesión';

  @override
  String get zlibSignOutButton => 'Cerrar sesión';

  @override
  String get zlibWebLoginTab => 'WebView';

  @override
  String get zlibTokenLoginTab => 'Token';

  @override
  String get zlibPasswordLoginTab => 'Contraseña';

  @override
  String get zlibUserIdLabel => 'User ID (remix_userid)';

  @override
  String get zlibUserKeyLabel => 'User Key (remix_userkey)';

  @override
  String zlibQuotaSummary(int used, int limit, int remaining) {
    return 'Restantes: $remaining / $limit hoy (usados $used)';
  }

  @override
  String zlibQuotaPremiumSummary(int used, int limit, int remaining) {
    return 'Premium · Restantes: $remaining / $limit (usados $used)';
  }

  @override
  String get zlibQuotaStaleTag => 'caché';

  @override
  String get zlibQuotaExhaustedHint =>
      'Cuota diaria agotada — usa LibGen o espera al reinicio';

  @override
  String get zlibQuotaPending => 'Conectado · Toca para actualizar cuota';

  @override
  String get zlibLoginSuccess => 'Sesión iniciada en Z-Library';

  @override
  String zlibLoginFailed(String error) {
    return 'Error al iniciar sesión: $error';
  }

  @override
  String get zlibRefreshQuota => 'Actualizar cuota';

  @override
  String get zlibWebLoginHint =>
      'Inicia sesión abajo; las credenciales se cifran con Android Keystore.';

  @override
  String get zlibWebCheckCookieButton => 'Leer sesión ahora';

  @override
  String get zlibTokenLoginHint =>
      'Pega remix_userid y remix_userkey. Se guardan cifrados localmente.';

  @override
  String zlibSignedInAccount(String account) {
    return 'Conectado: $account';
  }

  @override
  String zlibRateLimitCooldown(int seconds) {
    return 'Pausa Z-Library: ${seconds}s';
  }

  @override
  String get refusalTitleLoginRequired => 'Z-Library requiere iniciar sesión';

  @override
  String get refusalTitleDailyLimit => 'Cuota diaria alcanzada';

  @override
  String get refusalTitleFirewall517 =>
      'Espejo bloqueado por cortafuegos (517)';

  @override
  String get refusalTitleRateLimited => 'Demasiadas solicitudes (429)';

  @override
  String get refusalActionSignIn => 'Iniciar sesión en Z-Library';

  @override
  String get refusalActionSwitchLibgen => 'Buscar en LibGen sin límite';

  @override
  String get refusalActionSwitchMirror => 'Cambiar y probar espejos';

  @override
  String get refusalActionOpenMirrors => 'Abrir ajustes de espejos';

  @override
  String get einkModeTitle => 'Modo pantalla E-Ink';

  @override
  String get einkModeSubtitle =>
      'Fondo blanco puro, texto y bordes negros, sin animaciones, listas paginadas, progreso cada 3s';

  @override
  String get reduceAnimationsTitle => 'Reducir animaciones';

  @override
  String get reduceAnimationsSubtitle =>
      'Desactiva transiciones y animaciones continuas';

  @override
  String get reduceAnimationsAutoLowRam =>
      'Activado automáticamente en dispositivos con menos de 6 GB RAM';

  @override
  String get einkHideCoversTitle => 'Ocultar portadas en modo E-Ink';

  @override
  String get einkHideCoversSubtitle =>
      'Ocultar miniaturas solo en listas (los detalles siempre muestran la portada)';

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
    return 'Página $current / $total';
  }

  @override
  String get einkPrevPage => 'Anterior';

  @override
  String get einkNextPage => 'Siguiente';

  @override
  String get einkDownloadedTag => 'Descargado';

  @override
  String get displayModeSetupTitle => 'Elige modo de pantalla';

  @override
  String get displayModeColorOption => 'Teléfono / Tablet a color';

  @override
  String get displayModeEinkOption => 'Lector E-Ink';

  @override
  String get useDefaultFolderFallback => 'Usar carpeta predeterminada';

  @override
  String get createDownloadsFolderButton =>
      'Conceder permiso y crear Download/BookFinder';

  @override
  String get pickOtherFolderButton => 'Elegir otra carpeta';

  @override
  String get storagePermissionRequired =>
      'Concede el permiso de almacenamiento o elige otra carpeta abajo.';

  @override
  String get previousStep => 'Atrás';

  @override
  String get storageFolderRequiredHint =>
      'Elige una carpeta visible para guardar tus libros.';

  @override
  String get storageSelectedSafHint =>
      'Acceso persistente guardado mediante Android SAF.';

  @override
  String get probeLocalReachable => 'Accesible';

  @override
  String get probeChallengeSolvable => 'Verificación automática';

  @override
  String get probeFirewall517 => 'Cortafuegos (517)';

  @override
  String get manualVerifyBanner =>
      'Completa la verificación abajo. Si no vuelve automáticamente al aprobarla, pulsa Listo.';

  @override
  String get manualVerifyMirrorTooltip => 'Verificación manual en WebView';

  @override
  String get manualVerifySuccess =>
      'Verificación completada; el espejo se ha marcado como prioritario.';

  @override
  String get downloadPreparing =>
      'Preparando enlace de descarga, espera un momento…';

  @override
  String get downloadPreparingButton => 'Preparando…';

  @override
  String downloadInProgressPercent(int percent) {
    return 'Descargando $percent%';
  }

  @override
  String get downloadAlreadyInProgress => 'Este libro ya se está descargando';

  @override
  String get fastDownloadStartedBackground =>
      'Descarga rápida iniciada en segundo plano';

  @override
  String get manualDownload => 'Descarga manual';

  @override
  String get emptyDownloadHistory => 'Aún no hay libros descargados';

  @override
  String get noMatchingDownloads => 'Ninguna descarga coincide con tu búsqueda';

  @override
  String get openWithReader => 'Abrir con lector';

  @override
  String get viewDetails => 'Ver detalles';

  @override
  String get sortDateNewest => 'Más recientes primero';

  @override
  String get sortDateOldest => 'Más antiguos primero';

  @override
  String get sortTitleAZ => 'Título (A-Z)';

  @override
  String get sortTitleZA => 'Título (Z-A)';

  @override
  String get sortAuthorAZ => 'Autor (A-Z)';

  @override
  String get sortSizeLargest => 'Tamaño (mayor a menor)';

  @override
  String get sortSizeSmallest => 'Tamaño (menor a mayor)';

  @override
  String get bookLanguageLabel => 'Idioma';

  @override
  String get providerStatusChallenge => 'Verificar';

  @override
  String get providerHaodooSubtitle =>
      'Clásicos chinos gratuitos sin inicio de sesión (EPUB directo)';

  @override
  String get providerKgbookSubtitle =>
      'Libros chinos modernos sin inicio de sesión (EPUB/PDF directo)';

  @override
  String downloadWaitingQueueSeconds(int seconds) {
    return 'En cola (${seconds}s)...';
  }

  @override
  String get waitInBackground => 'Esperar en segundo plano';

  @override
  String waitInBackgroundBanner(int seconds) {
    return 'Verificado · En cola (~${seconds}s). Puedes esperar en segundo plano.';
  }

  @override
  String get waitInBackgroundBannerUnknown =>
      'Verificado · Esperando enlace. Puedes esperar en segundo plano.';

  @override
  String get backgroundWaitResumed => 'Esperando el turno en segundo plano';

  @override
  String downloadQueueWaiting(int seconds) {
    return 'Waiting ${seconds}s — you can keep browsing';
  }

  @override
  String get downloadWaitInBackground => 'Wait in background';

  @override
  String get navRankings => 'Rankings';

  @override
  String get edit => 'Editar';

  @override
  String get mirrorTestButton => 'Probar';

  @override
  String get mirrorTestTitle => 'Prueba de espejos y nodos';

  @override
  String get sourceDisabledLabel => 'Desactivado';

  @override
  String get mirrorStatusReady => 'Disponible';

  @override
  String get mirrorStatusOnline => 'En línea';

  @override
  String get mirrorStatusUntested => 'Sin probar';

  @override
  String get mirrorStatusProbing => 'Probando…';

  @override
  String get mirrorStatusRestricted => 'No disponible';

  @override
  String mirrorSummaryReachable(int reachable, int total, int latency) {
    return '$reachable/$total disponibles · ${latency}ms';
  }

  @override
  String mirrorSummaryReachableNoLatency(int reachable, int total) {
    return '$reachable/$total disponibles';
  }

  @override
  String mirrorSummaryChallenge(int count, int total) {
    return '$count/$total espejos requieren verificación';
  }

  @override
  String mirrorSummaryOnline(int count, int total) {
    return '$count/$total espejos en línea';
  }

  @override
  String directSiteReachable(String host, int latency) {
    return 'Directo · $host · ${latency}ms';
  }

  @override
  String directSiteUntested(String host) {
    return 'Sitio directo · $host';
  }

  @override
  String directSiteUnreachable(String host) {
    return 'Directo · $host inaccesible';
  }

  @override
  String get directSourcesSection => 'Fuentes chinas directas';

  @override
  String get searchFiltersTitle => 'Filtros de búsqueda';

  @override
  String get accountAndDownloadsSection => 'Cuenta y descargas';

  @override
  String get descriptionHeading => 'Descripción';

  @override
  String get aboutThisEbook => 'Acerca de este libro electrónico';

  @override
  String get runSpeedTest => 'Probar velocidad';

  @override
  String get allSourcesTab => 'Todo';

  @override
  String get filtersButtonLabel => 'Filtros';

  @override
  String filtersActiveCount(int count) {
    return 'Filtros ($count)';
  }

  @override
  String get searchPromptEmpty => 'Introduce un título, autor o palabra clave';

  @override
  String noResultsInSource(String source) {
    return 'Sin resultados en $source';
  }

  @override
  String get showAllResults => 'Ver todos los resultados';

  @override
  String get settingsDownloadsAndReader => 'Descargas y lector';

  @override
  String get settingsDisplayAndEink => 'Apariencia y E-Ink';

  @override
  String get settingsAboutAndLogs => 'Acerca de y diagnóstico';

  @override
  String get mirrorNodesButton => 'Nodos';

  @override
  String probeSingleSourceTooltip(String source) {
    return 'Probar $source';
  }

  @override
  String get zlibGuestCompact => 'Invitado · Toca para iniciar sesión';

  @override
  String zlibQuotaCompact(int remaining, int limit) {
    return 'Quedan $remaining/$limit';
  }

  @override
  String get zlibQuotaExhaustedCompact => 'Límite alcanzado';

  @override
  String zlibPremiumCompact(int remaining, int limit) {
    return 'Premium · $remaining/$limit';
  }

  @override
  String get zlibSignedInCompact => 'Conectado';

  @override
  String get probingShort => 'Probando...';

  @override
  String sourceNodesAvailable(int reachable, int total) {
    return '$reachable/$total nodos';
  }

  @override
  String get platformWeRead => 'WeRead';

  @override
  String get platformDouban => 'Douban';

  @override
  String get platformFanqie => 'Fanqie';

  @override
  String get copyLink => 'Copiar enlace';

  @override
  String get cloudDriveBadge => 'Nube';

  @override
  String get openYabookWebDownload => 'Abrir en Yabook';

  @override
  String get noCoverLabel => 'Sin portada';

  @override
  String get metaFormatLabel => 'Formato';

  @override
  String get metaSizeLabel => 'Tamaño';

  @override
  String get metaYearLabel => 'Año';
}
