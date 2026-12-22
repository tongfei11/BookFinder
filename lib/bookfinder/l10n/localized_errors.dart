// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/network_error.dart';

/// Maps internal error, mirror, download, and filter tokens to localized UI copy.
class LocalizedErrors {
  LocalizedErrors._();

  static String errorTitle(AppLocalizations l10n, NetworkErrorType type) {
    switch (type) {
      case NetworkErrorType.noInternet:
        return l10n.errorTitleNoInternet;
      case NetworkErrorType.cloudflareBlock:
        return l10n.errorTitleCloudflare;
      case NetworkErrorType.forbidden:
        return l10n.errorTitleForbidden;
      case NetworkErrorType.timeout:
        return l10n.errorTitleTimeout;
      case NetworkErrorType.serverUnavailable:
        return l10n.errorTitleServerUnavailable;
      case NetworkErrorType.rateLimited:
        return l10n.errorTitleRateLimited;
      case NetworkErrorType.dnsError:
        return l10n.errorTitleDns;
      case NetworkErrorType.sslError:
        return l10n.errorTitleSsl;
      case NetworkErrorType.unknown:
        return l10n.errorTitleUnknown;
    }
  }

  static String errorMessage(AppLocalizations l10n, NetworkError error) {
    if (error.type == NetworkErrorType.rateLimited) {
      return l10n.errorMsgRateLimited(error.retryAfterSeconds ?? 60);
    }

    if (!l10n.localeName.startsWith('zh')) {
      return error.userMessage;
    }

    switch (error.type) {
      case NetworkErrorType.noInternet:
        return '无法接入互联网或代理通道未连通，请检查当前网络状态。';
      case NetworkErrorType.cloudflareBlock:
        return '当前镜像或代理节点触发了人机验证/风控拦截（如部分美国节点），暂时无法直接加载内容。';
      case NetworkErrorType.forbidden:
        return '目标站点拒绝了当前 IP 或地区访问（可能存在地区限制或节点风控）。';
      case NetworkErrorType.timeout:
        return '连接或响应超时，当前镜像或代理节点在当前网络下响应过慢。';
      case NetworkErrorType.serverUnavailable:
        return '目标站点或镜像服务器返回服务端异常，暂时无法响应请求。';
      case NetworkErrorType.rateLimited:
        return l10n.errorMsgRateLimited(error.retryAfterSeconds ?? 60);
      case NetworkErrorType.dnsError:
        return '域名解析失败，当前镜像可能受到本地 DNS 污染或已失效。';
      case NetworkErrorType.sslError:
        return '安全连接（TLS/SSL）握手失败，请检查网络环境或系统时间。';
      case NetworkErrorType.unknown:
        if (error.userMessage.contains('No Anna\'s Archive mirror')) {
          return '当前暂无可用镜像节点，请前往“设置 > 镜像节点管理”刷新并测速。';
        }
        return '请求暂时失败，请重试或前往“镜像节点管理”切换可用节点。';
    }
  }

  static String errorSolution(AppLocalizations l10n, NetworkError error) {
    switch (error.type) {
      case NetworkErrorType.rateLimited:
        return l10n.errorSolutionRateLimited;
      case NetworkErrorType.noInternet:
        return l10n.errorSolutionNoInternet;
      case NetworkErrorType.cloudflareBlock:
        return l10n.errorSolutionCloudflare;
      case NetworkErrorType.timeout:
        return l10n.errorSolutionTimeout;
      case NetworkErrorType.dnsError:
        return l10n.errorSolutionDns;
      case NetworkErrorType.forbidden:
        if (l10n.localeName.startsWith('zh')) {
          return '• 若正在使用代理，优先尝试切换节点地区（如日本、德国、新加坡，避开美国节点）后重试\n• 点击“在浏览器中验证”或“查看拦截页面详情”排查站点返回的拦截信息\n• 前往“设置 > 节点”测速并切换其他可用镜像';
        }
        return error.solution;
      case NetworkErrorType.serverUnavailable:
      case NetworkErrorType.sslError:
      case NetworkErrorType.unknown:
        if (l10n.localeName.startsWith('zh')) {
          return '• 若正在使用代理，可尝试切换节点地区（如日本、德国、新加坡）后重试\n• 点击“重试”或前往“设置 > 节点”测速并切换可用镜像\n• 在搜索结果顶部切换其他备用书源（LibGen / 好读网 / 苦瓜书盘）';
        }
        return error.solution;
    }
  }

  static String protectionLabel(AppLocalizations l10n, Protection protection) {
    switch (protection) {
      case Protection.none:
        return '';
      case Protection.diamwall:
        return l10n.protectionDiamwall;
      case Protection.ddosGuard:
        return l10n.protectionDdosGuard;
      case Protection.cloudflare:
        return l10n.protectionCloudflare;
      case Protection.unknown:
        return l10n.protectionUnknown;
    }
  }

  static String slumStatusLabel(AppLocalizations l10n, SlumStatus status) {
    switch (status) {
      case SlumStatus.up:
        return l10n.slumStatusUp;
      case SlumStatus.protected:
        return l10n.slumStatusProtected;
      case SlumStatus.degraded:
        return l10n.slumStatusDegraded;
      case SlumStatus.down:
        return l10n.slumStatusDown;
      case SlumStatus.unknown:
        return l10n.slumStatusUnknown;
    }
  }

  static String downloadStatus(AppLocalizations l10n, DownloadStatus status) {
    switch (status) {
      case DownloadStatus.queued:
        return l10n.downloadStatusQueued;
      case DownloadStatus.fetchingMirrors:
        return l10n.downloadStatusFetchingMirrors;
      case DownloadStatus.downloadingMirrors:
        return l10n.downloadStatusDownloadingMirrors;
      case DownloadStatus.downloading:
        return l10n.downloadStatusDownloading;
      case DownloadStatus.paused:
        return l10n.downloadStatusPaused;
      case DownloadStatus.verifying:
        return l10n.downloadStatusVerifying;
      case DownloadStatus.completed:
        return l10n.downloadStatusCompleted;
      case DownloadStatus.failed:
        return l10n.downloadStatusFailed;
      case DownloadStatus.cancelled:
        return l10n.downloadStatusCancelled;
    }
  }

  static String filterType(AppLocalizations l10n, String key) {
    if (!l10n.localeName.startsWith('zh')) return key;
    return const {
          'All': '全部',
          'Any Books': '所有书籍',
          'Unknown Books': '未分类书籍',
          'Fiction Books': '小说文学',
          'Non-fiction Books': '非虚构 / 社科',
          'Comic Books': '漫画 / 绘本',
          'Magazine': '杂志期刊',
          'Standards Document': '标准规范',
          'Journal Article': '学术论文',
        }[key] ??
        key;
  }

  static String filterSort(AppLocalizations l10n, String key) {
    if (!l10n.localeName.startsWith('zh')) return key;
    return const {
          'Most Relevant': '最相关',
          'Newest': '最新出版',
          'Oldest': '最早出版',
          'Largest': '文件最大',
          'Smallest': '文件最小',
        }[key] ??
        key;
  }

  static String filterAllOrValue(AppLocalizations l10n, String key) {
    if (key == 'All') return l10n.filterAll;
    if (key == 'Before 1980' && l10n.localeName.startsWith('zh')) {
      return '1980 年以前';
    }
    return key;
  }

  static String filterLanguage(AppLocalizations l10n, String key) {
    if (key == 'All') return l10n.filterAll;
    if (key == 'Chinese') return l10n.filterLanguageChinese;
    if (!l10n.localeName.startsWith('zh')) return key;
    return const {
          'English': '英语 (English)',
          'Japanese': '日语 (Japanese)',
          'German': '德语 (German)',
          'French': '法语 (French)',
          'Spanish': '西班牙语 (Spanish)',
          'Russian': '俄语 (Russian)',
          'Italian': '意大利语 (Italian)',
          'Portuguese': '葡萄牙语 (Portuguese)',
          'Korean': '韩语 (Korean)',
        }[key] ??
        key;
  }
}
