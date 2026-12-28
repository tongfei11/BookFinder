import 'package:dio/dio.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';

typedef LoginReply = Map<String, dynamic>;

List<String> loginOrigins(Iterable<String> urls) {
  final origins = <String>{};
  for (final url in urls) {
    final uri = Uri.tryParse(url);
    if (uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty) {
      origins.add(uri.origin);
    }
  }
  return origins.toList();
}

// Probe without credentials. The second call uses only the displayed snapshot,
// even if the catalogue or its latency order changes during confirmation.
Future<LoginReply> runLitePasswordLogin({
  required Future<List<String>> Function() enabled,
  required Future<List<String>> Function() probe,
  required Future<LoginReply> Function(String origin) authenticate,
  List<String>? confirmed,
  void Function()? onWaiting,
}) async {
  Future<LoginReply?> attempt(String origin) async {
    try {
      return await authenticate(origin);
    } on DioException catch (error) {
      if (!const {
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
      }.contains(error.type)) {
        rethrow;
      }
      return null;
    } on ZlibraryAuthException catch (error) {
      if (!error.retryable) rethrow;
      return null;
    }
  }

  if (confirmed != null) {
    for (final origin in loginOrigins(confirmed)) {
      final result = await attempt(origin);
      if (result != null) return result;
    }
    throw Exception('所有已确认的镜像均连接失败，请检查网络或稍后重试');
  }

  final pending =
      probe().then(loginOrigins).catchError((Object _) => <String>[]);
  final current = loginOrigins(await enabled());
  final first =
      current.isNotEmpty ? current.first : (await pending).firstOrNull;
  if (first == null) throw Exception('暂无可用的 HTTPS 镜像，请更新镜像后重试');
  final result = await attempt(first);
  if (result != null) return result;
  onWaiting?.call();
  final others = (await pending).where((url) => url != first).toList();
  if (others.isEmpty) throw Exception('登录失败，未检测到其他可用镜像');
  return {'failedOrigin': first, 'retryOrigins': others};
}
