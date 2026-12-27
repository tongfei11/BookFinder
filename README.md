# 找书神器 · BookFinder
[English](README.en.md)

面向中文读者与墨水屏设备的**多书源电子书检索与下载客户端**，当前包含两个版本：

- **Android 版（`v0.2.1`，构建 `0074`）**：基于 Flutter / OpenlibExtended 深度改造，同一套安装包内置「完整版（Material 3 Expressive）」与「极速版（纯原生 Android 2D 墨水屏界面 + 后台无头 FlutterEngine）」，兼顾彩屏手机/平板、现代墨水屏以及 512MB～1GB 老旧墨水屏阅读器（KPW3/4/5、Kobo 刷安卓、Nook GlowLight 等），聚焦「找书 → 下载 → 外部阅读器打开」。
- **阅星瞳 X4 Pro 版（XTApp 构建 `0031`）**：独立 Lua 实现，适配阅星瞳 X4 Pro 墨水屏触控与实体按键。

本项目不是 Z-Library 或任何书库的官方应用，不提供电子书文件或共享账号，请仅获取和使用你有权访问的资源。

![商店封面](store-assets/cover-1200x675.png)

---

## Android 版（`v0.2.1` · 构建 `0074`）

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

### 核心功能

- **多书源流式并发搜书（整本 + 分章合并导出）**：
  - 首次安装默认开启：**Z-Library**、**Library Genesis**、**CopyManga 轻小说**、**SF轻小说**、**笔趣阁（多镜像）**、**全本小说网**。
  - 可选开启（设置 → 书源管理）：**好读网**、**苦瓜书盘**、**WeLib**、**雅书**、**轻小说文库**、**轻小说机翻机器人（Novelia）**、**爱下电子书**、**顶点小说**、**速读谷**、**书海阁**、**哔哩轻小说**。
  - 默认开启简繁同步检索，不因单个书源超时阻塞出结果；限流书源（如顶点小说 15s 冷却）支持每秒实时倒计时并自动重试；搜索结果与下载历史均支持顶部书源标签一键筛选。
  - 分章书源支持并发抓取并合成带封面/目录的 **EPUB / TXT**，内置持久化分章缓存，支持下载页批量「更新章节」与详情页原地增量更新。
- **完整榜单与书源推荐**：
  - 覆盖微信读书、豆瓣读书（含完整 **Top 250**）、番茄小说、SF轻小说（月票/打赏/热销榜）、CopyManga、轻小说机翻机器人（热门/文库更新）、晋江、17K、七猫、纵横及各直连书源推荐。
  - 支持按 20 条分页加载（豆瓣 Top 250 完整 250 条，其余榜单默认上限 100 条），排行封面右下角标注名次角标。
- **镜像更新与本地测速**：
  - 设置页拆分为「镜像更新」（管理 Z-Library / LibGen / WeLib 镜像目录）与「测速」两个独立入口，聚合 `open-slum.org`、备用镜像目录与 `Awesome-Zlibrary`，支持自定义置顶镜像。
  - 启动自动更新并持久化「上次可用节点」优先测速与调度，支持源级熔断及 Z-Library 跨域 `302` 安全跟进（非可信域自动剥离凭据）。
- **下载队列持久化与隐藏历史清单**：
  - 活动下载队列自动持久化，应用异常退出或覆盖安装后自动恢复并显示「正在读取本地进度…」断点续传。
  - 在存储目录维护隐藏清单 `.bookfinder_history.json`（兼容普通目录与 Android SAF），卸载换签重装后重新选回原目录即可找回历史与分章进度。
- **Z-Library 账号、代理凭据与额度管理**：
  - Android Keystore 加密保存 Z-Library 会话凭据与自定义代理密码（不存 SQLite 明文、不入日志、CDN 下载不携带 Cookie）；针对 `429` 限流、`517` 防火墙、人机验证提供一键切换或浏览器手动过盾入口。
- **彩屏 / 墨水屏 / 超低配极速版三形态适配**：
  - **彩屏模式（完整版）**：Material 3 Expressive 统一胶囊搜索框，列表打开详情支持封面与书名 `Hero` 共享元素飞入过渡、列表/榜单切换淡入滑移、底栏 `Fade-Through` 与 Android 预测性返回手势。
  - **墨水屏模式（完整版）**：纯白底黑字高对比、零过渡动画与不确定进度条动画、紧凑列表排版、顶部书源标签默认收起、榜单与搜索结果均支持上下/左右滑动与实体键整页翻页。
  - **原生极速版（`< 1.5 GB` 内存 / 无 GPU 设备自动启用）**：针对 KPW3/4/5、Kobo 刷安卓、1GB Nook GlowLight 等 `swiftshader` 软渲染或低内存设备，采用纯原生 Android 2D 视图 + 后台无头 `FlutterEngine` 架构，100% 复用全部 17 个书源、下载与书库逻辑，冷启动低于 2 秒、点击瞬时反馈、支持音量键/PageUp/PageDown 实体翻页键，并可在首次引导与设置页一键互切「极速版 / 完整版」。
  - **低配性能模式 & 应用内检查更新**：低内存设备自动收紧图片缓存至 10 MB / 20 张、封面降采样、搜索限制 2 并发与 450 ms 节流、跳过启动测速并默认关闭后台 WebView；完整版「设置 → 关于」与极速版「设置 → 关于与检查更新」均支持从 GitHub Releases 检查更新。
  - 支持 Android SAF 选择公共下载目录（无需强求全盘权限），下载后可直接调用系统/外部阅读器打开。

### 下载与安装

前往 [Releases · v0.2.1](https://github.com/tongfei11/BookFinder/releases/tag/v0.2.1) 按设备架构下载：

| 安装包 | 适用设备 |
| --- | --- |
| `BookFinder-0.2.1+74-arm64-v8a.apk` | **推荐**，绝大多数现代 Android 手机、平板与 64 位墨水屏阅读器 |
| `BookFinder-0.2.1+74-armeabi-v7a.apk` | 旧款 32 位 Android 设备与老款墨水屏阅读器（KPW3、Kobo、Nook 等） |
| `BookFinder-0.2.1+74-x86_64.apk` | x86_64 模拟器或平板设备 |
| `SHA256SUMS.txt` | 各安装包 SHA-256 校验值 |

> `v0.2.0` 起启用新正式签名证书；从 `v0.1.x` 或 Debug 测试版升级请先卸载旧版（已下载的电子书保留在存储目录中，重新选择原目录即可自动扫描导入），后续正式版均可直接覆盖升级。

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
