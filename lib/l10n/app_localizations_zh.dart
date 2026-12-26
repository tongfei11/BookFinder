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
}
