# 找书神器 · BookFinder

[English](README.en.md)

BookFinder 是一款多书源电子书检索与下载工具，支持调用外部阅读器打开书籍。项目提供 Android、Windows、macOS 客户端和独立的阅星瞳 X4 Pro 应用（XTApp）。

本项目与各书源无官方关联，不提供电子书文件或共享账号。请仅访问有权使用的资源。

![商店封面](store-assets/cover-1200x675.png)

## BookFinder v0.3.1（构建 0105）

从 [GitHub Releases](https://github.com/tongfei11/BookFinder/releases/tag/v0.3.1) 下载 Windows x64 或 macOS 通用版（Apple 芯片和 Intel）压缩包，解压后运行。

从书库进入「传书」，在浏览器中打开页面显示的地址即可双向传书。网页支持将 EPUB 转为双格式 MOBI，停止传书后自动清理转换文件。HTTP 传书无需连接码，能访问该地址的设备均可上传和下载书籍，请仅在可信网络使用，退出传书页即停止共享。macOS 将凭据明文保存在权限为 0600 的本地文件中。

### Android

**最低系统要求为 Android 7.0（API 24）。** Kindle 和 Kobo 电子书阅读器须刷入符合要求的 Android 系统才能安装，原厂系统不支持 APK。实际兼容性取决于机型和所用 ROM。

### 下载与安装

请根据设备当前 Android 系统的架构，从 [GitHub Releases](https://github.com/tongfei11/BookFinder/releases/tag/v0.3.1) 选择安装包。每个安装包均包含完整版和极速版。

| 安装包 | 系统架构 |
| --- | --- |
| `BookFinder-0.3.1+105-arm64-v8a.apk` | 64 位 ARM |
| `BookFinder-0.3.1+105-armeabi-v7a.apk` | 32 位 ARM |
| `BookFinder-0.3.1+105-x86_64.apk` | 64 位 x86 |
| `SHA256SUMS.txt` | 各安装包 SHA-256 校验值 |

### 显示模式

同一安装包提供三种显示模式。彩屏和墨水屏模式均在完整版中使用，极速版采用独立的 Android 原生界面。

| 模式 | 适用场景与特性 |
| --- | --- |
| 彩屏模式（完整版） | 面向手机和平板，采用 Material 3 界面，展示图书封面和页面过渡动画。 |
| 墨水屏模式（完整版） | 采用高对比度黑白界面，减少动画，支持滑动和实体键整页翻页。 |
| 极速版 | 面向低内存或图形性能有限的设备，采用原生分页列表，支持屏幕按钮、音量键及 Page Up / Page Down 键翻页。 |

完整版可在设置中选择简体中文、繁体中文、英文或跟随系统。极速版沿用完整版的语言设置，未设置时跟随系统语言。

### 主要功能

- **多书源检索**：可配置 17 个书源，包括 Z-Library、Library Genesis、SF 轻小说等。支持简繁体同步检索、并行搜索及按书源筛选结果。
- **推荐与榜单**：浏览热门推荐，以及微信读书、豆瓣读书（含 Top 250）、番茄小说等平台的榜单。
- **下载与导出**：支持整本下载，或将分章内容合并为 EPUB、TXT 文件。完整版还支持增量更新章节。
- **书库管理**：查看下载进度和书源信息，调用外部阅读器打开书籍。完整版可从原下载目录恢复历史记录。
- **书源与账号**：管理书源开关、更新镜像、测试延迟，登录 Z-Library 并查看剩余下载额度。
- **版本更新**：默认每 24 小时至多自动检查一次，可跳过当前版本或关闭自动检查。也可在「关于」中手动检查。

### 界面预览

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="180" alt="首页" /><br /><sub>首页 · 热门推荐</sub></td>
    <td align="center"><img src="docs/screenshots/rankings.png" width="180" alt="榜单" /><br /><sub>多平台榜单与书源推荐</sub></td>
    <td align="center"><img src="docs/screenshots/search-results.png" width="180" alt="搜索结果" /><br /><sub>多书源并发搜索</sub></td>
    <td align="center"><img src="docs/screenshots/book-detail.png" width="180" alt="书籍详情" /><br /><sub>书籍详情与下载</sub></td>
    <td align="center"><img src="docs/screenshots/settings.png" width="180" alt="设置与测速" /><br /><sub>书源状态与设置</sub></td>
  </tr>
</table>

### 本地构建与测试（Android）

```sh
flutter pub get
flutter gen-l10n
dart analyze lib/ test/
flutter test
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/app/outputs/symbols
```

---

## 阅星瞳 X4 Pro 版（XTApp 构建 `0031`）

### 功能

- 跟随系统语言：中文/繁体中文系统使用中文，其他系统语言回退英文；书籍元数据和简介保持原文。
- 检测原链接或镜像服务器，切换地址保留登录会话。
- 网页搜索，列表显示作者、大小；点击“查看”进入详情，点击“下载”才下载，多个格式弹窗选择。
- 首页显示账号状态和实际下载额度；下载显示文件大小及已等待时间。
- 已下载支持打开、删除；详情支持按键及上下滑动分页，底部操作位置固定。

### 下载与安装

1. 到 [Releases](https://github.com/tongfei11/BookFinder/releases) 下载 **BookFinder-0031.xtapp**。
2. 设备进入 USB 模式，将文件复制到 SD 卡，安全弹出后在系统文件管理器点开 `.xtapp`，确认安装。
3. 需要甘草固件；原中文流程已在 X4 Pro 固件 26112101 验证系统阅读器打开。0031 英文 UI 仍需真机验收。

开发者源码在 `xtapp/`，可用 [XTApp Studio](https://xtapp-ai.xteink.cn/) 预览与导出。安装包由 Studio 内置加密打包器生成并完成结构自检；不是改名后的 ZIP。

### 首次使用（XTApp）

1. **检测地址**：首页底部点击“检测服务器地址”，尝试内置的原链接候选域名；若不可用，点击“检测服务器地址（镜像）”，从下述 GitHub 目录更新镜像列表并检测。成功后首页会显示当前服务器地址；显示“无服务器地址”时，需要先完成检测才能登录、搜索。
2. **登录账号**：点击首页右上角“登录”，输入自己的 Z-Library 邮箱和密码。成功后变为可点击的“已登录”，首页显示账号下载额度。更换服务器地址会保留登录信息。
3. **搜索书籍**：首页输入书名、作者或 ISBN，点击“搜索”。当前使用网站搜索方式，展示 EPUB/TXT 结果；列表显示书名、作者和文件大小，可用翻页按钮或实体按键翻页。
4. **查看并下载**：点击结果的“查看”，进入完整书名、作者、大小和简介页面，再点击底部“下载”；有多个可用格式时弹窗选择。详情可用实体按键或上下滑动翻页。
5. **打开或删除**：回到首页进入“已下载”，点击“打开”调用系统阅读器，或点击“删除”并确认。

### 服务器地址与镜像来源（XTApp）

| 首页按钮 | 地址来源与行为 |
| --- | --- |
| 检测服务器地址 | 尝试内置原链接候选列表，包含 `https://z-lib.gd` 等域名。完整列表见 [xtapp/mirrors.lua](xtapp/mirrors.lua)，并非实时更新的官方地址公告。 |
| 检测服务器地址（镜像） | 运行时读取 [dongyubin/Awesome-Zlibrary](https://github.com/dongyubin/Awesome-Zlibrary) 的 README，提取“国内网络是否能访问”表格中标记可用的地址，覆盖本地候选列表后检测；读取失败时保留上次列表。 |

镜像目录由第三方维护，其可用标记不保证当前网络一定可达，也不代表 Z-Library 官方背书。检测通过仅表示检测接口可达，搜索、登录或下载仍可能受上游限制。

XTApp 使用设备当前的 Wi-Fi 网络，没有内置 HTTP/SOCKS5 代理。请求协议研究参考 [heartleo/zlib](https://github.com/heartleo/zlib)，使用独立 Lua 实现。

### 已知限制（XTApp）

- 当前固件直接下载上限为 **8 MiB**；超过时点击“下载”会提示，请通过浏览器下载后传书。
- 固件不提供实时下载字节回调，因此显示等待时间，不显示模拟百分比。
- 上游网页或验证机制变化可能导致不可用；不承诺永久稳定。
- 原生版密码输入目前为明文，便于小屏触控核对；密码仅用于当次登录，会话保存在设备应用状态中，请勿共享状态文件。
- 免费/付费下载额度以账号实际响应为准；不提供电子书文件，不绕过账号权限或下载额度。

### 离线回归测试（XTApp）

在仓库根目录安装 [uv](https://docs.astral.sh/uv/)，执行：

```sh
uv run --no-project --with lupa python tests/web_regression.py
uv run --no-project --with lupa python tests/web_ui_regression.py
uv run --no-project --with lupa python tests/network_regression.py
uv run --no-project --with lupa python tests/quota_regression.py
uv run --no-project --with lupa python tests/transfer_status_regression.py
uv run --no-project --with lupa python tests/locale_regression.py
```

---

## 开源许可与贡献

- **Android Flutter 客户端**（`lib/`、`android/`、`test/` 等，衍生自 OpenlibExtended）：**AGPL-3.0**，详见 [LICENSE](LICENSE) 与 [NOTICE.md](NOTICE.md)。
- **XTApp 客户端**（`xtapp/`、`tests/`）：**MIT**，详见 [NOTICE.md](NOTICE.md)。

提交 Issue 请附版本号/构建号、设备型号与脱敏错误日志，**不要上传密码、Cookie、会话 key 或电子书文件**。
