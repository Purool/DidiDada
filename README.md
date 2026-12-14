# 滴滴哒哒 / DidiDada

一个用 UIKit 重写的第三方 B 站客户端，最低支持 iOS 14.0，仅 iPhone。

- Bundle ID：`com.kian.dididada`
- 显示名称：滴滴哒哒
- 架构：MVVM + RxSwift/RxCocoa + Router
- 网络：Alamofire + RxAlamofire
- 图片：Kingfisher
- 布局：SnapKit
- 下拉刷新：KafkaRefresh
- 工具扩展：SwifterSwift
- 深色模式：跟随系统 / 浅色 / 深色
- 图片：Kingfisher + `ResizingImageProcessor` 按显示尺寸解码，内存缓存上限 80MB
- 许可：GPLv3；非官方产品，与哔哩哔哩无合作关系

## 当前 P0 状态

已跑通：

- 首页推荐流（真实接口、分页、下拉刷新、深色模式）
- 视频详情（详情、播放地址、相关推荐、点赞/投币入口）
- AVPlayer 播放（系统播放控件、全屏、后台音频、Referer 请求头）
- 评论列表（主评论、置顶、分页）
- 搜索（热搜、历史、视频/用户切换、结果分页）
- 排行榜（19 个分区、榜单列表）
- 动态（未登录提示；登录后走关注动态接口）
- 我的（登录态、入口、设置）
- 用户主页（用户卡片、关注、粉丝、签名、投稿）
- 登录（B 站二维码扫码登录，Keychain 持久化 Cookie）
- 设置（外观三态、清缓存、关于、GPLv3 声明）
- **P1 首批**：收藏夹列表/内容、观看历史、稍后再看、关注/粉丝列表、视频详情收藏到收藏夹、历史/稍后再看滑动删除、清空历史、关注列表取关
- **P1 第二批**：番剧（搜索/详情/分集/播放）、专栏（WKWebView）、私信（会话列表/聊天/发送）
- **P1 收尾**：用户主页“私信”入口、关注/粉丝列表真实粉丝数（可见 cell 懒加载）、视频详情“稍后再看”、番剧/专栏/私信入口
- **P2**：视频弹幕（XML 解析 + 自绘滚动层 + 开关）、播放器双击左右 10 秒、合集列表、评论发送

已知限制：

- 用户主页“投稿”已按空间接口的 `dm_img_*` 参数、桌面 UA、`buvid_fp` 和空间 Referer 对齐；若仍被风控，先确认已登录并重试，必要时在网页端触发一次空间访问。
- 动态流需要登录后才有内容。
- 关注/粉丝列表接口本身不返回粉丝数和投稿数；P1 收尾已对可见 cell 懒加载 `/x/relation/stat` 显示真实粉丝数，不再显示假的“0 粉丝 · 0 投稿”。投稿数仍不展示。
- 直播、下载按需求跳过；番剧、专栏、私信已接入。
- 私信当前为轮询刷新（8 秒），不支持图片消息和实时推送；打开会话和发送消息需要登录。
- P2 未做：消息通知、动态发布、直播、下载（按需求跳过）。弹幕只做了普通滚动弹幕，未做顶部/底部固定弹幕、发送弹幕和 WebSocket 直播弹幕。
- 番剧/专栏入口在“我的”页；搜索页也支持“番剧 / 专栏”分段。
- 项目内仍有开发期诊断代码痕迹的位置已清理；如后续加日志，请勿打印 Cookie。
- 图片统一按控件尺寸缩放到目标尺寸后再缓存，避免 1080p/4K 封面原图长期占用内存。

## 构建

```bash
cd DidiDada
pod install
open DidiDada.xcworkspace
```

或命令行：

```bash
cd DidiDada
xcodebuild \
  -workspace DidiDada.xcworkspace \
  -scheme DidiDada \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath DerivedData \
  CODE_SIGNING_ALLOWED=NO build
```

> 依赖统一走 CocoaPods（包括 KafkaRefresh，它没有可用的 SPM 版本）。  
> 首次 `pod install` 需要网络；如 GitHub 拉取失败，可重试，或按下面方式走代理。

## 代理（可选）

如果 SPM / GitHub 拉取超时：

```bash
export https_proxy=http://127.0.0.1:7897
export http_proxy=http://127.0.0.1:7897
export all_proxy=socks5://127.0.0.1:7897
```

`xcodebuild -resolvePackageDependencies` 也会继承这些环境变量。当前工程使用 CocoaPods，不依赖 SPM 包；后续如果迁到 SPM，记得在命令前带上代理环境变量。

## 调试日志

Debug 构建下，控制台会输出统一的接口日志，前缀为 `[DidiDada]`：

```text
[DidiDada] ➡️ GET /x/v2/history
[DidiDada] ✅ /x/v2/history HTTP 200 code=0 120ms
[DidiDada] ❌ /x/v2/history decode failed: ... body=...
```

- 只打印请求路径、HTTP 状态、业务 `code`、耗时和错误体片段，**不打印 Cookie/SESSDATA**。
- 失败时优先看 `[DidiDada][ERROR]`；如果是 `decode failed`，日志里会带响应前 300 字符。
- 当前没有引入第三方日志库；使用系统 `OSLog` + Debug `print`。如果后续需要抓包级网络面板，可以再加 Pulse（SPM）。

## 目录

```text
DidiDada/
├── DidiDada.xcodeproj
├── DidiDada.xcworkspace        # pod install 生成
├── Podfile / Podfile.lock
├── DidiDada/
│   ├── App/                    # AppDelegate / SceneDelegate / Router / TabBar
│   ├── Core/
│   │   ├── Network/            # BiliClient / WBI / Cookie / LoginService / Models
│   │   ├── Theme/              # BiliColor / BiliFont / ThemeManager
│   │   ├── UI/                 # BaseVC / StateView / Refresh / Cells
│   │   └── Utils/
│   ├── Features/               # Home / Video / Comments / Search / Rankings ...
│   └── Resources/
└── generate_project.rb         # 工程生成脚本（首次）
```

## 免责声明

本项目仅供学习与技术研究，不提供 VIP/付费内容破解，不存储或分发 B 站内容。接口归哔哩哔哩所有，使用需遵守其服务条款。若权利人认为内容不当，请联系删除。
