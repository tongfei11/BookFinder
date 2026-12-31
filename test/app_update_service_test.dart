import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/update/app_update_service.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  test('compares release tags, version components and ABI build offsets', () {
    final compare = AppUpdateService.compareVersions;
    expect(compare('0.2.1', 1074, 'android-v0.2.10'), greaterThan(0));
    expect(compare('0.2.1', 2074, 'v0.2.1+74'), 0);
    expect(compare('0.2.1', 3074, 'v0.2.1+75'), greaterThan(0));
    expect(compare('0.2.1', 1074, 'v0.2.0+99'), lessThan(0));
  });

  test('release dialog converts headings, bullets, emphasis, code and links',
      () {
    expect(
        AppUpdateService.formatReleaseNotes(
            '## 更新\r\n- **修复** `APK` [下载](https://example.org)'),
        '更新\n• 修复 APK 下载');
    expect(AppUpdateService.formatReleaseNotes('  '), '');
  });

  Future<AppUpdateResult> check(Object body) {
    PackageInfo.setMockInitialValues(
        appName: 'BookFinder',
        packageName: 'test',
        version: '0.2.1',
        buildNumber: '1074',
        buildSignature: '');
    final dio = Dio();
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      handler.resolve(
          Response(requestOptions: options, statusCode: 200, data: body));
    }));
    return AppUpdateService.checkForUpdate(dio: dio);
  }

  test('uses release page regardless of first APK architecture', () async {
    const page = 'https://github.com/tongfei11/BookFinder/releases/tag/v0.2.2';
    final result = await check({
      'tag_name': 'v0.2.2',
      'html_url': page,
      'assets': [
        {
          'name': 'x86_64.apk',
          'browser_download_url': 'https://example.org/x86_64.apk'
        }
      ]
    });
    expect(result.hasUpdate, true);
    expect(result.currentVersion, '0.2.1+74');
    expect(result.releaseUrl, page);
  });
  test('same release with a higher build is ignored', () async {
    expect((await check({'tag_name': 'v0.2.1+99'})).hasUpdate, isFalse);
  });

  test('rejects missing release tags and malformed responses', () async {
    await expectLater(check({}), throwsException);
    await expectLater(check([]), throwsException);
  });
}
