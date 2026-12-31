// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String readerForFormat(String format) {
    return '$format 阅读器';
  }

  @override
  String get builtInReader => '内置阅读器';

  @override
  String get askEveryTime => '每次询问';

  @override
  String get systemDefaultReader => '系统默认应用';

  @override
  String get readerSaveFailed => '无法保存阅读器设置，请重试。';

  @override
  String get readerLoadFailed => '无法加载阅读器设置，点击重试。';

  @override
  String get readerListFailed => '无法获取已安装的阅读器列表。';

  @override
  String get readerListLoading => '正在加载已安装的阅读器…';

  @override
  String get readerOpenHint => '点击“打开”时将使用此应用。';

  @override
  String get readerLoading => '正在打开阅读器…';

  @override
  String get readerUnavailable => '阅读器不可用';

  @override
  String get readerOpenFailed => '无法打开所选阅读器，请在设置中更换其他应用。';

  @override
  String get noDescriptionAvailable => '暂无简介';

  @override
  String get searchSource => '搜索来源';

  @override
  String get automaticSource => '自动（并发搜索已启用书源）';

  @override
  String get appTitle => 'BookFinder';

  @override
  String get navHome => '首页';

  @override
  String get navSearch => '搜书';

  @override
  String get navMyLibrary => '下载历史';

  @override
  String get navSettings => '设置';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get add => '添加';

  @override
  String get delete => '删除';

  @override
  String get retry => '重试';

  @override
  String get advancedSearch => '高级检索';

  @override
  String get author => '作者';

  @override
  String get publisher => '出版社';

  @override
  String get searchLibraryHint => '搜索下载历史（书名、作者、格式）';

  @override
  String get newCollection => '新建分类';

  @override
  String get noResultsFound => '未找到相关结果';

  @override
  String resultsFor(String query) {
    return '“$query”的搜索结果';
  }

  @override
  String get followSystem => '跟随系统';

  @override
  String get lightTheme => '浅色主题';

  @override
  String get darkTheme => '深色主题';

  @override
  String get languageSetting => '界面语言';

  @override
  String get systemLanguage => '跟随系统语言';

  @override
  String get enableNotifications => '开启下载通知';

  @override
  String get notificationsExplanation =>
      'BookFinder 需要通知权限以在后台展示下载进度，方便您在切换应用时掌握书籍下载状态。';

  @override
  String get maybeLater => '稍后再说';

  @override
  String get enable => '立即开启';

  @override
  String get statusUnread => '未读';

  @override
  String get statusInProgress => '在读';

  @override
  String get statusCompleted => '已读完';

  @override
  String get collectionNameHint => '例如：最爱、科幻、技术';

  @override
  String get manageCollectionsHint => '长按任意书籍可管理所属分类';

  @override
  String get results => '搜索结果';

  @override
  String get loading => '加载中...';

  @override
  String get unknown => '未知';

  @override
  String get about => '关于';

  @override
  String get aboutDescription => '开源电子书检索与下载客户端，支持多书源搜索、墨水屏适配与外置阅读器。';

  @override
  String get aboutForkNote =>
      '基于 warreth/OpenlibExtended 并针对中文检索、国内镜像容灾与墨水屏体验重构增强。';

  @override
  String get aboutOriginalNote =>
      '上游原始项目由 dstark5 (Openlib) 与 warreth (OpenlibExtended) 创建。';

  @override
  String get version => '版本';

  @override
  String get github => 'GitHub 仓库';

  @override
  String get thisForkByWarreth => '上游仓库 (warreth)';

  @override
  String get reportAnIssue => '问题反馈';

  @override
  String get originalProject => '原始项目 (dstark5)';

  @override
  String get licence => '开源协议';

  @override
  String get gplLicense => 'AGPL v3.0 协议';

  @override
  String couldNotLaunch(String url) {
    return '无法打开链接 $url';
  }

  @override
  String get settingsTitle => '设置';

  @override
  String get searchProvidersSection => '书源与镜像';

  @override
  String get libraryInstancesSection => '书库与实例';

  @override
  String get appearanceSection => '外观与显示';

  @override
  String get generalSection => '通用设置';

  @override
  String get readerSection => '外置阅读器';

  @override
  String get advancedSection => '高级选项';

  @override
  String get backupSection => '备份与恢复';

  @override
  String get updatesSection => '应用更新';

  @override
  String get aboutSection => '关于软件';

  @override
  String get archiveInstance => 'Anna\'s Archive 镜像';

  @override
  String get mirrorsAndProviders => '镜像节点管理';

  @override
  String get fontSizeTitle => '字体缩放';

  @override
  String scaleValue(String value) {
    return '缩放比例：${value}x';
  }

  @override
  String get preview => '效果预览';

  @override
  String get storageLocation => '下载与存储目录';

  @override
  String get openPdfExternally => '使用外置应用打开 PDF';

  @override
  String get useDefaultPdfViewer => '调用系统默认 PDF 阅读器';

  @override
  String get openEpubExternally => '使用外置应用打开 EPUB';

  @override
  String get useDefaultEpubReader => '调用系统默认 EPUB 阅读器';

  @override
  String get manualDownloadButton => '显示手动下载按钮';

  @override
  String get backgroundVerification => '后台自动完成人机校验';

  @override
  String get backgroundVerificationHint =>
      '在后台静默通过站点防火墙验证；若部分机型频繁失败，可关闭此项改为弹窗手动验证';

  @override
  String get backgroundVerificationFix =>
      '若人机校验反复失败，可前往“设置”关闭“后台自动完成人机校验”，改用可见页面完成验证。';

  @override
  String get showManualDownloadHint => '在详情页提供手动提取下载链接入口';

  @override
  String get aboutOpenlib => '关于 BookFinder';

  @override
  String get redoOnboarding => '重新运行初始化向导';

  @override
  String get resetAppSetup => '重新配置语言、存储与首选项';

  @override
  String get exportLogs => '导出诊断日志';

  @override
  String get shareDiagnosticLogs => '导出最近 5 分钟的运行日志';

  @override
  String failedExportLogs(String error) {
    return '导出日志失败：$error';
  }

  @override
  String get instanceChanged => '镜像已切换';

  @override
  String rankingFailed(String error) {
    return '测速排序失败：$error';
  }

  @override
  String get autoRankInstances => '自动优选镜像';

  @override
  String get sortBySpeedOnStartup => '启动时自动按连通性与速度排序';

  @override
  String get rankInstancesNow => '立即测速排序';

  @override
  String onLatestVersion(String version) {
    return '当前已是最新版本（$version）';
  }

  @override
  String failedCheckUpdates(String error) {
    return '检查更新失败：$error';
  }

  @override
  String get includeBetaUpdates => '接收测试版更新';

  @override
  String get getPreReleaseVersions => '包含预发布版本';

  @override
  String get checkForUpdates => '检查更新';

  @override
  String get backupSaved => '备份已保存';

  @override
  String failedExportBackup(String error) {
    return '导出备份失败：$error';
  }

  @override
  String get backupRestored => '备份已恢复';

  @override
  String failedImportBackup(String error) {
    return '导入备份失败：$error';
  }

  @override
  String get atLeastOneSource => '至少需要保留一个启用的搜索引擎';

  @override
  String rankedFastest(String name, String time) {
    return '测速完成！最快节点：$name (${time}ms)';
  }

  @override
  String get rankingComplete => '测速完成';

  @override
  String get providerLibgenCatalog => '直链免验证，速度快';

  @override
  String get providerZlibMirrors => '海量中文馆藏，支持后台防爬求解';

  @override
  String get themeTitle => '主题外观';

  @override
  String get saveBackupTitle => '保存备份文件';

  @override
  String get pickBackupFile => '选择备份文件';

  @override
  String get notABackup => '所选文件不是有效的备份数据';

  @override
  String get mirrorsTestedRanked => '镜像已测试并按速度重新排序';

  @override
  String testingFailed(String error) {
    return '测速失败：$error';
  }

  @override
  String get addCustomMirror => '添加自定义镜像';

  @override
  String get nameLabel => '名称';

  @override
  String get nameHint => '例如：我的 Z-Library 备用域名';

  @override
  String get serviceLabel => '所属书源';

  @override
  String get urlLabel => '镜像网址';

  @override
  String get urlHint => 'https://example.com';

  @override
  String get pleaseFillAllFields => '请填写完整信息';

  @override
  String get enterValidUrl => '请输入有效的 http:// 或 https:// 网址';

  @override
  String get mirrorAdded => '自定义镜像添加成功';

  @override
  String get deleteMirror => '删除镜像';

  @override
  String deleteMirrorConfirm(String name) {
    return '确定要删除镜像“$name”吗？';
  }

  @override
  String get mirrorDeleted => '镜像已删除';

  @override
  String get cannotDeleteDefaultMirrors => '无法删除内置目录镜像';

  @override
  String get manageMirrors => '镜像管理';

  @override
  String get noMirrorsAvailable => '暂无可用镜像';

  @override
  String errorLabel(String error) {
    return '错误：$error';
  }

  @override
  String get addMirror => '添加镜像';

  @override
  String get testRankMirrors => '测速并排序镜像';

  @override
  String get unreachable => '不可达';

  @override
  String get open => '打开';

  @override
  String get unableToOpenFile => '无法打开文件，请确认已安装对应格式阅读器';

  @override
  String get openInSite => '在网页中打开';

  @override
  String get bookDeleted => '书籍已删除';

  @override
  String get deleteBook => '删除书籍';

  @override
  String get deletePermanentWarning => '删除后将永久移除本地文件，无法恢复。';

  @override
  String get tryAgain => '重试';

  @override
  String get showBlockedContent => '查看拦截页面详情';

  @override
  String get verifyInBrowser => '在浏览器中验证';

  @override
  String get manualVerificationRequired => '需要手动人机验证';

  @override
  String get systemBrowser => '系统浏览器';

  @override
  String get embeddedBrowser => '内置浏览器';

  @override
  String get unableToOpenVerification => '无法打开验证页面：缺少目标地址';

  @override
  String get blockedPageContent => '受限页面内容';

  @override
  String get copiedToClipboard => '已复制到剪贴板';

  @override
  String get gotIt => '知道了';

  @override
  String get copy => '复制';

  @override
  String get tryUsingVpn => '网络或节点排查建议';

  @override
  String get trending => '热门推荐';

  @override
  String get genres => '分类浏览';

  @override
  String get copiedBookPath => '已复制本地文件路径';

  @override
  String get pauseDownload => '暂停下载';

  @override
  String get resumeDownload => '继续下载';

  @override
  String get cancelDownload => '取消下载';

  @override
  String get copiedBookLink => '已复制书籍链接';

  @override
  String get noMirrors => '暂无可用下载线路';

  @override
  String get downloadLinksFailed => '获取下载链接失败，请重试或切换其他书源。';

  @override
  String get addToMyLibrary => '下载';

  @override
  String get downloadStartedBackground => '已开始后台下载';

  @override
  String get bookDownloaded => '书籍下载完成';

  @override
  String get selectStorageToContinue => '请先选择下载存储目录';

  @override
  String get getStarted => '开始使用';

  @override
  String get next => '下一步';

  @override
  String get welcomeTitle => '欢迎使用 BookFinder';

  @override
  String get welcomeSubtitle => '专为找书与墨水屏阅读器打磨的免费开源客户端。';

  @override
  String get whereToStoreBooks => '书籍保存在哪里？';

  @override
  String get noPathSelected => '尚未选择目录';

  @override
  String get selectFolder => '选择文件夹';

  @override
  String get storageScanNote => '应用仅读写您选定目录下的电子书，不会扫描无关系统目录。';

  @override
  String get automaticUpdates => '自动更新';

  @override
  String get skipVersion => '跳过此版本';

  @override
  String get remindLater => '稍后提醒';

  @override
  String get updateNow => '立即更新';

  @override
  String get enableAutoUpdates => '开启自动更新检查';

  @override
  String get autoUpdatesFdroidNote => '如通过应用商店安装，建议由商店统一管理更新。';

  @override
  String get enableBetaUpdatesOnboarding => '接收测试版更新';

  @override
  String get betaUpdatesNote => '抢先体验最新功能特性。';

  @override
  String get supportThisApp => '开源致谢';

  @override
  String get sponsorPitch => '感谢开源社区贡献者持续维护镜像监控与阅读器生态。';

  @override
  String get sponsorOnGithub => '前往 GitHub 仓库';

  @override
  String get stayUpdated => '下载进度通知';

  @override
  String get notifyOnComplete => '书籍下载完成时发送系统通知。';

  @override
  String get chooseTheme => '选择界面主题';

  @override
  String get lightThemeShort => '浅色';

  @override
  String get darkThemeShort => '深色';

  @override
  String get verifyingAccess => '人机校验';

  @override
  String get done => '完成';

  @override
  String get nothingToRead => '当前页无可朗读文本';

  @override
  String get noVoiceAvailable => '未找到可用的语音引擎';

  @override
  String get pauseReadingAloud => '暂停朗读';

  @override
  String get resumeReadingAloud => '朗读';

  @override
  String get stopReadingAloud => '停止朗读';

  @override
  String get speechSpeed => '朗读语速';

  @override
  String get decreaseFontSize => '减小字号';

  @override
  String get increaseFontSize => '增大字号';

  @override
  String get close => '关闭';

  @override
  String get sortLibrary => '排序方式';

  @override
  String get reloadHealthData => '刷新镜像状态';

  @override
  String addServiceMirror(String title) {
    return '添加 $title 自定义镜像';
  }

  @override
  String get deleteMirrorTooltip => '删除镜像';

  @override
  String get ttsEngineMissing => '未检测到语音引擎';

  @override
  String get previousPage => '上一页';

  @override
  String get nextPage => '下一页';

  @override
  String searchingOn(String source) {
    return '结果来自 $source';
  }

  @override
  String get sourceLibgen => 'LibGen';

  @override
  String get sourceZlib => 'Z-Library';

  @override
  String downloadFrom(String source) {
    return '正在从 $source 下载';
  }

  @override
  String get tryingNextSource => '正在并发查询各书源结果…';

  @override
  String get slowMirrorsSkipped => '已自动跳过慢速节点';

  @override
  String whatsNewTitle(String version) {
    return '$version 更新说明';
  }

  @override
  String get whatsNewIntro => 'BookFinder 已更新，以下是主要改进：';

  @override
  String get whatsNewTabFeatures => '新特性';

  @override
  String get whatsNewTabSources => '书源与镜像';

  @override
  String get whatsNewProvidersHint => '更新镜像列表可自动剔除失效域名并启用全部已支持的电子书目录。';

  @override
  String get whatsNewUpdateInstances => '更新镜像列表';

  @override
  String get whatsNewInstancesUpdated => '镜像列表已更新';

  @override
  String get whatsNewContinue => '继续';

  @override
  String get whatsNewFeatureSpeed => '本地测速优选，优先直连高速镜像节点。';

  @override
  String get whatsNewFeatureSourceLabels => '每条搜索结果均清晰标注来源书库。';

  @override
  String get whatsNewFeatureCovers => '自动优化中文检索与多源结果合并体验。';

  @override
  String get mirrorsTitle => '镜像节点管理';

  @override
  String get automaticMirrorOrder => '自动排序镜像';

  @override
  String get automaticMirrorOrderSubtitle => '优先使用直连且本地测速最快的可用节点（推荐）';

  @override
  String get manualMirrorOrderSubtitle => '手动排序：点击上下箭头自定义节点优先级';

  @override
  String get mirrorLibgenSubtitle => '直连免验证，镜像可用时下载速度最快';

  @override
  String get mirrorZlibSubtitle => '支持后台防爬求解，中文书目丰富';

  @override
  String get mirrorWelibSubtitle => '大书库兜底源，搜索需在浏览器完成人机验证';

  @override
  String get mirrorListUpToDate => '镜像列表已是最新';

  @override
  String mirrorListUpdatedCount(int count) {
    return '镜像列表已更新：$count 项变更';
  }

  @override
  String get mirrorCatalogUnreachable => '无法连接镜像目录源，暂无可用节点列表';

  @override
  String refreshFailed(String error) {
    return '刷新失败：$error';
  }

  @override
  String get noMirrorsReported => '暂无镜像节点';

  @override
  String get noMirrorsReportedSubtitle => '目录源暂未收录该服务或当前网络不可达。';

  @override
  String get couldNotLoadMirrors => '无法加载镜像列表';

  @override
  String get reportedDownNeverContacted => '节点已离线 · 自动跳过';

  @override
  String get mirrorFooterNote =>
      '镜像列表聚合自 open-slum.org、open-slum.pages.dev、Awesome-Zlibrary 与自定义置顶域名。离线或连续报错熔断的节点会自动跳过；自定义镜像拥有最高优先级且永不自动降级。';

  @override
  String get moveUp => '上移';

  @override
  String get moveDown => '下移';

  @override
  String get probeMirrorsTooltip => '本地连通性测速';

  @override
  String get probingMirrors => '正在并发检测本地镜像连通性…';

  @override
  String probeSummary(int reachable, int total) {
    return '测速完成：$reachable/$total 个镜像在当前网络可用';
  }

  @override
  String get customPinnedBadge => '自定义置顶';

  @override
  String get circuitTrippedBadge => '熔断冷却中';

  @override
  String get locallyUnreachableBadge => '本地不可达';

  @override
  String get protectionDiamwall => '防爬校验';

  @override
  String get protectionDdosGuard => 'DDoS 防护';

  @override
  String get protectionCloudflare => '需人机验证';

  @override
  String get protectionUnknown => '受保护';

  @override
  String get slumStatusUp => '在线';

  @override
  String get slumStatusProtected => '需验证';

  @override
  String get slumStatusDegraded => '节点波动';

  @override
  String get slumStatusDown => '已离线';

  @override
  String get slumStatusUnknown => '未知';

  @override
  String get searchHint => '输入书名、作者、ISBN 或关键词…';

  @override
  String get filterTypeLabel => '内容类型';

  @override
  String get filterSortLabel => '排序方式';

  @override
  String get filterFileTypeLabel => '文件格式';

  @override
  String get filterLanguageLabel => '语言筛选';

  @override
  String get filterYearLabel => '出版年份';

  @override
  String get filterAll => '全部';

  @override
  String get filterLanguageChinese => '中文 (Chinese)';

  @override
  String get syncTraditionalSimplified => '简繁同步搜';

  @override
  String get syncTraditionalSimplifiedHint => '主查询成功后自动补充繁体或简体对应结果';

  @override
  String get clearFilters => '清空筛选';

  @override
  String get streamingSearching => '正在并发检索多个书源，结果实时返回…';

  @override
  String get providerStatusSearching => '检索中';

  @override
  String providerStatusResults(int count) {
    return '$count 条';
  }

  @override
  String get providerStatusFailed => '失败';

  @override
  String providerStatusRateLimited(int seconds) {
    return '限流 ${seconds}s';
  }

  @override
  String activeFiltersBar(String summary) {
    return '筛选条件：$summary';
  }

  @override
  String get exportBackupTitle => '导出备份';

  @override
  String get exportBackupSubtitle => '导出书库、偏好设置与自定义镜像';

  @override
  String get importBackupTitle => '导入备份';

  @override
  String get importBackupSubtitle => '从备份文件恢复书库与设置';

  @override
  String get downloadsHeader => '下载队列';

  @override
  String get downloadVerify => '去验证';

  @override
  String get downloadStatusQueued => '排队中';

  @override
  String get downloadStatusFetchingMirrors => '获取下载地址…';

  @override
  String get downloadStatusDownloadingMirrors => '匹配可用线路…';

  @override
  String get downloadStatusDownloading => '下载中';

  @override
  String get downloadStatusPaused => '已暂停';

  @override
  String get downloadStatusVerifying => '校验文件…';

  @override
  String get downloadStatusCompleted => '已完成';

  @override
  String get downloadStatusFailed => '下载失败';

  @override
  String get downloadStatusCancelled => '已取消';

  @override
  String get errorTitleNoInternet => '无网络连接';

  @override
  String get errorTitleCloudflare => '需人机验证';

  @override
  String get errorTitleForbidden => '访问被拒绝';

  @override
  String get errorTitleTimeout => '请求超时';

  @override
  String get errorTitleServerUnavailable => '服务暂时不可用';

  @override
  String get errorTitleRateLimited => '请求受限 (429)';

  @override
  String get errorTitleDns => '域名解析失败';

  @override
  String get errorTitleSsl => '安全连接失败';

  @override
  String get errorTitleUnknown => '请求失败';

  @override
  String errorMsgRateLimited(int seconds) {
    return '数据源触发请求频率限制（HTTP 429），已自动暂停该书源 $seconds 秒冷却。';
  }

  @override
  String get errorSolutionRateLimited =>
      '• 请等待冷却时间结束后重新查询\n• 可先切换顶部“搜索来源”单独搜索其他书源（如 LibGen 或 Z-Library）\n• 避免短时间高频重复刷新';

  @override
  String get errorSolutionNoInternet =>
      '• 请检查设备 Wi-Fi 或移动网络是否正常\n• 若开启了代理，请确认代理节点处于可用状态';

  @override
  String get errorSolutionCloudflare =>
      '• 点击下方“在浏览器中验证”手动完成验证，或点击“查看拦截页面详情”排查原因\n• 若验证页无法弹出或仍超时，请尝试更换网络/代理节点\n• 也可前往“设置 > 节点”测速并切换其他可用镜像';

  @override
  String get errorSolutionTimeout =>
      '• 前往“设置 > 镜像节点管理”点击测速按钮，自动剔除当前网络超时节点\n• 也可添加可用的自定义置顶镜像源';

  @override
  String get errorSolutionDns =>
      '• 当前域名在本地网络可能存在 DNS 污染\n• 请在“镜像节点管理”中重新测速并优选可用镜像，或添加自定义置顶域名';

  @override
  String get suggestedSolutions => '排查与解决建议';

  @override
  String technicalDetailsLabel(String details) {
    return '错误详情：$details';
  }

  @override
  String get mirrorAlreadyExists => '已添加并置顶该自定义镜像（免自动降级）';

  @override
  String get customMirrorUrlHint =>
      '例如 z-lib.example.com 或 https://mirror.example';

  @override
  String get zlibAccountTitle => 'Z-Library 账号与额度';

  @override
  String get zlibNotSignedIn => 'Z-Library：游客模式（点击登录查看今日额度）';

  @override
  String get zlibLoginTitle => '登录 Z-Library';

  @override
  String get zlibEmailLabel => '邮箱 / 账号';

  @override
  String get zlibPasswordLabel => '密码';

  @override
  String get zlibSignInButton => '登录';

  @override
  String get zlibSignOutButton => '退出登录';

  @override
  String get zlibWebLoginTab => '网页登录';

  @override
  String get zlibTokenLoginTab => '密钥登录';

  @override
  String get zlibPasswordLoginTab => '账号密码';

  @override
  String get zlibUserIdLabel => 'User ID (remix_userid)';

  @override
  String get zlibUserKeyLabel => 'User Key (remix_userkey)';

  @override
  String zlibQuotaSummary(int used, int limit, int remaining) {
    return 'Z-Lib剩余额度：$remaining / $limit（已用 $used）';
  }

  @override
  String zlibQuotaPremiumSummary(int used, int limit, int remaining) {
    return 'Premium · Z-Lib剩余 $remaining / $limit（已用 $used）';
  }

  @override
  String get zlibQuotaStaleTag => '待刷新';

  @override
  String get zlibQuotaExhaustedHint => '今日下载额度已用完，可切换免额度 LibGen 或等待明日重置';

  @override
  String get zlibQuotaPending => '已登录 · 点击刷新 Z-Library 今日额度';

  @override
  String get zlibLoginSuccess => '已登录 Z-Library 账号';

  @override
  String zlibLoginFailed(String error) {
    return '登录失败：$error';
  }

  @override
  String get zlibRefreshQuota => '刷新额度';

  @override
  String get zlibWebLoginHint =>
      '在下方可用的 Z-Library 镜像完成登录，检测到认证 Cookie 后将通过 Android Keystore 加密保存。';

  @override
  String get zlibWebCheckCookieButton => '立即读取登录态';

  @override
  String get zlibTokenLoginHint =>
      '直接粘贴 remix_userid 与 remix_userkey；凭据仅经 Android Keystore 加密保存于本地，下载 CDN 文件绝不携带。';

  @override
  String zlibSignedInAccount(String account) {
    return '当前已登录：$account';
  }

  @override
  String zlibRateLimitCooldown(int seconds) {
    return 'Z-Library 冷却中：剩余 $seconds 秒';
  }

  @override
  String get refusalTitleLoginRequired => '该书需要登录 Z-Library 后下载';

  @override
  String get refusalTitleDailyLimit => '当前下载额度已达今日上限';

  @override
  String get refusalTitleFirewall517 => '当前镜像触发防火墙限制（517）';

  @override
  String get refusalTitleRateLimited => '请求过于频繁（429）';

  @override
  String get refusalActionSignIn => '去登录 Z-Library';

  @override
  String get refusalActionSwitchLibgen => '改用免额度 LibGen 搜索';

  @override
  String get refusalActionSwitchMirror => '切换并测速镜像节点';

  @override
  String get refusalActionOpenMirrors => '打开镜像管理';

  @override
  String get einkModeTitle => '墨水屏显示模式';

  @override
  String get einkModeSubtitle => '纯白底黑字实线边框、关闭动效、默认分页、3 秒进度节流刷新';

  @override
  String get reduceAnimationsTitle => '减弱或关闭动效';

  @override
  String get reduceAnimationsSubtitle => '关闭页面切换动画、点击涟漪与持续旋转动画';

  @override
  String get reduceAnimationsAutoLowRam => '检测到低于 6 GB 运行内存，已默认关闭系统动画';

  @override
  String get einkHideCoversTitle => '墨水屏列表隐藏封面';

  @override
  String get einkHideCoversSubtitle => '仅在搜索结果与榜单列表中隐藏封面小图（详情页始终显示封面）';

  @override
  String get lowSpecModeTitle => '低配设备性能模式';

  @override
  String get lowSpecModeSubtitle =>
      '限制图片缓存至 10 MB、降低搜索并发、跳过启动自动测速并禁用后台 WebView';

  @override
  String get lowSpecModeAutoRam => '检测到低于 1.5 GB 运行内存，已自动启用低配性能模式';

  @override
  String get uiVersionTitle => '界面版本';

  @override
  String get uiVersionLite => '极速版';

  @override
  String get uiVersionFull => '完整版';

  @override
  String get uiVersionLiteOption => '极速版（墨水屏 / 低内存推荐）';

  @override
  String get checkForUpdatesSubtitle => '从 GitHub Releases 检查是否有新版本';

  @override
  String get checkingForUpdates => '正在检查更新…';

  @override
  String upToDateMessage(String version) {
    return '当前已是最新版本（$version）';
  }

  @override
  String newVersionAvailable(String version) {
    return '发现新版本：$version';
  }

  @override
  String updateCheckFailed(String error) {
    return '检查更新失败：$error';
  }

  @override
  String get downloadUpdate => '前往下载';

  @override
  String einkPageIndicator(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String get einkPrevPage => '上一页';

  @override
  String get einkNextPage => '下一页';

  @override
  String get einkDownloadedTag => '已下载';

  @override
  String get displayModeSetupTitle => '选择屏幕适配模式';

  @override
  String get displayModeColorOption => '彩屏手机 / 平板';

  @override
  String get displayModeEinkOption => '墨水屏阅读器';

  @override
  String get useDefaultFolderFallback => '暂用应用默认目录';

  @override
  String get createDownloadsFolderButton => '授权并在 Download 下创建目录';

  @override
  String get pickOtherFolderButton => '选择其他文件夹';

  @override
  String get storagePermissionRequired => '请先授予存储权限，或点击下方选择其他文件夹';

  @override
  String get previousStep => '上一步';

  @override
  String get storageFolderRequiredHint =>
      '将在公共 Download 目录下创建 BookFinder 文件夹保存电子书，层级简单且方便外部阅读器直接访问。';

  @override
  String get storageSelectedSafHint => '已授权公共目录持久化写入权限，下载后可直接交由外置阅读器打开。';

  @override
  String get probeLocalReachable => '本地可用';

  @override
  String get probeChallengeSolvable => '需验证(支持自动过盾)';

  @override
  String get probeFirewall517 => '防火墙受限(517)';

  @override
  String get manualVerifyBanner => '请在下方完成人机验证；若通过后未自动返回，请点击右上角「完成」。';

  @override
  String get manualVerifyMirrorTooltip => '在浏览器中手动过盾';

  @override
  String get manualVerifySuccess => '手动验证已完成，已将该镜像置为可用并优先调度。';

  @override
  String get downloadPreparing => '正在获取下载地址，请稍候…';

  @override
  String get downloadPreparingButton => '准备下载中…';

  @override
  String downloadInProgressPercent(int percent) {
    return '下载中 $percent%';
  }

  @override
  String get downloadAlreadyInProgress => '该书已在下载队列中';

  @override
  String get fastDownloadStartedBackground => '已开始高速后台下载';

  @override
  String get manualDownload => '手动下载';

  @override
  String get emptyDownloadHistory => '暂无下载记录';

  @override
  String get noMatchingDownloads => '没有匹配的下载记录';

  @override
  String get openWithReader => '外部阅读器打开';

  @override
  String get viewDetails => '查看详情';

  @override
  String get sortDateNewest => '下载时间（最新优先）';

  @override
  String get sortDateOldest => '下载时间（最早优先）';

  @override
  String get sortTitleAZ => '书名（A-Z）';

  @override
  String get sortTitleZA => '书名（Z-A）';

  @override
  String get sortAuthorAZ => '作者（A-Z）';

  @override
  String get sortSizeLargest => '文件大小（从大到小）';

  @override
  String get sortSizeSmallest => '文件大小（从小到大）';

  @override
  String get bookLanguageLabel => '语言';

  @override
  String get providerStatusChallenge => '需验证';

  @override
  String get providerHaodooSubtitle => '免费繁体中文经典与武侠（免登录、EPUB/MOBI 直链下载）';

  @override
  String get providerKgbookSubtitle => '现代简体中文书库（免登录、EPUB/PDF/AZW3 直链下载）';

  @override
  String downloadWaitingQueueSeconds(int seconds) {
    return '排队等待中（约 $seconds 秒）';
  }

  @override
  String get waitInBackground => '切到后台等待';

  @override
  String waitInBackgroundBanner(int seconds) {
    return '验证已通过 · 排队约剩 $seconds 秒，可切到后台等待';
  }

  @override
  String get waitInBackgroundBannerUnknown => '验证已通过 · 正在等待下载链接，可切到后台等待';

  @override
  String get backgroundWaitResumed => '已切到后台继续等待下载';

  @override
  String downloadQueueWaiting(int seconds) {
    return '排队等待 $seconds 秒，可继续浏览';
  }

  @override
  String get downloadWaitInBackground => '后台等待';

  @override
  String get navRankings => '榜单';

  @override
  String get edit => '编辑';

  @override
  String get mirrorTestButton => '测试';

  @override
  String get mirrorTestTitle => '镜像测试与节点';

  @override
  String get sourceDisabledLabel => '已停用';

  @override
  String get mirrorStatusReady => '可用';

  @override
  String get mirrorStatusOnline => '在线';

  @override
  String get mirrorStatusUntested => '待测速';

  @override
  String get mirrorStatusProbing => '测速中…';

  @override
  String get mirrorStatusRestricted => '不可用';

  @override
  String mirrorSummaryReachable(int reachable, int total, int latency) {
    return '$reachable/$total 个镜像可用 · ${latency}ms';
  }

  @override
  String mirrorSummaryReachableNoLatency(int reachable, int total) {
    return '$reachable/$total 个镜像可用';
  }

  @override
  String mirrorSummaryChallenge(int count, int total) {
    return '$count/$total 个节点需人机验证';
  }

  @override
  String mirrorSummaryOnline(int count, int total) {
    return '$count/$total 个节点在线';
  }

  @override
  String directSiteReachable(String host, int latency) {
    return '直连 · $host · ${latency}ms';
  }

  @override
  String directSiteUntested(String host) {
    return '直连站点 · $host';
  }

  @override
  String directSiteUnreachable(String host) {
    return '直连异常 · $host';
  }

  @override
  String get directSourcesSection => '直连中文书源';

  @override
  String get searchFiltersTitle => '检索筛选';

  @override
  String get accountAndDownloadsSection => '账号与下载';

  @override
  String get descriptionHeading => '简介';

  @override
  String get aboutThisEbook => '关于此电子书';

  @override
  String get runSpeedTest => '开始测速';

  @override
  String get allSourcesTab => '全部';

  @override
  String get filtersButtonLabel => '筛选';

  @override
  String filtersActiveCount(int count) {
    return '筛选 ($count)';
  }

  @override
  String get searchPromptEmpty => '输入书名、作者或关键词开始搜索';

  @override
  String noResultsInSource(String source) {
    return '$source 暂无匹配结果';
  }

  @override
  String get showAllResults => '查看全部结果';

  @override
  String get settingsDownloadsAndReader => '下载与阅读器';

  @override
  String get settingsDisplayAndEink => '外观与墨水屏';

  @override
  String get settingsAboutAndLogs => '关于与诊断';

  @override
  String get mirrorNodesButton => '节点';

  @override
  String probeSingleSourceTooltip(String source) {
    return '测速 $source';
  }

  @override
  String get zlibGuestCompact => '未登录 · 点击登录';

  @override
  String zlibQuotaCompact(int remaining, int limit) {
    return '剩 $remaining/$limit';
  }

  @override
  String get zlibQuotaExhaustedCompact => 'Z-Lib额度已用完';

  @override
  String zlibPremiumCompact(int remaining, int limit) {
    return '会员 · 剩 $remaining/$limit';
  }

  @override
  String get zlibSignedInCompact => '已登录';

  @override
  String get probingShort => '测速中';

  @override
  String sourceNodesAvailable(int reachable, int total) {
    return '$reachable/$total 节点';
  }

  @override
  String get platformWeRead => '微信读书';

  @override
  String get platformDouban => '豆瓣读书';

  @override
  String get platformFanqie => '番茄小说';

  @override
  String get copyLink => '复制地址';

  @override
  String get cloudDriveBadge => '网盘';

  @override
  String get openYabookWebDownload => '前往雅书网页获取';

  @override
  String get noCoverLabel => '无封面';

  @override
  String get metaFormatLabel => '格式';

  @override
  String get metaSizeLabel => '大小';

  @override
  String get metaYearLabel => '年份';

  @override
  String get signOutFailed => '登录凭据未能清除，请重新退出登录。';

  @override
  String get historySyncFailed => '书籍已删除，但历史清单更新失败。';

  @override
  String get libraryDeleteFailed => '删除书籍失败，请检查存储权限。';

  @override
  String get proxyRecoveryFailed => '代理设置恢复失败，已停用代理。请重新填写并保存。';

  @override
  String get wifiTransfer => 'Wi-Fi 传书';

  @override
  String get wifiTransferError => '无法启动 Wi-Fi 传书';
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String readerForFormat(String format) {
    return '$format 閱讀器';
  }

  @override
  String get builtInReader => '內建閱讀器';

  @override
  String get askEveryTime => '每次詢問';

  @override
  String get systemDefaultReader => '系統預設應用程式';

  @override
  String get readerSaveFailed => '無法儲存閱讀器設定，請重試。';

  @override
  String get readerLoadFailed => '無法載入閱讀器設定，點按重試。';

  @override
  String get readerListFailed => '無法獲取已安裝的閱讀器列表。';

  @override
  String get readerListLoading => '正在載入已安裝的閱讀器…';

  @override
  String get readerOpenHint => '點按「開啟」時將使用此應用。';

  @override
  String get readerLoading => '正在開啟閱讀器…';

  @override
  String get readerUnavailable => '閱讀器不可用';

  @override
  String get readerOpenFailed => '無法開啟所選閱讀器，請在設定中更換其他應用。';

  @override
  String get noDescriptionAvailable => '暫無簡介';

  @override
  String get searchSource => '搜尋來源';

  @override
  String get automaticSource => '自動（併發搜尋已啟用書源）';

  @override
  String get appTitle => 'BookFinder';

  @override
  String get navHome => '首頁';

  @override
  String get navSearch => '搜書';

  @override
  String get navMyLibrary => '下載歷史';

  @override
  String get navSettings => '設定';

  @override
  String get cancel => '取消';

  @override
  String get save => '儲存';

  @override
  String get add => '新增';

  @override
  String get delete => '刪除';

  @override
  String get retry => '重試';

  @override
  String get advancedSearch => '高階檢索';

  @override
  String get author => '作者';

  @override
  String get publisher => '出版社';

  @override
  String get searchLibraryHint => '搜尋下載歷史（書名、作者、格式）';

  @override
  String get newCollection => '新建分類';

  @override
  String get noResultsFound => '未找到相關結果';

  @override
  String resultsFor(String query) {
    return '「$query」的搜尋結果';
  }

  @override
  String get followSystem => '跟隨系統';

  @override
  String get lightTheme => '淺色主題';

  @override
  String get darkTheme => '深色主題';

  @override
  String get languageSetting => '介面語言';

  @override
  String get systemLanguage => '跟隨系統語言';

  @override
  String get enableNotifications => '開啟下載通知';

  @override
  String get notificationsExplanation =>
      'BookFinder 需要通知權限以在背景展示下載進度，方便您在切換應用時掌握書籍下載狀態。';

  @override
  String get maybeLater => '稍後再說';

  @override
  String get enable => '立即開啟';

  @override
  String get statusUnread => '未讀';

  @override
  String get statusInProgress => '在讀';

  @override
  String get statusCompleted => '已讀完';

  @override
  String get collectionNameHint => '例如：最愛、科幻、技術';

  @override
  String get manageCollectionsHint => '長按任意書籍可管理所屬分類';

  @override
  String get results => '搜尋結果';

  @override
  String get loading => '載入中...';

  @override
  String get unknown => '未知';

  @override
  String get about => '關於';

  @override
  String get aboutDescription => '開源電子書檢索與下載客戶端，支援多書源搜尋、電子紙適配與外部閱讀器。';

  @override
  String get aboutForkNote =>
      '基於 warreth/OpenlibExtended 並針對中文檢索、國內鏡像容災與電子紙體驗重構增強。';

  @override
  String get aboutOriginalNote =>
      '上游原始專案由 dstark5 (Openlib) 與 warreth (OpenlibExtended) 建立。';

  @override
  String get version => '版本';

  @override
  String get github => 'GitHub 倉庫';

  @override
  String get thisForkByWarreth => '上游倉庫 (warreth)';

  @override
  String get reportAnIssue => '問題反饋';

  @override
  String get originalProject => '原始專案 (dstark5)';

  @override
  String get licence => '開源協議';

  @override
  String get gplLicense => 'AGPL v3.0 協議';

  @override
  String couldNotLaunch(String url) {
    return '無法開啟連結 $url';
  }

  @override
  String get settingsTitle => '設定';

  @override
  String get searchProvidersSection => '書源與鏡像';

  @override
  String get libraryInstancesSection => '書庫與例項';

  @override
  String get appearanceSection => '外觀與顯示';

  @override
  String get generalSection => '通用設定';

  @override
  String get readerSection => '外部閱讀器';

  @override
  String get advancedSection => '高階選項';

  @override
  String get backupSection => '備份與恢復';

  @override
  String get updatesSection => '應用更新';

  @override
  String get aboutSection => '關於軟體';

  @override
  String get archiveInstance => 'Anna\'s Archive 鏡像';

  @override
  String get mirrorsAndProviders => '鏡像節點管理';

  @override
  String get fontSizeTitle => '字型縮放';

  @override
  String scaleValue(String value) {
    return '縮放比例：${value}x';
  }

  @override
  String get preview => '效果預覽';

  @override
  String get storageLocation => '下載與儲存目錄';

  @override
  String get openPdfExternally => '使用外接應用開啟 PDF';

  @override
  String get useDefaultPdfViewer => '呼叫系統預設 PDF 閱讀器';

  @override
  String get openEpubExternally => '使用外接應用開啟 EPUB';

  @override
  String get useDefaultEpubReader => '呼叫系統預設 EPUB 閱讀器';

  @override
  String get manualDownloadButton => '顯示手動下載按鈕';

  @override
  String get backgroundVerification => '背景自動完成人機校驗';

  @override
  String get backgroundVerificationHint =>
      '在背景靜默透過站點防火牆驗證；若部分機型頻繁失敗，可關閉此項改為彈窗手動驗證';

  @override
  String get backgroundVerificationFix =>
      '若人機校驗反覆失敗，可前往「設定」關閉「背景自動完成人機校驗」，改用可見頁面完成驗證。';

  @override
  String get showManualDownloadHint => '在詳情頁提供手動提取下載連結入口';

  @override
  String get aboutOpenlib => '關於 BookFinder';

  @override
  String get redoOnboarding => '重新執行初始化嚮導';

  @override
  String get resetAppSetup => '重新配置語言、儲存與首選項';

  @override
  String get exportLogs => '匯出診斷日誌';

  @override
  String get shareDiagnosticLogs => '匯出最近 5 分鐘的執行日誌';

  @override
  String failedExportLogs(String error) {
    return '匯出日誌失敗：$error';
  }

  @override
  String get instanceChanged => '鏡像已切換';

  @override
  String rankingFailed(String error) {
    return '測速排序失敗：$error';
  }

  @override
  String get autoRankInstances => '自動優選鏡像';

  @override
  String get sortBySpeedOnStartup => '啟動時自動按連通性與速度排序';

  @override
  String get rankInstancesNow => '立即測速排序';

  @override
  String onLatestVersion(String version) {
    return '當前已是最新版本（$version）';
  }

  @override
  String failedCheckUpdates(String error) {
    return '檢查更新失敗：$error';
  }

  @override
  String get includeBetaUpdates => '接收測試版更新';

  @override
  String get getPreReleaseVersions => '包含預釋出版本';

  @override
  String get checkForUpdates => '檢查更新';

  @override
  String get backupSaved => '備份已儲存';

  @override
  String failedExportBackup(String error) {
    return '匯出備份失敗：$error';
  }

  @override
  String get backupRestored => '備份已恢復';

  @override
  String failedImportBackup(String error) {
    return '匯入備份失敗：$error';
  }

  @override
  String get atLeastOneSource => '至少需要保留一個啟用的搜尋引擎';

  @override
  String rankedFastest(String name, String time) {
    return '測速完成！最快節點：$name (${time}ms)';
  }

  @override
  String get rankingComplete => '測速完成';

  @override
  String get providerLibgenCatalog => '直鏈免驗證，速度快';

  @override
  String get providerZlibMirrors => '海量中文館藏，支援背景防爬求解';

  @override
  String get themeTitle => '主題外觀';

  @override
  String get saveBackupTitle => '儲存備份檔案';

  @override
  String get pickBackupFile => '選擇備份檔案';

  @override
  String get notABackup => '所選檔案不是有效的備份資料';

  @override
  String get mirrorsTestedRanked => '鏡像已測試並按速度重新排序';

  @override
  String testingFailed(String error) {
    return '測速失敗：$error';
  }

  @override
  String get addCustomMirror => '新增自定義鏡像';

  @override
  String get nameLabel => '名稱';

  @override
  String get nameHint => '例如：我的 Z-Library 備用域名';

  @override
  String get serviceLabel => '所屬書源';

  @override
  String get urlLabel => '鏡像網址';

  @override
  String get urlHint => 'https://example.com';

  @override
  String get pleaseFillAllFields => '請填寫完整資訊';

  @override
  String get enterValidUrl => '請輸入有效的 http:// 或 https:// 網址';

  @override
  String get mirrorAdded => '自定義鏡像新增成功';

  @override
  String get deleteMirror => '刪除鏡像';

  @override
  String deleteMirrorConfirm(String name) {
    return '確定要刪除鏡像「$name」嗎？';
  }

  @override
  String get mirrorDeleted => '鏡像已刪除';

  @override
  String get cannotDeleteDefaultMirrors => '無法刪除內建目錄鏡像';

  @override
  String get manageMirrors => '鏡像管理';

  @override
  String get noMirrorsAvailable => '暫無可用鏡像';

  @override
  String errorLabel(String error) {
    return '錯誤：$error';
  }

  @override
  String get addMirror => '新增鏡像';

  @override
  String get testRankMirrors => '測速並排序鏡像';

  @override
  String get unreachable => '不可達';

  @override
  String get open => '開啟';

  @override
  String get unableToOpenFile => '無法開啟檔案，請確認已安裝對應格式閱讀器';

  @override
  String get openInSite => '在網頁中開啟';

  @override
  String get bookDeleted => '書籍已刪除';

  @override
  String get deleteBook => '刪除書籍';

  @override
  String get deletePermanentWarning => '刪除後將永久移除本地檔案，無法恢復。';

  @override
  String get tryAgain => '重試';

  @override
  String get showBlockedContent => '檢視攔截頁面詳情';

  @override
  String get verifyInBrowser => '在瀏覽器中驗證';

  @override
  String get manualVerificationRequired => '需要手動人機驗證';

  @override
  String get systemBrowser => '系統瀏覽器';

  @override
  String get embeddedBrowser => '內建瀏覽器';

  @override
  String get unableToOpenVerification => '無法開啟驗證頁面：缺少目標地址';

  @override
  String get blockedPageContent => '受限頁面內容';

  @override
  String get copiedToClipboard => '已複製到剪貼簿';

  @override
  String get gotIt => '知道了';

  @override
  String get copy => '複製';

  @override
  String get tryUsingVpn => '網路或節點排查建議';

  @override
  String get trending => '熱門推薦';

  @override
  String get genres => '分類瀏覽';

  @override
  String get copiedBookPath => '已複製本地檔案路徑';

  @override
  String get pauseDownload => '暫停下載';

  @override
  String get resumeDownload => '繼續下載';

  @override
  String get cancelDownload => '取消下載';

  @override
  String get copiedBookLink => '已複製書籍連結';

  @override
  String get noMirrors => '暫無可用下載線路';

  @override
  String get downloadLinksFailed => '獲取下載連結失敗，請重試或切換其他書源。';

  @override
  String get addToMyLibrary => '下載';

  @override
  String get downloadStartedBackground => '已開始背景下載';

  @override
  String get bookDownloaded => '書籍下載完成';

  @override
  String get selectStorageToContinue => '請先選擇下載儲存目錄';

  @override
  String get getStarted => '開始使用';

  @override
  String get next => '下一步';

  @override
  String get welcomeTitle => '歡迎使用 BookFinder';

  @override
  String get welcomeSubtitle => '專為找書與電子紙閱讀器打磨的免費開源客戶端。';

  @override
  String get whereToStoreBooks => '書籍儲存在哪裡？';

  @override
  String get noPathSelected => '尚未選擇目錄';

  @override
  String get selectFolder => '選擇資料夾';

  @override
  String get storageScanNote => '應用僅讀寫您選定目錄下的電子書，不會掃描無關係統目錄。';

  @override
  String get automaticUpdates => '自動更新';

  @override
  String get skipVersion => '略過此版本';

  @override
  String get remindLater => '稍後提醒';

  @override
  String get updateNow => '立即更新';

  @override
  String get enableAutoUpdates => '開啟自動更新檢查';

  @override
  String get autoUpdatesFdroidNote => '如透過應用商店安裝，建議由商店統一管理更新。';

  @override
  String get enableBetaUpdatesOnboarding => '接收測試版更新';

  @override
  String get betaUpdatesNote => '搶先體驗最新功能特性。';

  @override
  String get supportThisApp => '開源致謝';

  @override
  String get sponsorPitch => '感謝開源社群貢獻者持續維護鏡像監控與閱讀器生態。';

  @override
  String get sponsorOnGithub => '前往 GitHub 倉庫';

  @override
  String get stayUpdated => '下載進度通知';

  @override
  String get notifyOnComplete => '書籍下載完成時傳送系統通知。';

  @override
  String get chooseTheme => '選擇介面主題';

  @override
  String get lightThemeShort => '淺色';

  @override
  String get darkThemeShort => '深色';

  @override
  String get verifyingAccess => '人機校驗';

  @override
  String get done => '完成';

  @override
  String get nothingToRead => '當前頁無可朗讀文字';

  @override
  String get noVoiceAvailable => '未找到可用的語音引擎';

  @override
  String get pauseReadingAloud => '暫停朗讀';

  @override
  String get resumeReadingAloud => '朗讀';

  @override
  String get stopReadingAloud => '停止朗讀';

  @override
  String get speechSpeed => '朗讀語速';

  @override
  String get decreaseFontSize => '減小字號';

  @override
  String get increaseFontSize => '增大字號';

  @override
  String get close => '關閉';

  @override
  String get sortLibrary => '排序方式';

  @override
  String get reloadHealthData => '重新整理鏡像狀態';

  @override
  String addServiceMirror(String title) {
    return '新增 $title 自定義鏡像';
  }

  @override
  String get deleteMirrorTooltip => '刪除鏡像';

  @override
  String get ttsEngineMissing => '未檢測到語音引擎';

  @override
  String get previousPage => '上一頁';

  @override
  String get nextPage => '下一頁';

  @override
  String searchingOn(String source) {
    return '結果來自 $source';
  }

  @override
  String get sourceLibgen => 'LibGen';

  @override
  String get sourceZlib => 'Z-Library';

  @override
  String downloadFrom(String source) {
    return '正在從 $source 下載';
  }

  @override
  String get tryingNextSource => '正在併發查詢各書源結果…';

  @override
  String get slowMirrorsSkipped => '已自動跳過慢速節點';

  @override
  String whatsNewTitle(String version) {
    return '$version 更新說明';
  }

  @override
  String get whatsNewIntro => 'BookFinder 已更新，以下是主要改進：';

  @override
  String get whatsNewTabFeatures => '新特性';

  @override
  String get whatsNewTabSources => '書源與鏡像';

  @override
  String get whatsNewProvidersHint => '更新鏡像列表可自動剔除失效域名並啟用全部已支援的電子書目錄。';

  @override
  String get whatsNewUpdateInstances => '更新鏡像列表';

  @override
  String get whatsNewInstancesUpdated => '鏡像列表已更新';

  @override
  String get whatsNewContinue => '繼續';

  @override
  String get whatsNewFeatureSpeed => '本地測速優選，優先直連高速鏡像節點。';

  @override
  String get whatsNewFeatureSourceLabels => '每條搜尋結果均清晰標註來源書庫。';

  @override
  String get whatsNewFeatureCovers => '自動最佳化中文檢索與多源結果合併體驗。';

  @override
  String get mirrorsTitle => '鏡像節點管理';

  @override
  String get automaticMirrorOrder => '自動排序鏡像';

  @override
  String get automaticMirrorOrderSubtitle => '優先使用直連且本地測速最快的可用節點（推薦）';

  @override
  String get manualMirrorOrderSubtitle => '手動排序：點按上下箭頭自定義節點優先順序';

  @override
  String get mirrorLibgenSubtitle => '直連免驗證，鏡像可用時下載速度最快';

  @override
  String get mirrorZlibSubtitle => '支援背景防爬求解，中文書目豐富';

  @override
  String get mirrorWelibSubtitle => '大書庫兜底源，搜尋需在瀏覽器完成人機驗證';

  @override
  String get mirrorListUpToDate => '鏡像列表已是最新';

  @override
  String mirrorListUpdatedCount(int count) {
    return '鏡像列表已更新：$count 項變更';
  }

  @override
  String get mirrorCatalogUnreachable => '無法連線鏡像目錄源，暫無可用節點列表';

  @override
  String refreshFailed(String error) {
    return '重新整理失敗：$error';
  }

  @override
  String get noMirrorsReported => '暫無鏡像節點';

  @override
  String get noMirrorsReportedSubtitle => '目錄源暫未收錄該服務或當前網路不可達。';

  @override
  String get couldNotLoadMirrors => '無法載入鏡像列表';

  @override
  String get reportedDownNeverContacted => '節點已離線 · 自動跳過';

  @override
  String get mirrorFooterNote =>
      '鏡像列表聚合自 open-slum.org、open-slum.pages.dev、Awesome-Zlibrary 與自定義置頂域名。離線或連續報錯熔斷的節點會自動跳過；自定義鏡像擁有最高優先順序且永不自動降級。';

  @override
  String get moveUp => '上移';

  @override
  String get moveDown => '下移';

  @override
  String get probeMirrorsTooltip => '本地連通性測速';

  @override
  String get probingMirrors => '正在併發檢測本地鏡像連通性…';

  @override
  String probeSummary(int reachable, int total) {
    return '測速完成：$reachable/$total 個鏡像在當前網路可用';
  }

  @override
  String get customPinnedBadge => '自定義置頂';

  @override
  String get circuitTrippedBadge => '熔斷冷卻中';

  @override
  String get locallyUnreachableBadge => '本地不可達';

  @override
  String get protectionDiamwall => '防爬校驗';

  @override
  String get protectionDdosGuard => 'DDoS 防護';

  @override
  String get protectionCloudflare => '需人機驗證';

  @override
  String get protectionUnknown => '受保護';

  @override
  String get slumStatusUp => '線上';

  @override
  String get slumStatusProtected => '需驗證';

  @override
  String get slumStatusDegraded => '節點波動';

  @override
  String get slumStatusDown => '已離線';

  @override
  String get slumStatusUnknown => '未知';

  @override
  String get searchHint => '輸入書名、作者、ISBN 或關鍵詞…';

  @override
  String get filterTypeLabel => '內容型別';

  @override
  String get filterSortLabel => '排序方式';

  @override
  String get filterFileTypeLabel => '檔案格式';

  @override
  String get filterLanguageLabel => '語言篩選';

  @override
  String get filterYearLabel => '出版年份';

  @override
  String get filterAll => '全部';

  @override
  String get filterLanguageChinese => '中文 (Chinese)';

  @override
  String get syncTraditionalSimplified => '簡繁同步搜';

  @override
  String get syncTraditionalSimplifiedHint => '主查詢成功後自動補充繁體或簡體對應結果';

  @override
  String get clearFilters => '清空篩選';

  @override
  String get streamingSearching => '正在併發檢索多個書源，結果實時返回…';

  @override
  String get providerStatusSearching => '檢索中';

  @override
  String providerStatusResults(int count) {
    return '$count 條';
  }

  @override
  String get providerStatusFailed => '失敗';

  @override
  String providerStatusRateLimited(int seconds) {
    return '限流 ${seconds}s';
  }

  @override
  String activeFiltersBar(String summary) {
    return '篩選條件：$summary';
  }

  @override
  String get exportBackupTitle => '匯出備份';

  @override
  String get exportBackupSubtitle => '匯出書庫、偏好設定與自定義鏡像';

  @override
  String get importBackupTitle => '匯入備份';

  @override
  String get importBackupSubtitle => '從備份檔案恢復書庫與設定';

  @override
  String get downloadsHeader => '下載佇列';

  @override
  String get downloadVerify => '去驗證';

  @override
  String get downloadStatusQueued => '排隊中';

  @override
  String get downloadStatusFetchingMirrors => '獲取下載地址…';

  @override
  String get downloadStatusDownloadingMirrors => '匹配可用線路…';

  @override
  String get downloadStatusDownloading => '下載中';

  @override
  String get downloadStatusPaused => '已暫停';

  @override
  String get downloadStatusVerifying => '校驗檔案…';

  @override
  String get downloadStatusCompleted => '已完成';

  @override
  String get downloadStatusFailed => '下載失敗';

  @override
  String get downloadStatusCancelled => '已取消';

  @override
  String get errorTitleNoInternet => '無網路連線';

  @override
  String get errorTitleCloudflare => '需人機驗證';

  @override
  String get errorTitleForbidden => '訪問被拒絕';

  @override
  String get errorTitleTimeout => '請求超時';

  @override
  String get errorTitleServerUnavailable => '服務暫時不可用';

  @override
  String get errorTitleRateLimited => '請求受限 (429)';

  @override
  String get errorTitleDns => '域名解析失敗';

  @override
  String get errorTitleSsl => '安全連線失敗';

  @override
  String get errorTitleUnknown => '請求失敗';

  @override
  String errorMsgRateLimited(int seconds) {
    return '資料來源觸發請求頻率限制（HTTP 429），已自動暫停該書源 $seconds 秒冷卻。';
  }

  @override
  String get errorSolutionRateLimited =>
      '• 請等待冷卻時間結束後重新查詢\n• 可先切換頂部「搜尋來源」單獨搜尋其他書源（如 LibGen 或 Z-Library）\n• 避免短時間高頻重複重新整理';

  @override
  String get errorSolutionNoInternet =>
      '• 請檢查裝置 Wi-Fi 或行動網路是否正常\n• 若開啟了代理，請確認代理節點處於可用狀態';

  @override
  String get errorSolutionCloudflare =>
      '• 點按下方「在瀏覽器中驗證」手動完成驗證，或點按「檢視攔截頁面詳情」排查原因\n• 若驗證頁無法彈出或仍超時，請嘗試更換網路/代理節點\n• 也可前往「設定 > 節點」測速並切換其他可用鏡像';

  @override
  String get errorSolutionTimeout =>
      '• 前往「設定 > 鏡像節點管理」點按測速按鈕，自動剔除當前網路超時節點\n• 也可新增可用的自定義置頂鏡像源';

  @override
  String get errorSolutionDns =>
      '• 當前域名在本地網路可能存在 DNS 汙染\n• 請在「鏡像節點管理」中重新測速並優選可用鏡像，或新增自定義置頂域名';

  @override
  String get suggestedSolutions => '排查與解決建議';

  @override
  String technicalDetailsLabel(String details) {
    return '錯誤詳情：$details';
  }

  @override
  String get mirrorAlreadyExists => '已新增並置頂該自定義鏡像（免自動降級）';

  @override
  String get customMirrorUrlHint =>
      '例如 z-lib.example.com 或 https://mirror.example';

  @override
  String get zlibAccountTitle => 'Z-Library 賬號與額度';

  @override
  String get zlibNotSignedIn => 'Z-Library：遊客模式（點按登入檢視今日額度）';

  @override
  String get zlibLoginTitle => '登入 Z-Library';

  @override
  String get zlibEmailLabel => '郵箱 / 賬號';

  @override
  String get zlibPasswordLabel => '密碼';

  @override
  String get zlibSignInButton => '登入';

  @override
  String get zlibSignOutButton => '退出登入';

  @override
  String get zlibWebLoginTab => '網頁登入';

  @override
  String get zlibTokenLoginTab => '金鑰登入';

  @override
  String get zlibPasswordLoginTab => '賬號密碼';

  @override
  String get zlibUserIdLabel => 'User ID (remix_userid)';

  @override
  String get zlibUserKeyLabel => 'User Key (remix_userkey)';

  @override
  String zlibQuotaSummary(int used, int limit, int remaining) {
    return 'Z-Lib剩餘額度：$remaining / $limit（已用 $used）';
  }

  @override
  String zlibQuotaPremiumSummary(int used, int limit, int remaining) {
    return 'Premium · Z-Lib剩餘 $remaining / $limit（已用 $used）';
  }

  @override
  String get zlibQuotaStaleTag => '待重新整理';

  @override
  String get zlibQuotaExhaustedHint => '今日下載額度已用完，可切換免額度 LibGen 或等待明日重置';

  @override
  String get zlibQuotaPending => '已登入 · 點按重新整理 Z-Library 今日額度';

  @override
  String get zlibLoginSuccess => '已登入 Z-Library 賬號';

  @override
  String zlibLoginFailed(String error) {
    return '登入失敗：$error';
  }

  @override
  String get zlibRefreshQuota => '重新整理額度';

  @override
  String get zlibWebLoginHint =>
      '在下方可用的 Z-Library 鏡像完成登入，檢測到認證 Cookie 後將透過 Android Keystore 加密儲存。';

  @override
  String get zlibWebCheckCookieButton => '立即讀取登入態';

  @override
  String get zlibTokenLoginHint =>
      '直接貼上 remix_userid 與 remix_userkey；憑據僅經 Android Keystore 加密儲存於本地，下載 CDN 檔案絕不攜帶。';

  @override
  String zlibSignedInAccount(String account) {
    return '當前已登入：$account';
  }

  @override
  String zlibRateLimitCooldown(int seconds) {
    return 'Z-Library 冷卻中：剩餘 $seconds 秒';
  }

  @override
  String get refusalTitleLoginRequired => '該書需要登入 Z-Library 後下載';

  @override
  String get refusalTitleDailyLimit => '當前下載額度已達今日上限';

  @override
  String get refusalTitleFirewall517 => '當前鏡像觸發防火牆限制（517）';

  @override
  String get refusalTitleRateLimited => '請求過於頻繁（429）';

  @override
  String get refusalActionSignIn => '去登入 Z-Library';

  @override
  String get refusalActionSwitchLibgen => '改用免額度 LibGen 搜尋';

  @override
  String get refusalActionSwitchMirror => '切換並測速鏡像節點';

  @override
  String get refusalActionOpenMirrors => '開啟鏡像管理';

  @override
  String get einkModeTitle => '電子紙顯示模式';

  @override
  String get einkModeSubtitle => '純白底黑字實線邊框、關閉動效、預設分頁、3 秒進度節流重新整理';

  @override
  String get reduceAnimationsTitle => '減弱或關閉動效';

  @override
  String get reduceAnimationsSubtitle => '關閉頁面切換動畫、點按漣漪與持續旋轉動畫';

  @override
  String get reduceAnimationsAutoLowRam => '檢測到低於 6 GB 執行記憶體，已預設關閉系統動畫';

  @override
  String get einkHideCoversTitle => '電子紙列表隱藏封面';

  @override
  String get einkHideCoversSubtitle => '僅在搜尋結果與榜單列表中隱藏封面小圖（詳情頁始終顯示封面）';

  @override
  String get lowSpecModeTitle => '低配裝置效能模式';

  @override
  String get lowSpecModeSubtitle =>
      '限制圖片快取至 10 MB、降低搜尋併發、跳過啟動自動測速並禁用背景 WebView';

  @override
  String get lowSpecModeAutoRam => '檢測到低於 1.5 GB 執行記憶體，已自動啟用低配效能模式';

  @override
  String get uiVersionTitle => '介面版本';

  @override
  String get uiVersionLite => '極速版';

  @override
  String get uiVersionFull => '完整版';

  @override
  String get uiVersionLiteOption => '極速版（電子紙 / 低記憶體推薦）';

  @override
  String get checkForUpdatesSubtitle => '從 GitHub Releases 檢查是否有新版本';

  @override
  String get checkingForUpdates => '正在檢查更新…';

  @override
  String upToDateMessage(String version) {
    return '當前已是最新版本（$version）';
  }

  @override
  String newVersionAvailable(String version) {
    return '發現新版本：$version';
  }

  @override
  String updateCheckFailed(String error) {
    return '檢查更新失敗：$error';
  }

  @override
  String get downloadUpdate => '前往下載';

  @override
  String einkPageIndicator(int current, int total) {
    return '第 $current / $total 頁';
  }

  @override
  String get einkPrevPage => '上一頁';

  @override
  String get einkNextPage => '下一頁';

  @override
  String get einkDownloadedTag => '已下載';

  @override
  String get displayModeSetupTitle => '選擇螢幕適配模式';

  @override
  String get displayModeColorOption => '彩屏手機 / 平板';

  @override
  String get displayModeEinkOption => '電子紙閱讀器';

  @override
  String get useDefaultFolderFallback => '暫用應用預設目錄';

  @override
  String get createDownloadsFolderButton => '授權並在 Download 下建立目錄';

  @override
  String get pickOtherFolderButton => '選擇其他資料夾';

  @override
  String get storagePermissionRequired => '請先授予儲存權限，或點按下方選擇其他資料夾';

  @override
  String get previousStep => '上一步';

  @override
  String get storageFolderRequiredHint =>
      '將在公共 Download 目錄下建立 BookFinder 資料夾儲存電子書，層級簡單且方便外部閱讀器直接訪問。';

  @override
  String get storageSelectedSafHint => '已授權公共目錄持久化寫入權限，下載後可直接交由外部閱讀器開啟。';

  @override
  String get probeLocalReachable => '本地可用';

  @override
  String get probeChallengeSolvable => '需驗證(支援自動過盾)';

  @override
  String get probeFirewall517 => '防火牆受限(517)';

  @override
  String get manualVerifyBanner => '請在下方完成人機驗證；若透過後未自動返回，請點按右上角「完成」。';

  @override
  String get manualVerifyMirrorTooltip => '在瀏覽器中手動過盾';

  @override
  String get manualVerifySuccess => '手動驗證已完成，已將該鏡像置為可用並優先排程。';

  @override
  String get downloadPreparing => '正在獲取下載地址，請稍候…';

  @override
  String get downloadPreparingButton => '準備下載中…';

  @override
  String downloadInProgressPercent(int percent) {
    return '下載中 $percent%';
  }

  @override
  String get downloadAlreadyInProgress => '該書已在下載佇列中';

  @override
  String get fastDownloadStartedBackground => '已開始高速背景下載';

  @override
  String get manualDownload => '手動下載';

  @override
  String get emptyDownloadHistory => '暫無下載記錄';

  @override
  String get noMatchingDownloads => '沒有匹配的下載記錄';

  @override
  String get openWithReader => '外部閱讀器開啟';

  @override
  String get viewDetails => '檢視詳情';

  @override
  String get sortDateNewest => '下載時間（最新優先）';

  @override
  String get sortDateOldest => '下載時間（最早優先）';

  @override
  String get sortTitleAZ => '書名（A-Z）';

  @override
  String get sortTitleZA => '書名（Z-A）';

  @override
  String get sortAuthorAZ => '作者（A-Z）';

  @override
  String get sortSizeLargest => '檔案大小（從大到小）';

  @override
  String get sortSizeSmallest => '檔案大小（從小到大）';

  @override
  String get bookLanguageLabel => '語言';

  @override
  String get providerStatusChallenge => '需驗證';

  @override
  String get providerHaodooSubtitle => '免費繁體中文經典與武俠（免登入、EPUB/MOBI 直鏈下載）';

  @override
  String get providerKgbookSubtitle => '現代簡體中文書庫（免登入、EPUB/PDF/AZW3 直鏈下載）';

  @override
  String downloadWaitingQueueSeconds(int seconds) {
    return '排隊等待中（約 $seconds 秒）';
  }

  @override
  String get waitInBackground => '切到背景等待';

  @override
  String waitInBackgroundBanner(int seconds) {
    return '驗證已透過 · 排隊約剩 $seconds 秒，可切到背景等待';
  }

  @override
  String get waitInBackgroundBannerUnknown => '驗證已透過 · 正在等待下載連結，可切到背景等待';

  @override
  String get backgroundWaitResumed => '已切到背景繼續等待下載';

  @override
  String downloadQueueWaiting(int seconds) {
    return '排隊等待 $seconds 秒，可繼續瀏覽';
  }

  @override
  String get downloadWaitInBackground => '背景等待';

  @override
  String get navRankings => '榜單';

  @override
  String get edit => '編輯';

  @override
  String get mirrorTestButton => '測試';

  @override
  String get mirrorTestTitle => '鏡像測試與節點';

  @override
  String get sourceDisabledLabel => '已停用';

  @override
  String get mirrorStatusReady => '可用';

  @override
  String get mirrorStatusOnline => '線上';

  @override
  String get mirrorStatusUntested => '待測速';

  @override
  String get mirrorStatusProbing => '測速中…';

  @override
  String get mirrorStatusRestricted => '不可用';

  @override
  String mirrorSummaryReachable(int reachable, int total, int latency) {
    return '$reachable/$total 個鏡像可用 · ${latency}ms';
  }

  @override
  String mirrorSummaryReachableNoLatency(int reachable, int total) {
    return '$reachable/$total 個鏡像可用';
  }

  @override
  String mirrorSummaryChallenge(int count, int total) {
    return '$count/$total 個節點需人機驗證';
  }

  @override
  String mirrorSummaryOnline(int count, int total) {
    return '$count/$total 個節點線上';
  }

  @override
  String directSiteReachable(String host, int latency) {
    return '直連 · $host · ${latency}ms';
  }

  @override
  String directSiteUntested(String host) {
    return '直連站點 · $host';
  }

  @override
  String directSiteUnreachable(String host) {
    return '直連異常 · $host';
  }

  @override
  String get directSourcesSection => '直連中文書源';

  @override
  String get searchFiltersTitle => '檢索篩選';

  @override
  String get accountAndDownloadsSection => '賬號與下載';

  @override
  String get descriptionHeading => '簡介';

  @override
  String get aboutThisEbook => '關於此電子書';

  @override
  String get runSpeedTest => '開始測速';

  @override
  String get allSourcesTab => '全部';

  @override
  String get filtersButtonLabel => '篩選';

  @override
  String filtersActiveCount(int count) {
    return '篩選 ($count)';
  }

  @override
  String get searchPromptEmpty => '輸入書名、作者或關鍵詞開始搜尋';

  @override
  String noResultsInSource(String source) {
    return '$source 暫無匹配結果';
  }

  @override
  String get showAllResults => '檢視全部結果';

  @override
  String get settingsDownloadsAndReader => '下載與閱讀器';

  @override
  String get settingsDisplayAndEink => '外觀與電子紙';

  @override
  String get settingsAboutAndLogs => '關於與診斷';

  @override
  String get mirrorNodesButton => '節點';

  @override
  String probeSingleSourceTooltip(String source) {
    return '測速 $source';
  }

  @override
  String get zlibGuestCompact => '未登入 · 點按登入';

  @override
  String zlibQuotaCompact(int remaining, int limit) {
    return '剩 $remaining/$limit';
  }

  @override
  String get zlibQuotaExhaustedCompact => 'Z-Lib額度已用完';

  @override
  String zlibPremiumCompact(int remaining, int limit) {
    return '會員 · 剩 $remaining/$limit';
  }

  @override
  String get zlibSignedInCompact => '已登入';

  @override
  String get probingShort => '測速中';

  @override
  String sourceNodesAvailable(int reachable, int total) {
    return '$reachable/$total 節點';
  }

  @override
  String get platformWeRead => '微信讀書';

  @override
  String get platformDouban => '豆瓣讀書';

  @override
  String get platformFanqie => '番茄小說';

  @override
  String get copyLink => '複製地址';

  @override
  String get cloudDriveBadge => '網盤';

  @override
  String get openYabookWebDownload => '前往雅書網頁獲取';

  @override
  String get noCoverLabel => '無封面';

  @override
  String get metaFormatLabel => '格式';

  @override
  String get metaSizeLabel => '大小';

  @override
  String get metaYearLabel => '年份';

  @override
  String get signOutFailed => '無法清除登入憑證，請重新登出。';

  @override
  String get historySyncFailed => '書籍已刪除，但歷史清單更新失敗。';

  @override
  String get libraryDeleteFailed => '無法刪除書籍，請檢查儲存權限。';

  @override
  String get proxyRecoveryFailed => '無法還原代理設定，已停用代理。請重新填寫並儲存。';

  @override
  String get wifiTransfer => 'Wi-Fi 傳書';

  @override
  String get wifiTransferError => '無法啟動 Wi-Fi 傳書';
}
