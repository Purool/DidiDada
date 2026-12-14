# 滴滴哒哒 UIKit 重写方案

> 版本：v0.1（待评审）  
> 日期：2026-12-11  
> 基线：`Darock-Bili` @ `6fe026c9e`  
> 目标：UIKit 原生重写、最低 iOS 14.0、iPhone 优先、完整深色模式  
> App：滴滴哒哒 / DidiDada，Bundle ID `com.kian.dididada`  
> 架构：MVVM + RxSwift/RxCocoa + Router/Coordinator  
> 许可：沿用 GPLv3（见 12.5 发布与合规）

---

## 0. 结论先行

1. **新建独立工程 `DidiDada`，与现有 SwiftUI 工程并存**，不直接改造现有 target。先做可运行的 P0 闭环，再按 P1/P2 补齐番剧、直播、下载、私信等。
2. **UI 全量使用 UIKit + SnapKit 代码布局**，不引入 SwiftUI；列表统一用 `UICollectionViewCompositionalLayout + UICollectionViewDiffableDataSource`（iOS 14 均可用）。
3. **网络层集中到 `BiliClient`**：Alamofire 负责请求，RxSwift 负责状态流；WBI 签名、Cookie、buvid、bili_ticket、错误码、重试全部收口，VC 不再直接 `AF.request`。
4. **播放器自研 `AVPlayer` 容器**：自定义控制层、手势、全屏、画中画、后台播放；弹幕用 `CADisplayLink + CATextLayer` 独立引擎，不依赖第三方播放器。
5. **依赖必须锁版本**：Kingfisher 最高兼容 iOS 14 的版本是 8.12.0（8.13 起要求 iOS 15）；Alamofire 用 5.11.1（5.12 起要求 iOS 15）；SwifterSwift 用 7.0.0（master 已要求 iOS 17）。
6. **`KakaRefresh` 在 GitHub 上未检索到同名仓库**，按业内同名库 **KafkaRefresh 1.7.0** 落地（ObjC、MIT、iOS 9+、仅 CocoaPods）。封装层会隔离，若你指的是别的库，替换成本小于 0.5 天。
7. **预估工作量约 17.5 人周**：2 名 iOS 约 9–11 个自然周；单人约 4–4.5 个月。P0 可独立发 TestFlight 的节点约在第 6 周。

---

## 1. 目标与边界

### 1.1 本期目标

| 项目 | 决策 |
|---|---|
| UI 框架 | UIKit，纯代码布局，无 Storyboard/XIB（启动屏除外） |
| 最低系统 | iOS 14.0 |
| 设备 | iPhone 优先；iPad 自适应放到 v1.1 |
| 架构 | MVVM + RxSwift/RxCocoa + Router；Feature 内聚 |
| 网络 | Alamofire 5.x |
| 下拉刷新 | KafkaRefresh（你写的 KakaRefresh，见 3.3） |
| 图片 | Kingfisher |
| 布局 | SnapKit（所有业务布局禁止手写 frame；弹幕/播放器绘制除外） |
| 常用扩展 | SwifterSwift（只允许在 Core/Utils 使用，避免全工程滥用） |
| 深色模式 | 跟随系统 + 手动三态（跟随系统/浅色/深色） |
| 国际化 | 复用现有 634 个 key、4 种语言（zh-Hans/zh-Hant/en/ja） |
| Apple Watch | 不适配，不建 watch target |
| 包管理 | SPM 为主 + CocoaPods 仅接 KafkaRefresh |

### 1.2 非目标（本期不做）

- watchOS、WidgetKit、Safari Extension、visionOS。
- 皮肤/装扮商店（现有 `SkinChooserView` 那套）——放 P2/P3，接口和资源体系先预留。
- VIP/大会员内容破解、DRM 绕过、付费内容下载。
- 直播推流、开播、礼物榜单完整生态。
- iPad 分栏/多窗口（v1.1）。
- 服务端自建代理/转码。

### 1.3 验收标准（Definition of Done）

- [ ] `xcodebuild` 在 iOS 14.0 deployment target 下无错误，警告不新增。
- [ ] P0 页面全部可用：首页推荐、视频详情、播放器、评论、搜索、排行榜、动态、我的、用户主页、登录、设置。
- [ ] 深色/浅色模式逐页检查通过，无硬编码浅色背景、无黑字黑底。
- [ ] 登录态可持久化，杀进程重开仍有效；退出登录清空 Keychain/Cookie/缓存。
- [ ] 首页/视频页/评论页在 iPhone 13 级别设备上滚动稳定 60fps，无持续内存增长。
- [ ] 播放器支持：播放/暂停、进度、倍速、清晰度、全屏、PiP、后台音频、弹幕开关。
- [ ] 单元测试覆盖 WBI、BV/AV 转换、关键 Decoder、Paginator、核心 ViewModel；关键页面有 UI 冒烟测试。
- [ ] 具备隐私清单、GPLv3 声明、非官方声明、用户协议/隐私政策入口。
- [ ] TestFlight 可安装，冷启动 < 2s（iPhone 13，Wi-Fi）。

---

## 2. 现状盘点

### 2.1 代码规模

| 维度 | 现状 |
|---|---|
| Swift 代码 | 17,194 行（不含 `Localizable.xcstrings`） |
| 文件数 | 58 个 Swift 文件 |
| 主 App 最低系统 | iOS 17.0（工程内另有 16.0 配置） |
| watchOS | watchOS 9.0，且使用 `Dynamic` 私有框架 |
| 页面/功能模块 | 首页、排行榜、搜索、动态、我的、视频、番剧、直播、评论、用户、设置等 |
| 网络接口 | `api.bilibili.com` 下 52 个唯一 path，另有 passport/live/vc/search 域名 |
| 本地化 | 634 个 key，4 种语言 |
| 测试 | 3 个测试文件，约 254 行 |

### 2.2 现有页面清单

| 优先级 | 页面 | 现有实现 | 备注 |
|---|---|---|---|
| P0 | 首页推荐 | `InMain/MainView.swift` | WBI 推荐流、分页、公告/更新提示 |
| P0 | 视频详情 | `Video/VideoDetailView.swift`（1,416 行） | 详情、分P、相关、标签、点赞/投币/收藏 |
| P0 | 视频播放 | `Video/VideoPlayerView.swift`（698 行） | AZVideoPlayer + AVPlayer + 简易弹幕 |
| P0 | 评论 | `GlobalView/CommentsView.swift` | 主楼、置顶、楼中楼、点赞/点踩、发送 |
| P0 | 搜索 | `InMain/SearchView.swift` | 热搜、历史、视频/用户/专栏/番剧/直播 |
| P0 | 排行榜 | `InMain/RankingsView.swift` | 19 个分区 |
| P0 | 动态 | `UserDynamic/UserDynamicMainView.swift` | 文本/图文/视频/转发/专栏/直播 |
| P0 | 我的 | `PersonalCenter/PersonAccountView.swift` | 登录态、入口聚合 |
| P0 | 用户主页 | `PersonalCenter/UserDetailView.swift`（1,175 行） | 头部、关注、投稿、专栏、动态 |
| P0 | 登录 | `Others/LoginView.swift` | 二维码、短信、极验验证码 |
| P0 | 设置 | `Others/SettingsView.swift`（1,486 行） | 播放、网络、隐私、存储等 |
| P1 | 收藏/历史/稍后再看/关注/粉丝 | `PersonalCenter/*` | 接口完整 |
| P1 | 番剧 | `Bangumi/*` | 详情、分集、播放、评论 |
| P1 | 直播 | `Live/*` | 房间信息、HLS 播放、弹幕（较弱） |
| P1 | 专栏 | `PersonalCenter/ArticleView.swift` | 目前直接 WKWebView |
| P1 | 下载/离线 | `PersonalCenter/DownloadsView.swift`、`Video/VideoDownloadView.swift` | durl MP4 下载、断点续传 |
| P1 | 私信 | `PersonalCenter/bMessage/*` | 拉历史、发送 |
| P2 | 动态发布 | `UserDynamic/DynamicSendView.swift` | 文本/图片上传 |
| P2 | 皮肤 | `Others/Skins/*` | 资源包下载/切换 |
| P2 | 二维码名片 | `PersonalCenter/SelfQrCardView.swift` | 分享用 |
| — | 网络修复/错误页/反馈 | `Errors/*` | 新工程简化为统一错误态 + 反馈入口 |

### 2.3 现有实现的主要问题

1. **巨型 View**：`VideoDetailView` 1,416 行、`SettingsView` 1,486 行、`UserDetailView` 1,175 行，状态与网络请求混在一起，难以测试和复用。
2. **字符串字典建模**：大量 `[String: String]`、`["Pic": ...]`、`["BV": ...]`，字段拼写错误只能运行时发现。
3. **网络请求分散**：VC/View 内直接 `AF.request`、`requestJSON`，没有统一超时、重试、错误码、取消、日志。
4. **回调嵌套**：多层 `requestJSON` 闭包 + `DispatchQueue`，线程切换和错误处理不可控。
5. **登录态存 UserDefaults**：`SESSDATA`、`bili_jct` 明文存 `@AppStorage`，安全性不足。
6. **测试薄弱**：核心签名、解码、分页、播放逻辑几乎没有测试。
7. **平台耦合**：大量 `#if os(watchOS)` 与 watch 专用私有 API，重写可彻底剥离。
8. **深色模式不彻底**：存在硬编码颜色、纯白/纯黑背景，播放器与 WKWebView 未统一处理。

### 2.4 可复用资产

- **接口知识**：WBI 签名、BV/AV 转换、buvid、bili_ticket、52 个接口的参数和坑。
- **本地化**：根目录 `Localizable.xcstrings`，634 key × 4 语言。
- **字体/图标**：`BiliFont.ttf`、等级/硬币等 assets。
- **JSON 样例**：`JSONReturnExamples/`（番剧详情、动态流、搜索）。
- **隐私清单**：`PrivacyInfo.xcprivacy`。
- **产品规则**：历史记录时机、弹幕开关、解析源、分区列表等。

---

## 3. 技术选型与版本锁定

### 3.1 依赖清单（精确版本）

| 库 | 版本 | 最低 iOS | 用途 | 备注 |
|---|---|---|---|---|
| Alamofire | **5.11.1** | iOS 12 | HTTP、上传、下载、拦截器 | 5.12 起要求 iOS 15，禁止升 |
| RxSwift | **6.9.1** | iOS 9 | 响应式核心 | 6.10.x 未验证，先锁 6.9.1 |
| RxCocoa | 随 RxSwift | iOS 9 | UIKit 绑定 | 同上 |
| RxAlamofire | **6.1.2** | iOS 10 | Alamofire 的 Rx 封装 | 可选；若封装不顺可去掉 |
| RxGesture | **4.0.4** | iOS 9 | 播放器手势 | 减少手写手势状态 |
| RxKeyboard | **2.0.1** | iOS 9 | 评论/私信键盘避让 | 仅两处使用 |
| Kingfisher | **8.12.0** | iOS 13 | 图片下载/缓存/降采样 | 8.13 起要求 iOS 15 |
| SnapKit | **5.7.1** | iOS 12 | 代码布局 | 稳定可用；6.0 未在本方案验证，先锁 5.7.1 |
| SwifterSwift | **7.0.0** | iOS 12 | 常用扩展 | master 已要求 iOS 17 |
| KafkaRefresh | **1.7.0** | iOS 9 | 下拉刷新/上拉加载 | ObjC、MIT、仅 CocoaPods |
| SwiftLint | 最新 | — | 代码规范 | 仅开发期，不链接进 App |

> **不要使用 “Up to Next Major” 解析 Kingfisher / Alamofire / SwifterSwift**，否则某次 `resolve` 会把最低系统抬到 iOS 15/17，直接编译失败。建议 Xcode 中锁 `Exact Version`，或用 `Package.resolved` 提交入库。

### 3.2 为什么不用 RxDataSources

- iOS 14 已原生支持 `UICollectionViewDiffableDataSource`，自带 identity、批量更新、动画。
- RxDataSources 与 diffable 两套数据源并存会增加心智负担；本项目列表形态复杂（两列瀑布、九宫格、多 Section），diffable 更稳。
- Rx 只负责 **状态流**（ViewModel → Section snapshot），不负责 cell 复用细节。
- 若团队强依赖 RxDataSources，可只在 TableView 页面局部使用，接口不变。

### 3.3 关于 KakaRefresh

- 在 GitHub 上未检索到名为 `KakaRefresh` 的仓库；能确认可用、功能对应的是 **KafkaRefresh**（`BeatsKitano/KafkaRefresh`，ObjC，MIT，1.7.0）：
  - 支持 `bindHeadRefreshHandler` / `bindFootRefreshHandler`、`beginRefreshing`、`endRefreshing`、`endRefreshingAndNoLongerRefreshingWithAlertText`。
  - 无 `Package.swift`（SPM PR #79 仍 open），只能 CocoaPods 或源码内置。
- 本方案做法：
  1. 定义 `Refreshable` 协议 + `RefreshController` 封装，业务层不直接依赖 KafkaRefresh。
  2. 用 CocoaPods 接 `KafkaRefresh 1.7.0`。
  3. 若你指的是另一个私有库，只替换 `RefreshController` 实现，预估 < 0.5 天。
- 备选：如果坚决不用 CocoaPods，可把 KafkaRefresh 源码 vendoring 成局部 SPM target；工作量约 0.5–1 天，但后续升级要自己维护。

### 3.4 包管理方案

**推荐：SPM 为主 + CocoaPods 仅接 KafkaRefresh。**

- 方案设计时：SPM 管理 Alamofire、RxSwift、RxCocoa、RxAlamofire、RxGesture、RxKeyboard、Kingfisher、SnapKit、SwifterSwift；CocoaPods 只管 KafkaRefresh。
- **P0 实施调整（2026-12-11）**：为降低首次搭建成本，P0 实际统一走 **CocoaPods**（7 个依赖 + RxRelay，共 9 个 pod），KafkaRefresh 也在其中。已验证 Xcode 26.3 下可编译、可运行。
- 后续如需迁 SPM：Swift 库逐个改为 SPM，KafkaRefresh 保留 CocoaPods（它没有合并的 SPM 支持），或 vendoring 后做本地 SPM target。
- 生成 `DidiDada.xcworkspace`，日常用 workspace 打开；`Podfile` 见附录 A。

### 3.5 iOS 14 兼容策略

| iOS 15+ API/能力 | iOS 14 替代 |
|---|---|
| `UISheetPresentationController` | 自研 `BottomSheetViewController`（`UIPresentationController` + 手势） |
| `UIButton.Configuration` | 自研 `BiliButton`（背景色/边框/高亮/加载态） |
| `String(localized:)` | `NSLocalizedString` + `L10n` 包装 |
| `NavigationStack` | `UINavigationController` + Router |
| `UIWindowScene.requestGeometryUpdate`（iOS 16） | 全屏播放器支持全方向，由用户旋转；不强制旋转 |
| `AVPictureInPictureController.isPictureInPictureSupported` 的新属性 | 用 iOS 14 可用 API，逐个 `#available` |
| `UICollectionView` 新特性 | 只用 iOS 14 已有的 CompositionalLayout / CellRegistration / Diffable |
| Swift Concurrency | 不作为主架构；Rx 为主。少量 `async/await` 仅限工具方法并做可用性保护 |

- 开发环境：Xcode 26.3 + iOS 26.2 SDK，SDK 允许的最低 deployment target 是 12.0，设 14.0 没问题。
- 本机目前只装了 iOS 26.3 模拟器 runtime；**iOS 14 兼容性必须靠真机或另装旧 runtime 验证**，不能只在 iOS 26 模拟器上验收。

---

## 4. 工程结构

### 4.1 目录树

```text
DidiDada/
├── DidiDada.xcodeproj
├── DidiDada.xcworkspace          # CocoaPods 生成
├── Podfile
├── Package.resolved                   # 必须提交
├── DidiDada/
│   ├── App/
│   │   ├── AppDelegate.swift
│   │   ├── SceneDelegate.swift
│   │   ├── AppCoordinator.swift
│   │   ├── AppEnvironment.swift
│   │   ├── AppRouter.swift
│   │   └── MainTabBarController.swift
│   ├── Core/
│   │   ├── Network/
│   │   │   ├── BiliClient.swift
│   │   │   ├── BiliEndpoint.swift
│   │   │   ├── BiliResponse.swift
│   │   │   ├── BiliError.swift
│   │   │   ├── RequestInterceptor.swift
│   │   │   ├── WBI/WBISigner.swift
│   │   │   ├── WBI/WBIKeyStore.swift
│   │   │   └── Decoding/FlexibleDecoding.swift
│   │   ├── Auth/
│   │   │   ├── AccountStore.swift
│   │   │   ├── CredentialStore.swift
│   │   │   ├── CookieStore.swift
│   │   │   └── LoginService.swift
│   │   ├── Storage/
│   │   │   ├── SettingsStore.swift
│   │   │   ├── ResponseCache.swift
│   │   │   ├── DownloadManager.swift
│   │   │   └── FileStore.swift
│   │   ├── Theme/
│   │   │   ├── BiliColor.swift
│   │   │   ├── BiliFont.swift
│   │   │   ├── ThemeManager.swift
│   │   │   └── Appearance.swift
│   │   ├── UI/
│   │   │   ├── BaseViewController.swift
│   │   │   ├── StateView.swift
│   │   │   ├── SkeletonView.swift
│   │   │   ├── ToastPresenter.swift
│   │   │   ├── BottomSheetViewController.swift
│   │   │   ├── RefreshController.swift
│   │   │   ├── EmptyStateView.swift
│   │   │   └── ErrorStateView.swift
│   │   └── Utils/
│   │       ├── Formatters.swift
│   │       ├── BVIDConverter.swift
│   │       ├── EmojiTextRenderer.swift
│   │       └── DeepLinkParser.swift
│   ├── Features/
│   │   ├── Home/
│   │   ├── Video/
│   │   ├── Player/
│   │   ├── Comments/
│   │   ├── Search/
│   │   ├── Rankings/
│   │   ├── Dynamic/
│   │   ├── User/
│   │   ├── Profile/
│   │   ├── Login/
│   │   ├── Live/
│   │   ├── Bangumi/
│   │   ├── Article/
│   │   ├── Downloads/
│   │   ├── Message/
│   │   └── Settings/
│   ├── Models/
│   │   ├── DTO/
│   │   └── Domain/
│   ├── Resources/
│   │   ├── Assets.xcassets
│   │   ├── Info.plist
│   │   ├── PrivacyInfo.xcprivacy
│   │   └── LaunchScreen.storyboard
│   └── Supporting/
│       └── FeatureFlags.swift
├── DidiDadaTests/
└── DidiDadaUITests/
```

**共享资源不复制**：新 target 直接 file reference 到仓库根部的 `Localizable.xcstrings`、`BiliFont.ttf`、`PrivacyInfo.xcprivacy`；`JSONReturnExamples/` 供测试 target 使用。避免 634 个 key 维护两份。

### 4.2 Target 配置

| 设置 | 值 |
|---|---|
| Product Name | DidiDada |
| Bundle ID | `com.kian.dididada` |
| Deployment Target | 14.0 |
| Supported Platforms | iphoneos, iphonesimulator |
| Targeted Device Family | 1（iPhone）；v1.1 改 1,2 |
| Swift Language Version | 5.0（Swift 6.2 编译器，语言模式 5） |
| Strict Concurrency | Minimal（先不引入 Swift 6 严格并发） |
| Storyboard | 无（仅 LaunchScreen） |
| Orientations | 主界面 Portrait；播放器全屏支持全部方向 |
| Background Modes | Audio（后台播放）；下载用 background URLSession，不需要 fetch |
| Bundle Display Name | 滴滴哒哒 |

### 4.3 命名约定

- VC：`HomeViewController`、`VideoDetailViewController`、`PlayerViewController`。
- VM：`HomeViewModel`、`VideoDetailViewModel`；每个 VC 一个 VM。
- Cell：`VideoCardCell`、`CommentCell`、`DynamicCell`、`RankingCell`。
- Section：`HomeSection`、`CommentSection`、`DynamicSection`（enum，带 id）。
- DTO 与 Domain 分开：`VideoDetailDTO` → `VideoDetail`；DTO 只负责 Decodable，Domain 只负责 UI。
- 所有 `Route`、`Endpoint`、`Error` 用 enum，不用字符串常量。

---

## 5. 架构设计

### 5.1 分层

```text
ViewController (UIKit)
      │  input relay / output driver
      ▼
ViewModel (RxSwift)
      │  Single<Domain> / Driver<State>
      ▼
Service / Repository
      │  BiliClient + Cache
      ▼
BiliClient (Alamofire + WBI + Cookie)
      │
      ▼
Bilibili API / Local Store
```

- View 层只做：布局、绑定、转发事件、导航。**不写业务判断、不直接请求网络。**
- ViewModel 层：输入输出转换、分页、缓存策略、错误映射；不 import UIKit，只依赖 Foundation + RxSwift/RxCocoa。
- Service 层：把 API DTO 转 Domain；组合多个请求（例如视频详情 + 点赞状态 + 投币数 + 相关推荐）。
- Router：只负责导航，不持有业务状态。

### 5.2 MVVM 契约

```swift
protocol ViewModelType {
    associatedtype Input
    associatedtype Output
    func transform(input: Input) -> Output
}

final class HomeViewModel: ViewModelType {
    struct Input {
        let refresh: PublishRelay<Void>
        let loadMore: PublishRelay<Void>
        let selectItem: PublishRelay<HomeItem>
    }

    struct Output {
        let sections: Driver<[HomeSection]>
        let isLoading: Driver<Bool>
        let isRefreshing: Driver<Bool>
        let error: Driver<BiliError>
        let route: Driver<Route>
    }

    private let service: HomeService
    private let router: Router
    private let disposeBag = DisposeBag()

    // ...
}
```

VC 绑定：

```swift
let input = HomeViewModel.Input(
    refresh: refreshRelay,
    loadMore: loadMoreRelay,
    selectItem: selectItemRelay
)
let output = viewModel.transform(input: input)

output.sections
    .drive(with: self) { owner, sections in
        owner.apply(sections, animating: true)
    }
    .disposed(by: disposeBag)

output.error
    .drive(with: self) { owner, error in
        owner.showError(error)
    }
    .disposed(by: disposeBag)
```

### 5.3 Rx 使用规则

| 场景 | 类型 | 说明 |
|---|---|---|
| UI 状态 | `Driver` | 主线程、共享、无 error；首屏有初始值 |
| 一次性请求 | `Single` | 成功/失败；`asSingle()` |
| 无返回动作 | `Completable` | 点赞、关注、删除 |
| 输入事件 | `PublishRelay` | VC → VM |
| 当前状态 | `BehaviorRelay` | VM 内部状态 |
| 错误 | `Driver<BiliError>` | 统一 toast/错误页 |

- 所有订阅必须有 `DisposeBag`；VC deinit 时自动取消。
- 网络请求用 `Single`，不要用 `Observable` + 手动 `onNext`。
- 禁止在 cell 内 `subscribe`；cell 只暴露 `configure(with:)`。
- 操作类请求统一 `ActivityIndicator` 计数，避免多个 loading 互相覆盖。
- 搜索输入 `debounce(0.3)` + `distinctUntilChanged`；翻页 `throttle` 防重复。
- 错误不吞：业务错误弹 toast，鉴权错误弹登录，风控错误展示可重试页。

### 5.4 Router / Coordinator

```swift
enum PresentStyle {
    case sheet
    case fullScreen
}

enum Route {
    case video(bvid: String, cid: Int64?)
    case player(bvid: String, cid: Int64?)
    case user(mid: Int64)
    case search(keyword: String)
    case rankings(rid: Int)
    case live(roomID: Int)
    case bangumi(seasonID: Int64)
    case article(cvid: Int)
    case comments(oid: String, type: Int)
    case login
    case settings
    case downloads
}

protocol Router: AnyObject {
    func push(_ route: Route)
    func present(_ route: Route, style: PresentStyle)
    func pop()
    func popToRoot()
}
```

- `AppRouter` 持有 `UITabBarController` 和每个 tab 的 `UINavigationController`。
- Feature 不直接 new 下一个 VC，只发 `Route`；VC 由 `ViewControllerFactory` 构建。
- Deep Link（`bilibili://video/BV...`、`https://www.bilibili.com/video/BV...`）解析成 `Route`，冷启动和热启动都走同一入口。

### 5.5 依赖注入

不用 Swinject，避免额外依赖；用轻量 `AppEnvironment`：

```swift
struct AppEnvironment {
    let client: BiliClient
    let account: AccountStore
    let settings: SettingsStore
    let downloads: DownloadManager
    let router: Router
}
```

- `AppCoordinator` 创建 environment，注入 `ViewControllerFactory`。
- 测试时替换 `BiliClientProtocol`、`AccountStoreProtocol` 即可。
- 不允许单例满天飞；只有 `AppEnvironment` 是根容器。

### 5.6 分页

```swift
enum PaginationState {
    case idle
    case loadingFirst
    case loadingMore
    case loaded(hasMore: Bool)
    case empty
    case failed(BiliError)
}

final class PagePaginator<Item> {
    private(set) var items: [Item] = []
    private(set) var page = 1
    private(set) var state: PaginationState = .idle
    // refresh() / loadMore() -> Single<[Item]>
}
```

- 页码型（评论、搜索、投稿）用 `PagePaginator`。
- 游标型（动态 `offset`、推荐 `fresh_idx`）用 `CursorPaginator`，把“下一页参数”抽象成 `Cursor`。
- 去重：按 `id` 去重，防止翻页重复。
- 空态与“没有更多”分开：空列表展示 EmptyState，末页展示 footer 文案。

### 5.7 状态与错误

每个列表页统一四态：

```text
Loading（骨架屏） → Content / Empty / Error（可重试）
```

- `StateView` 负责切换；不要每个 VC 自己写 `if isLoading { ... }`。
- 骨架屏用 `CAGradientLayer` 做 shimmer，避免引入第三方。
- 错误页包含：图标、文案、重试按钮、可选“去登录”。

---

## 6. 基础设施

### 6.1 网络层

#### 6.1.1 组件

| 组件 | 职责 |
|---|---|
| `BiliEndpoint` | 每个接口一个 case，声明 path/method/params/auth/signed/cache |
| `BiliClient` | 发请求、WBI 签名、Cookie、解码、错误映射、重试 |
| `BiliResponse<T>` | `code/message/ttl/data` 统一壳 |
| `WBIKeyStore` | 缓存 `img_key/sub_key`，1 小时刷新 |
| `WBISigner` | 参数排序、过滤、百分号编码、MD5 |
| `AuthInterceptor` | 注入 Cookie、User-Agent、Referer、Origin |
| `RetryInterceptor` | 网络错误/5xx 重试；-352 刷新 WBI 后重试一次 |
| `ResponseCache` | GET 内存 + 磁盘缓存，按 endpoint 配 TTL |
| `BiliError` | 网络/HTTP/业务/解码/取消/风控/未登录 |

#### 6.1.2 请求流程

```text
VM 调用 service
  → BiliEndpoint 组装
  → 需要 WBI 时先 sign（缓存 key）
  → AuthInterceptor 注入 Cookie/UA/Referer
  → Alamofire Session.dataRequest
  → 校验 HTTP + Bili code
  → 解码 DTO → 映射 Domain
  → 缓存（可选）
  → 返回 Single
```

#### 6.1.3 统一请求头

```http
User-Agent: Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0 Mobile/15E148 Safari/604.1
Referer: https://www.bilibili.com/
Origin: https://www.bilibili.com
Cookie: SESSDATA=...; bili_jct=...; DedeUserID=...; DedeUserID__ckMd5=...; buvid3=...; buvid4=...; bili_ticket=...
```

- UA 使用移动 Safari 或 Chrome 移动 UA；不要用默认 `CFNetwork` UA，容易触发风控。
- 播放地址请求需要 `Referer: https://www.bilibili.com/video/{bvid}`，否则 403。
- 图片请求由 Kingfisher 发，需设置 `Referer`/`User-Agent`，部分封面有防盗链。

#### 6.1.4 WBI 签名

```swift
struct WBISigner {
    private let mixinKeyEncTab: [Int] = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5, 49,
        33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13, 37, 48, 7, 16, 24, 55, 40,
        61, 26, 17, 0, 1, 60, 51, 30, 4, 22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11,
        36, 20, 34, 44, 52
    ]

    func sign(params: [String: String], imgKey: String, subKey: String) -> String {
        var p = params
        p.removeValue(forKey: "w_rid")
        p["wts"] = String(Int(Date().timeIntervalSince1970))
        let mixinKey = mixinKeyEncTab.prefix(32)
            .map { Array((imgKey + subKey).utf8)[$0] }
        let query = p.sorted { $0.key < $1.key }
            .map { key, value in
                let v = value.filter { !"!'()*".contains($0) }
                return "\(key.addingPercentEncoding(withAllowedCharacters: .biliWBIAllowed)!)=" +
                       "\(v.addingPercentEncoding(withAllowedCharacters: .biliWBIAllowed)!)"
            }
            .joined(separator: "&")
        let rid = Insecure.MD5.hash(data: Data((query + String(decoding: mixinKey, as: UTF8.self)).utf8))
            .map { String(format: "%02x", $0) }.joined()
        return query + "&w_rid=" + rid
    }
}
```

- `nav` 返回 `wbi_img.img_url` / `sub_url`，取文件名（去扩展名）作为 key。
- key 缓存 1 小时；收到 `-352` 时清缓存、重新拉 nav、重试原请求一次。
- WBI 参数里 `dm_img_list`、`dm_img_str`、`dm_cover_img_str` 等可按现有实现带固定值；不要漏。
- 签名前过滤 `!'()*`，编码字符集为 `A-Z a-z 0-9 - _ . ! ~ * ' ( )`。

#### 6.1.5 buvid / bili_ticket

- `GET /x/frontend/finger/spi` 获取 `b_3`/`b_4`，持久化；首次启动没有时先拉一次。
- `bili_ticket`：`POST /bapis/bilibili.api.ticket.v1.Ticket/GenWebTicket`，HMAC-SHA256(key: `XgwSnGZ1p`, message: `ts{timestamp}`)，表单/query 带 `key_id=ec02&hexsign=...&context[ts]=...&csrf=...`。
- `buvid_fp` 生成复杂，现有工程用固定值；新工程先沿用固定值，若风控加剧再单独研究，**不要在 P0 卡住**。
- `ExClimbWuzhi` 指纹上报不是必需；先不做，减少复杂度。

#### 6.1.6 解码

- 统一 `BiliResponse<T: Decodable>`。
- 字段类型不稳定，使用 property wrapper：
  - `@FlexibleInt`：兼容 `Int` / `String` / `Double`。
  - `@FlexibleString`：兼容 `String` / `Int` / `Double`。
  - `@DefaultEmpty`：数组/字符串缺省。
  - `@LossyArray`：数组里单个坏元素不拖垮整体。
- 动态 `modules`、直播 `live_rcmd.content` 这类多态结构用 `JSONValue` 枚举按 key 取值，不强行 Codable。
- 日期统一转 `Date`/时间戳；数字统一 `Int64`；金额/经验用 `Double`。
- 禁止 `try!`、`as!`；解码失败要带 endpoint 和原始 JSON 片段（debug 日志，release 不打 Cookie）。

#### 6.1.7 重试与限流

- 只对网络错误、超时、5xx 自动重试，最多 2 次，指数退避 0.5s/1.5s。
- 业务错误（-101/-352/-412/-799 等）走单独策略，不盲目重试。
- 全局并发上限：API 6 个、图片 8 个；搜索输入 300ms debounce。
- 页面离开时取消该页面的请求（`Disposable` 释放即可）。
- 同一 endpoint + 参数在 1 秒内重复请求，直接复用 in-flight `Single`。

### 6.2 登录与账号

#### 6.2.1 登录方式优先级

1. **二维码登录（主）**：`qrcode/generate` → 本地 CoreImage 生成二维码 → 2s 轮询 `qrcode/poll`。
2. **Web 登录（兜底）**：`WKWebView` 打开 passport 登录页，监听 `WKHTTPCookieStore`，成功后提取 Cookie。
3. **短信登录（P1）**：极验验证码 + `sms/send` + `login/sms`；现有实现依赖 Darock 的 geetest 代理，新工程先不急。

二维码状态：`86101` 未扫码、`86090` 已扫码待确认、`0` 成功、`86038` 过期；成功后 `Set-Cookie` 解析 `SESSDATA`、`bili_jct`、`DedeUserID`、`DedeUserID__ckMd5`、`sid`。

#### 6.2.2 存储

- `CredentialStore` 用 Keychain（`kSecClassGenericPassword`，`kSecAttrAccessibleAfterFirstUnlock`）存 Cookie 字段；**不再用 UserDefaults 存 SESSDATA**。
- `AccountStore` 存多账号列表（JSON 编码后写 Keychain 或加密文件），字段：`mid`、`name`、`face`、`sessdata`、`biliJct`、`ckMd5`、`lastUsedAt`。
- 登录成功同步 `HTTPCookieStorage.shared`；所有 API 请求由 `AuthInterceptor` 从 CookieStore 生成 Cookie 头，避免依赖 URLSession 自动 Cookie 的时序问题。
- 退出登录：清 Keychain、`HTTPCookieStorage`、`WKWebsiteDataStore`、用户相关缓存、`ResponseCache`。

#### 6.2.3 会话校验

- 启动时若存在账号，调用 `nav` 校验 `code == 0 && data.isLogin`。
- `-101` 统一视为未登录：提示重新登录，不弹系统错误。
- `bili_ticket` 过期不阻塞浏览；只在需要时刷新。

### 6.3 图片

- Kingfisher 配置：
  - memory 100MB、disk 500MB、diskCacheExpiration 7 天。
  - `DownsamplingImageProcessor(size:)` 按 cell 尺寸降采样。
  - `RoundCornerImageProcessor` 仅头像使用，避免列表封面圆角重复解码。
  - 默认 `fade(0.2)`；列表快速滚动时关闭动画。
- `UICollectionViewDataSourcePrefetching` + `ImagePrefetcher` 预取下一页封面。
- 封面 URL 加尺寸参数（如 `@480w_270h_1c`），减少流量。
- WebP：封面优先请求 JPEG；如使用 WebP，需在 iOS 14 真机验证 ImageIO 解码，失败时回退 `@.jpg` 或接 WebP processor。
- GIF/动态图：仅动态详情用 `AnimatedImageView`，列表不用。
- 占位图：统一 `Placeholder`，深色模式有对应色值。
- 内存警告：`KingfisherManager.shared.cache.clearMemoryCache()`；设置页提供“清理图片缓存”。

### 6.4 下拉刷新与分页

```swift
protocol RefreshControllerDelegate: AnyObject {
    func refreshControllerDidTriggerRefresh()
    func refreshControllerDidTriggerLoadMore()
}

final class RefreshController {
    func attach(to scrollView: UIScrollView, delegate: RefreshControllerDelegate)
    func beginRefreshing()
    func endRefreshing(hasMore: Bool)
    func endRefreshingWithEmpty()
    func updateTheme(_ theme: BiliTheme)
}
```

- 头部：`bindHeadRefreshHandler`，主题色 `BiliColor.brand`。
- 底部：`bindFootRefreshHandler`；无更多时 `endRefreshingAndNoLongerRefreshingWithAlertText("没有更多了")`。
- 首次进入自动刷新；空列表显示 EmptyState，不显示 footer。
- 刷新时保留旧数据，避免闪白；刷新完成 diffable 动画更新。
- 深色模式切换时更新 `themeColor` 并重新应用。
- iOS 14 的 `contentInsetAdjustmentBehavior` 与 KafkaRefresh 的 contentInset 自适应要验证（重点在 TabBar + NavigationBar 的页面）。

### 6.5 存储与下载

| 数据 | 方案 |
|---|---|
| 设置项 | `UserDefaults`（`SettingsStore` 强类型包装） |
| 登录凭据 | Keychain |
| API 响应缓存 | 内存 `NSCache` + 磁盘 JSON（按 endpoint TTL） |
| 图片 | Kingfisher 自带磁盘缓存 |
| 下载元数据 | `Documents/Downloads/metadata.json`（Codable） |
| 下载文件 | `Documents/Downloads/{bvid}_{cid}.mp4`，`FileProtectionType.completeUntilFirstUserAuthentication` |
| 观看历史 | 服务端 `/x/v2/history`；本地只缓存最近一次用于秒开 |
| 搜索历史 | `UserDefaults`，最多 20 条 |

下载管理器：

- `Alamofire.Session` + `URLSessionConfiguration.background(withIdentifier:)`，用 `DownloadRequest` 支持 App 退到后台继续下载。
- 任务模型：`id`、`bvid`、`cid`、`title`、`cover`、`upName`、`quality`、`state`、`progress`、`resumeData`、`fileURL`。
- 状态机：`queued → downloading → paused → completed / failed`。
- 断点续传：保存 `resumeData`；App 重启后恢复。
- 磁盘空间检查：开始前要求剩余空间 > 文件大小 × 1.5。
- 失败重试 2 次；仍失败标记 failed，可手动重试。
- 离线播放：本地 `AVPlayer`，不走网络；播放进度可本地记录。
- 注意：只下载当前账号有权访问的 durl MP4；DASH 音视频合并放 P2（`AVAssetExportSession`，并处理 HEVC/AV1 兼容性）。

### 6.6 深色模式与设计系统

#### 6.6.1 颜色 Token

| Token | Light | Dark |
|---|---|---|
| `bgBase` | `#F6F7F8` | `#0F0F0F` |
| `bgCard` | `#FFFFFF` | `#1A1A1A` |
| `bgElevated` | `#FFFFFF` | `#222222` |
| `textPrimary` | `#18191C` | `#F1F2F3` |
| `textSecondary` | `#61666D` | `#A0A4A8` |
| `textTertiary` | `#9499A0` | `#6D7278` |
| `separator` | `#E3E5E7` | `#2F3134` |
| `brand` | `#FB7299` | `#FF85A9` |
| `brandPressed` | `#E45C86` | `#E86F95` |
| `blue` | `#00AEEC` | `#33BEF2` |
| `danger` | `#F56C6C` | `#FF7B7B` |
| `overlay` | `#000000 @ 40%` | `#000000 @ 60%` |

- 全部放 `Assets.xcassets/Colors/*.colorset`，配置 Any/Dark。
- 代码里只引用 `BiliColor.bgBase` 这类语义 token，**禁止 `UIColor.white`/`.black` 直接写业务 UI**。
- `CGColor`（layer 边框、渐变）用 `traitCollection.resolveColor` 重新解析，`traitCollectionDidChange` 时刷新。

#### 6.6.2 字体与排版

- 正文用系统字体 + `UIFontMetrics` 支持 Dynamic Type；标题用 `UIFont.systemFont(ofSize:weight:)` + `scaledFont`。
- `BiliFont.ttf` 只用于 B 站图标字形（如硬币、等级），不用于正文。
- 行高：正文 20–22，标题 24–28；评论正文 22，二级信息 16。
- 支持 `UIContentSizeCategory` 到 AX3；超大字号下卡片改为单列、按钮换行。

#### 6.6.3 组件规范

- 卡片圆角 12，头像圆形，封面圆角 8，按钮圆角 8/18。
- 间距：页面左右 16，卡片内 12，模块间 12/16，列表行高自适应。
- 分割线 0.5pt（`1/UIScreen.main.scale`）。
- 导航栏：`UINavigationBarAppearance` 不透明背景 + 0.5pt 分割线；大标题页面用 large title。
- TabBar：`UITabBarAppearance` 不透明；选中色 `brand`，未选中 `textSecondary`。
- 刷新控件：KafkaRefresh 主题色 `brand`，深色模式重新设置。
- Toast：顶部/底部浮层，2s 自动消失；不阻塞交互。
- BottomSheet：自研，支持 `.medium/.large` 两档 + 下拉关闭 + 安全区。

#### 6.6.4 深色模式落地细节

- 启动时读取 `AppearanceMode`（system/light/dark），设置 `window.overrideUserInterfaceStyle`。
- 设置页切换后立即生效，不重启。
- WKWebView：注入 `:root { color-scheme: dark; }` 和 B 站页面暗色 CSS；`traitCollectionDidChange` 时重新注入。
- 播放器：控制层用 `bgElevated @ 80%`，弹幕默认白色 + 黑色描边；顶部/底部渐变遮罩。
- 图片：头像/封面不变；图标用 template rendering mode，跟随 tint。
- 启动屏：用 `LaunchScreen.storyboard` + 背景色 asset，自动适配深色。
- 状态栏：导航栏深色时 `.lightContent`，浅色时 `.default`；由 `preferredStatusBarStyle` 统一。
- 验收：每个页面在浅色/深色、标准/大字号下截图对比；见 12.2。

### 6.7 国际化与无障碍

- 复用 `Localizable.xcstrings`，用 `L10n.text("key")` 包装 `NSLocalizedString`。
- 新增文案必须同时补 4 种语言；缺失时 fallback 中文。
- `InfoPlist.strings` 提供 App 名称、相册权限说明等 4 语言版本。
- 无障碍：
  - 所有图标按钮有 `accessibilityLabel`。
  - 视频卡片合并成一个 accessibility element，label = 标题 + UP + 播放量。
  - 评论支持 VoiceOver 逐段朗读；图片有 alt。
  - 支持 Reduce Motion：关闭骨架 shimmer、弹幕减少动效。
  - 对比度：正文至少 4.5:1；深色模式单独验证。
  - 支持 `UIAccessibility.isBoldTextEnabled`。

### 6.8 日志、隐私与安全

- `OSLog` 分 category：`network`、`auth`、`player`、`danmaku`、`ui`、`download`。
- 日志中 Cookie、SESSDATA、bili_jct、手机号必须 `.private` 或直接不打印。
- Release 关闭详细网络日志；Debug 提供“网络请求查看器”（内存环形 buffer）。
- ATS：不允许 HTTP；图片/API 全 HTTPS。
- 隐私清单 `PrivacyInfo.xcprivacy`：声明 UserDefaults、文件时间戳等 required reason API；无跟踪。
- 相册权限：仅动态发布/评论发图时请求；文案说明用途。
- 不接入第三方统计/广告 SDK；崩溃收集可选（如接入需更新隐私政策）。

---

## 7. 页面与功能拆解

### 7.1 导航结构

建议 5 个 Tab（顺序可讨论）：

```text
首页（推荐）  |  动态  |  排行榜  |  搜索  |  我的
```

- 每个 Tab 一个 `UINavigationController`。
- 首页左上角头像 → 我的；搜索 Tab 点击时自动聚焦搜索框。
- 全屏播放器、登录页、图片查看器用 present。
- 详情页统一隐藏 TabBar（`hidesBottomBarWhenPushed = true`）。

### 7.2 P0 页面

#### 7.2.1 首页推荐

- 布局：两列瀑布/网格（16:9 封面 + 2 行标题 + UP + 播放/弹幕）；设置可切“大卡片单列”。
- 数据：`/x/web-interface/wbi/index/top/feed/rcmd`，WBI 签名；过滤无 `bvid` 的广告项。
- 分页：`fresh_idx`、`fresh_idx_1h`、`brush`、`ps=20`、`seo_info`；刷新重置。
- 交互：下拉刷新、上拉加载、点击进详情、长按菜单（稍后再看/不感兴趣/分享）。
- 状态：首屏骨架 6 个卡片；空/错误/离线统一 StateView。
- 可选：顶部公告条、版本更新提示（做成可配置，不硬编码 Darock 逻辑）。
- 性能：封面降采样、预取、cell 高度缓存。

#### 7.2.2 视频详情

- 顶部：播放器区域（16:9）+ 标题 + 播放/弹幕/评论/点赞/投币/收藏/分享统计。
- UP 区：头像、昵称、粉丝数、关注按钮、私信入口。
- 操作栏：点赞、投币、收藏、分享、下载（P1）、更多（举报/不感兴趣/复制链接，P1）。
- 简介：可展开/收起，显示发布时间、分区、BV 号。
- 分P：横向滚动或列表，当前 P 高亮；切换 P 重新取流。
- 标签：横向滚动 chip。
- 相关推荐：双列/单列卡片。
- 评论区：前 3 条 + “查看全部评论”。
- 数据：`view` + `playurl` + `player/v2` + `online/total` + `related` + `tags` + 点赞/投币/收藏状态。
- 首次进入自动播放（可设置）；记录历史（进入/播放时/从不三档）。
- 背景：封面高斯模糊 + 深色遮罩（详情页顶部）。

#### 7.2.3 评论

- 主楼：头像、昵称、等级、IP 属地、时间、内容（最多 8 行，点击展开）、图片、点赞/点踩/回复、楼中楼预览。
- 置顶评论：`data.upper.top`，置顶标识。
- 楼中楼：点击“共 N 条回复”打开子评论页；分页。
- 排序：按热度/时间（`sort=1/0`）。
- 发送：文本 + 表情（P0）；图片（P1）；`reply/add`；成功后插入本地列表。
- 点赞/点踩：`reply/action`、`reply/hate`，乐观更新 + 失败回滚。
- 空态/关闭评论区/未登录提示。
- 文本渲染：`EmojiTextRenderer` 解析 `[表情名]`、`@用户`、链接、BV/AV；图片表情异步加载并缓存。
- 性能：富文本结果缓存；列表高度缓存；图片预取。

#### 7.2.4 搜索

- 搜索首页：搜索框、热搜（可折叠）、历史（可删除）、键盘自动聚焦。
- 结果页：Tab 切换视频/用户/专栏/番剧/直播；每类独立分页。
- 结果排序/筛选（P1）：综合/最新/最多播放；时长筛选。
- 视频结果：封面、标题（去掉 `<em>` 高亮标签）、UP、播放/弹幕。
- 用户结果：头像、昵称、粉丝、投稿数、最近 3 个视频。
- 空结果、错误、加载更多。
- 搜索建议（P1）：`s.search.bilibili.com/main/suggest?term=`，300ms debounce。
- 键盘：`RxKeyboard` 避让；滚动收起。

#### 7.2.5 排行榜

- 入口：全站 + 18 个分区（共 19 个入口；动画/音乐/舞蹈/游戏/知识/科技/运动/汽车/生活/美食/动物圈/鬼畜/时尚/娱乐/影视/纪录片/电影/电视剧）。
- 列表：排名数字（前三名高亮）、封面、标题、UP、播放/弹幕、评分/点赞（按接口返回）。
- 数据：`/x/web-interface/ranking/v2?rid=&type=all`，WBI。
- 刷新/下拉；点击进详情。
- 分区图标与颜色沿用现有设计，但改为 asset/代码配置，不硬编码 SwiftUI `Label`。

#### 7.2.6 动态

- Feed Tab：全部（后续可加“视频/图文/转发”筛选）。
- Cell 类型：
  - 纯文本：头像、昵称、时间、正文、操作栏。
  - 图文：正文 + 1/2/3/4/9 宫格；点击看大图。
  - 视频：封面 + 标题 + UP + 播放/弹幕；点击进详情。
  - 转发：原动态卡片嵌套，深度最多 2 层。
  - 专栏：封面 + 标题 + 摘要。
  - 直播：封面 + 标题 + 人气；点击进直播间。
- 分页：`offset` 游标 + `page`；刷新重置。
- 交互（P1）：点赞、评论、转发、复制、举报、不感兴趣。
- 文本折叠：超过 6 行显示“全文”。
- 图片查看器：缩放、保存、页码。

#### 7.2.7 我的

- 未登录：登录卡片 + 说明。
- 已登录：头像、昵称、签名、等级、VIP、硬币；点击进个人主页。
- 功能入口：关注列表、离线缓存、收藏、历史、稍后再看、二维码名片、反馈、设置。
- 账号切换（P1）、退出登录。
- 设置入口右上角/列表底部。

#### 7.2.8 用户主页

- 头部：背景图/头像、昵称、签名、等级、VIP、官方认证、IP 属地。
- 统计：关注、粉丝、获赞（可选）、硬币（仅自己）。
- 操作：关注/取关、私信、分享。
- Tabs：主页/投稿/专栏/动态（P1 可加合集/番剧）。
- 投稿列表：网格卡片，分页 50/页；空态。
- 专栏列表：封面、标题、摘要、阅读/点赞。
- 动态列表：复用动态 Cell。
- 经验条（仅自己）：等级、当前/下一级经验。
- 数据：`acc/info`、`relation/stat`、`relation`、`arc/search`、`article`、`feed/space`。

#### 7.2.9 登录

- 二维码页：二维码、状态（等待扫码/已扫码/成功/过期）、刷新按钮、切换到网页登录。
- Web 登录：WKWebView + Cookie 监听；加载失败可重试。
- 短信登录（P1）：国家区号、手机号、验证码、极验；失败提示。
- 登录成功：保存账号、同步 Cookie、刷新“我的”、关闭页面。
- 隐私/协议勾选；未勾选不允许登录。

#### 7.2.10 设置

P0 只做高频项：

| 分组 | 项 |
|---|---|
| 账号 | 当前账号、切换账号（P1）、退出登录 |
| 外观 | 跟随系统/浅色/深色、字号（可选） |
| 播放 | 默认清晰度、自动播放、记录历史时机、弹幕开关/透明度/字号/速度 |
| 网络 | 解析源（官方/第三方，默认官方；第三方 P1 可选）、清理缓存 |
| 通用 | 清除搜索历史、关于、隐私政策、用户协议、反馈 |
| 开发者 | 仅 Debug：环境切换、日志、清 Cookie、重置引导 |

P2 再加：屏幕使用时间、睡眠提醒、电池、小组件（这些与 watch/系统能力相关，UIKit 版不必全量复刻）。

### 7.3 P1 页面

#### 7.3.1 收藏 / 历史 / 稍后再看 / 关注 / 粉丝

- 收藏：收藏夹列表 → 内容列表 → 取消收藏/移动；`fav/folder/created/list-all`、`fav/resource/list`、`fav/resource/deal`。
- 历史：`/x/v2/history`，按时间分组；删除单条/清空；继续播放。
- 稍后再看：列表、添加、删除、全部已看清除；`history/toview`。
- 关注/粉丝：列表、取关/回关、搜索（P1）；`relation/followings|followers`。
- 空态与未登录态。

#### 7.3.2 番剧

- 详情：封面、标题、评分、简介、CV/制作、追番按钮、支付/会员提示。
- 分集：主章节 + 其他章节（PV/SP）；当前集高亮。
- 播放：`pgc/player/web/playurl?ep_id=&qn=&fnval=1` 取 `result.durl`；需要 DASH 时用 `fnval=16` 取 `result.dash`。
- 评论：按 `aid` 转 BV 后进评论页。
- 未登录/无权限/地区限制的错误提示。

#### 7.3.3 直播

- 房间页：播放器（HLS）、主播信息、关注、人气、分区、公告。
- 弹幕：WebSocket（`getDanmuInfo` 拿 token/host），16 字节头解析；`protover=2` 用 zlib（`Compression` 框架）解压；消息滚动列表。
- 发送弹幕：P2（需要登录 + 房间权限）。
- 礼物/SC：P2。
- 断线重连：指数退避，最多 5 次；页面离开断开。
- 低延迟：HLS 默认；不追求毫秒级。

#### 7.3.4 专栏

- WKWebView 加载 `https://www.bilibili.com/read/cv{cvid}`。
- 注入暗色 CSS、字体大小调整、图片点击预览。
- 顶部进度条、分享、用 Safari 打开。
- 可选：用 API 拉正文做原生阅读模式（P2）。

#### 7.3.5 下载 / 离线

- 视频详情“下载” → 选择分 P/清晰度 → 创建任务 → 下载列表。
- 下载中/已完成/失败分组；进度、速度、剩余时间；暂停/继续/删除。
- 离线播放页；文件缺失提示。
- 仅支持官方 MP4 durl；DASH 合并 P2。

#### 7.3.6 私信

- 会话列表（P2 需要 `fetch_session` 列表接口，当前代码只做了单会话）；先做“从用户主页进入单聊”。
- 历史消息 `fetch_session_msgs`；发送 `send_msg`；文本为主，图片 P2。
- 消息气泡、时间、已读；键盘避让。

### 7.4 P2 页面

- 动态发布：文本 + 图片上传（`upload_bfs` + `create/dyn`）、可见范围。
- 皮肤/主题包：资源下载、切换、清理；与深色模式解耦。
- iPad 自适应：双列/三栏、侧边栏、键盘快捷键。
- 直播礼物/SC/榜单。
- 通知中心/未读消息。
- 小组件（如果后续要）：独立 WidgetKit target，不在 UIKit 主工程内。

---

## 8. 接口清单

### 8.1 域名

| 别名 | 域名 |
|---|---|
| `API` | `https://api.bilibili.com` |
| `PASS` | `https://passport.bilibili.com` |
| `LIVE` | `https://api.live.bilibili.com` |
| `VC` | `https://api.vc.bilibili.com` |
| `SEARCH` | `https://s.search.bilibili.com` |

### 8.2 P0 接口

| 模块 | 方法与路径 | 关键参数 | 鉴权 | 说明 |
|---|---|---|---|---|
| 登录 | `GET PASS/x/passport-login/web/qrcode/generate` | — | 无 | 返回 `url`、`qrcode_key` |
| 登录 | `GET PASS/x/passport-login/web/qrcode/poll` | `qrcode_key` | 无 | 轮询扫码状态 |
| 登录 | `GET PASS/x/passport-login/captcha` | `source=main_web` | 无 | 极验参数（P1） |
| 登录 | `POST PASS/x/passport-login/web/sms/send` | `cid,tel,token,challenge,validate,seccode` | 无 | 短信验证码（P1） |
| 登录 | `POST PASS/x/passport-login/web/login/sms` | `cid,tel,code,captcha_key` | 无 | 短信登录（P1） |
| 账号 | `GET API/x/web-interface/nav` | — | Cookie | 用户信息 + WBI keys + 登录态 |
| 账号 | `GET API/x/frontend/finger/spi` | — | 无 | `b_3`/`b_4` |
| 账号 | `POST API/bapis/bilibili.api.ticket.v1.Ticket/GenWebTicket` | `key_id,hexsign,context[ts],csrf` | Cookie | `bili_ticket` |
| 首页 | `GET API/x/web-interface/wbi/index/top/feed/rcmd` | `y_num,fresh_type,feed_version,fresh_idx_1h,fetch_row,fresh_idx,brush,homepage_ver,ps,last_y_num,screen,seo_info` | WBI | 推荐流；过滤广告 |
| 视频 | `GET API/x/web-interface/view` | `bvid` | 可选 Cookie | 详情、分P、UP、统计 |
| 播放 | `GET API/x/player/playurl` | `bvid,cid,qn,fnval,fnver,fourk` | Cookie | DASH/durl |
| 播放 | `GET API/x/player/v2` | `bvid,cid` | Cookie | 字幕、播放器配置 |
| 播放 | `GET API/x/player/online/total` | `bvid,cid` | 可选 | 同时在看 |
| 视频 | `GET API/x/web-interface/archive/related` | `bvid` | 可选 | 相关推荐 |
| 视频 | `GET API/x/tag/archive/tags` | `bvid` | 可选 | 标签 |
| 视频 | `GET API/x/web-interface/archive/has/like` | `bvid` | Cookie | 是否点赞 |
| 视频 | `GET API/x/web-interface/archive/coins` | `bvid` | Cookie | 已投币数 |
| 视频 | `POST API/x/web-interface/archive/like` | `bvid,like,csrf` | Cookie+CSRF | 点赞/取消 |
| 视频 | `POST API/x/web-interface/coin/add` | `bvid,multiply,select_like,csrf` | Cookie+CSRF | 投币 |
| 收藏 | `GET API/x/v3/fav/folder/created/list-all` | `up_mid,rid,type=2` | Cookie | 收藏夹 + 是否已收藏 |
| 收藏 | `POST API/x/v3/fav/resource/deal` | `rid,type=2,add_media_ids,del_media_ids,csrf` | Cookie+CSRF | 收藏/取消 |
| 评论 | `GET API/x/v2/reply` | `type=1,oid,sort,ps,pn` | 可选 Cookie | 主评论；置顶在 `upper.top` |
| 评论 | `GET API/x/v2/reply/reply` | `type,oid,root,ps,pn` | 可选 Cookie | 楼中楼 |
| 评论 | `POST API/x/v2/reply/action` | `type,oid,rpid,action,csrf` | Cookie+CSRF | 点赞/取消 |
| 评论 | `POST API/x/v2/reply/hate` | `type,oid,rpid,action,csrf` | Cookie+CSRF | 点踩/取消 |
| 评论 | `POST API/x/v2/reply/add` | `type,oid,message,root,parent,csrf` | Cookie+CSRF | 发评论 |
| 搜索 | `GET API/x/web-interface/wbi/search/type` | `keyword,search_type,page` | WBI | `video/bili_user/article/media_bangumi/live_room` |
| 搜索 | `GET SEARCH/main/hotword` | — | 无 | 热搜 |
| 排行榜 | `GET API/x/web-interface/ranking/v2` | `rid,type=all` | WBI | 分区榜 |
| 动态 | `GET API/x/polymer/web-dynamic/v1/feed/all` | `type=all,offset,page` | Cookie | 关注动态 |
| 动态 | `GET API/x/polymer/web-dynamic/v1/feed/space` | `host_mid,offset` | Cookie | 用户动态 |
| 用户 | `GET API/x/space/wbi/acc/info` | `mid` | WBI | 用户详情 |
| 用户 | `GET API/x/relation` | `fid` | Cookie | 是否关注 |
| 用户 | `GET API/x/relation/stat` | `vmid` | 可选 | 关注/粉丝数 |
| 用户 | `POST API/x/relation/modify` | `fid,act,re_src,csrf` | Cookie+CSRF | 关注/取关 |
| 用户 | `GET API/x/space/wbi/arc/search` | `mid,ps,pn,order` | WBI | 投稿 |
| 用户 | `GET API/x/space/wbi/article` | `mid,ps,pn,sort` | WBI | 专栏 |
| 用户 | `GET API/x/relation/followings` | `vmid,ps,pn` | Cookie | 关注列表 |
| 用户 | `GET API/x/relation/followers` | `vmid,ps,pn` | Cookie | 粉丝列表 |

### 8.3 P1/P2 接口

| 模块 | 方法与路径 | 关键参数 | 说明 |
|---|---|---|---|
| 历史 | `GET API/x/v2/history` | `ps,pn` | 观看历史 |
| 历史 | `POST API/x/v2/history/delete` | `kid=archive_{aid}` / `pgc_{seasonID}`, `csrf` | 删除单条 |
| 历史 | `POST API/x/v2/history/clear` | `csrf` | 清空 |
| 稍后 | `GET API/x/v2/history/toview` | — | 列表 |
| 稍后 | `POST API/x/v2/history/toview/add` | `bvid,csrf` | 添加 |
| 稍后 | `POST API/x/v2/history/toview/del` | `aid`/`viewed`, `csrf` | 删除 |
| 收藏 | `GET API/x/v3/fav/resource/list` | `media_id,ps,pn` | 收藏内容 |
| 番剧 | `GET API/pgc/view/web/season` | `season_id` | 详情 |
| 番剧 | `GET API/pgc/web/season/section` | `season_id` | 分集 |
| 番剧 | `GET API/pgc/player/web/playurl` | `ep_id,qn,fnval` | 播放 |
| 直播 | `GET LIVE/room/v1/Room/get_info` | `room_id` | 房间信息 |
| 直播 | `GET LIVE/room/v1/Room/playUrl` | `cid,qn,platform=h5` | HLS 地址 |
| 直播 | `GET LIVE/xlive/web-room/v1/index/getDanmuInfo` | `id` | token + host |
| 私信 | `GET VC/svr_sync/v1/svr_sync/fetch_session_msgs` | `talker_id,session_type=1,size` | 历史 |
| 私信 | `POST VC/web_im/v1/web_im/send_msg` | `msg[sender_uid]` 等 | 发送 |
| 弹幕 | `GET API/x/v1/dm/list.so` | `oid=cid` | XML 弹幕 |
| 弹幕 | `POST API/x/v2/dm/post` | `oid,msg,color,fontsize,pool,mode,progress,plat,csrf` | 发弹幕 |
| 心跳 | `POST API/x/click-interface/web/heartbeat` | `bvid,cid,mid,csrf,played_time,real_time,type,dt,play_type` | 历史进度 |
| 动态 | `POST API/x/dynamic/feed/create/dyn` | `csrf` + 表单 | 发布（P2） |
| 动态 | `POST API/x/dynamic/feed/draw/upload_bfs` | 文件 | 图片上传（P2） |
| 合集 | `GET API/x/polymer/web-space/seasons_archives_list` | `mid,season_id` | 合集（P2） |

### 8.4 接口约定

- 所有 `POST` 修改类接口必须带 `csrf=bili_jct`。
- `WBI` 标记的接口必须先签名；`nav` 也用于取 WBI key。
- `type`：视频评论 `1`，动态图文 `11`，动态 `17`；番剧评论用 `aid` 转 BV。
- 分页：`ps`/`pn` 型注意首页 `pn=1`；动态用 `offset` 游标，不要只依赖 `page`。
- 返回 `code != 0` 时，`data` 可能为 null；不要强解。
- `-352`：WBI 失效；`-412`：风控；`-799`：请求过快；`-101`：未登录。
- 接口可能随时变更；所有 DTO 加 `unknown` 容错，关键接口用 `JSONReturnExamples` 做回归测试。

### 8.5 错误码映射

| code / 状态 | 含义 | 处理 |
|---|---|---|
| `0` | 成功 | 正常 |
| `-101` | 账号未登录 | 提示登录；不重试 |
| `-400` | 请求错误 | 展示 message；不重试 |
| `-403` | 权限不足 | 展示“无权限/需要大会员” |
| `-404` | 不存在 | 空态/返回 |
| `-352` | WBI 签名错误 | 清 key、重拉 nav、重试 1 次 |
| `-412` | 风控拦截 | 停止自动重试；提示稍后再试/网页登录 |
| `-509` | 请求过于频繁 | 退避 3s 后重试 1 次 |
| `-799` | 请求过快 | 退避 + 限流 |
| HTTP 403/412 | 防盗链/风控 | 检查 Referer/UA/Cookie；提示 |
| 86038 | 二维码过期 | 刷新二维码 |
| 86090 | 已扫码待确认 | 更新 UI |
| 86101 | 未扫码 | 继续轮询 |

---

## 9. 视频播放专项

### 9.1 取流流程

```text
videoDetail(bvid)
  → /x/web-interface/view 拿 cid/pages
  → P0: /x/player/playurl?bvid&cid&qn&fnval=1（durl MP4）
  → P1: /x/player/playurl?bvid&cid&qn&fnval=16&fnver=0&fourk=1（DASH）
  → 选流：
       durl[0].url（MP4，P0 直接播）
       dash.video[] + dash.audio[]（优先 codecid=7 H.264，P1 合并后播）
  → AVPlayerItem(url) / AVMutableComposition
  → AVPlayer + PlayerView
```

- `qn`：16=360P、32=480P、64=720P、80=1080P、112=1080P+、116=1080P60、120=4K、125=HDR、126=杜比、127=8K。
- `fnval=16` 请求 DASH；`fnval=1` 请求 MP4 durl。
- DASH 需要分别选 video/audio，再用 `AVMutableComposition` 或直接两个 `AVPlayerItem`？**AVPlayer 不能同时播两个独立 URL**；P0 先走 durl MP4，P1 做 DASH 合并（`AVMutableComposition` + `AVAssetExportSession` 或 `AVPlayerItem` 多 track 组合）。
- 兼容性：优先 H.264（codecid 7），AV1（codecid 13）在旧设备不支持；HEVC（12）按设备能力选择。
- 音轨：优先最高码率 AAC；杜比/FLAC 不支持时回退普通音轨。
- 失败：换码率/换 durl 重试一次；仍失败显示“播放地址无效”。

### 9.2 播放器 UI

```text
┌──────────────────────────────────────┐
│ ← 标题                          ⋯   │  顶部渐变
│                                      │
│             [播放/暂停]              │  中央
│                                      │
│  00:12 ───────●──────── 12:30       │  底部控制
│  ▶  ⏭  倍速  清晰度  弹幕  ⛶       │
└──────────────────────────────────────┘
```

- 顶部：返回、标题（跑马灯）、更多（下载/分享/举报）。
- 底部：播放/暂停、进度条（含缓冲进度）、时间、倍速、清晰度、弹幕开关、全屏。
- 中央：大播放按钮、loading、重试。
- 手势：
  - 单击显示/隐藏控制层（3s 自动隐藏）。
  - 双击播放/暂停（可配置为左右快进/快退 10s）。
  - 水平拖动： seek 预览（显示目标时间）。
  - 左侧上下：亮度；右侧上下：音量。
  - 双指捏合：画面缩放/适应。
  - 长按：2x 倍速。
  - 锁定：锁定后隐藏控制，仅保留解锁按钮。
- 全屏：独立 `PlayerViewController`，`modalPresentationStyle = .fullScreen`，支持横竖屏；状态栏隐藏；Home Indicator 延迟隐藏。
- 小窗：`AVPictureInPictureController(playerLayer:)`；`canStartPictureInPictureAutomaticallyFromInline`（iOS 14.2+，需 `#available`）。
- 后台：`AVAudioSession.Category.playback` + `.moviePlayback`；`MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`（播放/暂停/进度/下一集）。
- 中断：来电/其他音频打断后恢复；耳机拔出暂停。
- 错误：`AVPlayerItem.status == .failed`、`AVPlayerItemFailedToPlayToEndTime`、`stalled` 分别处理。

### 9.3 弹幕引擎

```text
DanmakuFetcher (XMLParser)
  → [DanmakuItem]
  → DanmakuEngine (CADisplayLink, lanes, collision)
  → DanmakuCanvasView (CATextLayer)
```

- 获取：`/x/v1/dm/list.so?oid=cid`；解析 `<d p="time,mode,size,color,timestamp,pool,uid,...">text</d>`。
- 模式：1/2/3 滚动、4 底部、5 顶部、6 逆向、7 高级、8 代码；P0 支持 1/2/3/4/5。
- 轨道：根据画布高度和字号计算 8–12 条轨道；每条记录最后一条弹幕的结束时间/右边界，避免重叠。
- 速度：默认 8 秒横穿；根据弹幕长度和速度计算；可设置“弹幕速度”。
- 样式：颜色、字号、透明度、描边；顶部/底部固定 5 秒。
- 性能：
  - 只保留当前时间前后 10 秒的弹幕；总量上限 500。
  - `CATextLayer` 预创建/复用；不要每条弹幕 new UILabel。
  - `CADisplayLink` 60fps；页面不可见/暂停时停止。
  - 暂停/seek 时清屏重建。
- 设置：开关、显示滚动/顶部/底部、透明度、字号、速度、显示区域、屏蔽词（P1）。
- 发送：输入框 + 颜色 + 模式 + 字号；`dm/post`；本地乐观插入；失败回滚。

### 9.4 字幕

- `/x/player/v2` 返回 `subtitle.subtitles[]`（语言、url）。
- 字幕 JSON 转 `SubtitleCue(start,end,text)`；按当前时间二分查找。
- 字幕层在弹幕层下方，支持开关、字号、背景描边。
- 没有字幕时隐藏入口。

### 9.5 历史与心跳

- 设置项：进入页面记录 / 开始播放记录 / 从不。
- 播放开始后每 15s 或暂停/退出时发 `heartbeat`；字段参考现有实现。
- 未登录不发送；失败静默。
- 本地记录最近观看进度，断点续播（P1）。

### 9.6 直播

- `get_info` → 房间信息；`playUrl` → HLS。
- `AVPlayer` 不 seek；`preferredForwardBufferDuration = 2`；失败重连 3 次。
- 弹幕 WebSocket：
  - `getDanmuInfo` 拿 `token` 和 `host_list`。
  - 连接后发 auth 包（`op=7`），每 30s 发 heartbeat（`op=2`）。
  - 包结构：4 字节总长、2 字节头长、2 字节协议版本、4 字节 operation、4 字节 sequence，随后 body。
  - 认证包带 `protover=2`，服务端返回 zlib 压缩（`Compression` 框架 `COMPRESSION_ZLIB`）；`protover=3` brotli 需要额外库，P0 不做。
  - 解析 JSON：`DANMU_MSG`、`SEND_GIFT`、`INTERACT_WORD`、`SUPER_CHAT_MESSAGE`；P0 只显示聊天/进场。
  - 断线指数退避；页面离开断开。
- 直播播放器与点播播放器复用控制层，但隐藏进度/倍速/清晰度（或只保留清晰度）。

### 9.7 番剧

- 详情 + 分集；`pgc/player/web/playurl` 返回 `result.durl`/`result.dash`。
- 会员/地区限制：`code` 非 0 时展示官方提示，不做绕过。
- 分集切换重新取流；记录当前集。
- 评论：`aid` → `av2bv` → 评论页。

### 9.8 性能预算

| 指标 | 目标 |
|---|---|
| 冷启动 | < 2s（iPhone 13，Wi-Fi） |
| 首页首屏 | < 1.5s 出内容（缓存命中 < 300ms） |
| 列表滚动 | 稳定 60fps，无掉帧 |
| 播放起播 | < 2s（1080P，Wi-Fi） |
| seek 响应 | < 500ms |
| 弹幕 | 60fps，500 条内不卡顿 |
| 内存 | 常态 < 250MB；播放 < 350MB |
| 崩溃率 | < 0.1% |

---

## 10. 数据、缓存与迁移

### 10.1 DTO / Domain

```text
DTO:  VideoDetailDTO, VideoPageDTO, OwnerDTO, StatDTO, ReplyDTO, MemberDTO,
      DynamicItemDTO, UserInfoDTO, RelationDTO, LiveRoomDTO, BangumiSeasonDTO
Domain: VideoDetail, VideoPart, UserSummary, Comment, DynamicItem, LiveRoom, Bangumi
```

- DTO 只负责 `Decodable`，允许字段可选/容错。
- Domain 只包含 UI 需要的字段，`Hashable`/`Identifiable`，便于 diffable。
- 映射层 `VideoMapper`、`CommentMapper` 等；不要在 VC 里拼字段。
- 多态结构（动态 modules、直播 rcmd）用 `JSONValue` + 手动映射。

### 10.2 缓存 TTL

| 数据 | TTL | 位置 |
|---|---|---|
| 首页推荐 | 30s | 内存 + 磁盘 |
| 视频详情 | 5min | 内存 |
| 播放地址 | 2min | 内存（URL 带时效） |
| 相关推荐 | 5min | 内存 |
| 评论 | 60s | 内存 |
| 用户信息 | 10min | 内存 |
| 排行榜 | 5min | 内存 |
| 动态 | 30s | 内存 |
| WBI key | 1h | 内存 |
| buvid | 永久 | Keychain/UserDefaults |
| bili_ticket | 3d | Keychain |
| 图片 | 7d | Kingfisher 磁盘 |

- 用户主动下拉刷新时跳过缓存。
- 点赞/收藏/关注成功后，局部更新对应缓存，避免整页重拉。
- 缓存 key 包含登录态 `mid`，避免多账号串数据。

### 10.3 旧数据迁移

- 新 App 用新 Bundle ID 时，系统不会共享 UserDefaults/Keychain；**默认不迁移**，用户重新扫码登录即可。
- 若后续要同 Bundle ID 替换 SwiftUI 版：
  - `LegacySettingsImporter` 读取旧 key（`SESSDATA`、`bili_jct`、`DedeUserID`、`DedeUserID__ckMd5`、`CachedBiliTicket`、播放/弹幕设置）。
  - 首次启动导入到 Keychain + SettingsStore，导入后标记 `didMigrateUIKitV1`。
  - 下载文件路径不同，旧下载记录不迁移，提示重新下载。
- 旧版搜索历史 `SearchHistory` 可迁移。

---

## 11. 实施计划

### 11.1 阶段

| 阶段 | 内容 | 人周 | 交付/验收 |
|---|---|---:|---|
| P0 基建 | 新工程、依赖、CI、设计 token、BaseVC、Router、StateView、深色骨架 | 1.5 | 空壳 App 可跑，5 Tab 可切换，深浅色正常 |
| P1 网络/账号 | BiliClient、WBI、Cookie、Keychain、二维码登录、nav、错误映射 | 1.5 | 真机登录成功，杀进程保持登录；WBI 单测通过 |
| P2 首页/搜索/排行 | 推荐流、搜索、热搜、排行榜、分页、骨架屏、下拉刷新 | 2.0 | 三页可刷可翻页，深色/空/错态完整 |
| P3 视频/播放器/弹幕 | 详情、取流、AVPlayer、控制层、手势、全屏、PiP、弹幕基础 | 3.5 | 1080P 播放、弹幕滚动、后台音频、旋转正常 |
| P4 评论/动态/用户 | 评论列表/楼中楼/发送、动态六类 Cell、用户主页三 Tab | 2.5 | 评论可发可赞，动态可浏览，用户页可分页 |
| P5 我的/设置/收藏历史 | 我的、设置、深色切换、收藏/历史/稍后再看/关注 | 1.5 | 个人中心闭环，设置项生效 |
| P6 番剧/直播/专栏/下载/私信 | PGC、直播 + 弹幕、WKWebView 专栏、后台下载、单聊 | 3.0 | P1 功能可用；直播弹幕不崩 |
| P7 测试/性能/发布 | 单测/UI 测试、Instruments、无障碍、隐私清单、TestFlight | 2.0 | 验收清单通过，TestFlight 可装 |
| **合计** | | **17.5** | |

### 11.2 里程碑

| 里程碑 | 时间（2 人并行） | 内容 |
|---|---|---|
| M0 | 第 2 周 | 工程可编译、设计系统、Mock 首页 |
| M1 | 第 4 周 | 真实首页/搜索/排行榜 + 深色模式 |
| M2 | 第 7 周 | 视频详情 + 播放器 + 弹幕 + 评论 |
| M3 | 第 9 周 | 登录 + 我的 + 动态 + 用户主页 |
| M4 | 第 11 周 | 番剧/直播/下载/私信 P1 |
| M5 | 第 12–13 周 | 测试、性能、TestFlight |

> 单人开发按 P0→P3→P4→P5 顺序，P6 可裁剪；预计 4–4.5 个月。

### 11.3 人员建议

- **Dev A（偏底层）**：网络/WBI/登录/播放器/弹幕/直播/下载。
- **Dev B（偏 UI）**：设计系统/首页/搜索/排行/动态/用户/设置。
- 共同：评论、我的、联调、测试。
- QA：1 人（可兼职），负责深色矩阵、弱网、iOS 14 真机、播放器边界。

### 11.4 分支与协作

- 主干 `main`；功能分支 `feature/uikit-home`、`feature/uikit-player`。
- 每个 PR 必须：编译通过、SwiftLint 无新增、关键逻辑有测试、截图（浅/深）附在 PR。
- `Package.resolved` 提交；依赖升级单独 PR，并跑 iOS 14 兼容验证。
- 每日构建：GitHub Actions 跑 `xcodebuild test`；每周打一次 TestFlight。

---

## 12. 质量保障

### 12.1 测试

| 层级 | 内容 | 工具 |
|---|---|---|
| 单元测试 | WBI 签名向量、BV/AV 互转、FlexibleInt 解码、Paginator、ViewModel（Mock Service） | XCTest + RxTest/RxBlocking |
| 解码测试 | 用 `JSONReturnExamples` + 真实响应脱敏样本，覆盖动态/番剧/搜索 | XCTest |
| UI 测试 | 启动、Tab 切换、登录态 Mock、首页滚动、视频详情、深色切换 | XCUITest |
| 快照（可选） | 关键页面浅/深截图对比 | `XCTAttachment` 或 pointfree SnapshotTesting |
| 手工测试 | 播放器手势、PiP、后台、直播弹幕、下载断点 | 真机 |

- 目标覆盖率：Core/Network ≥ 80%，ViewModel ≥ 60%；不追求 UI 层数字。
- 网络测试用自定义 `URLProtocol` stub，不依赖外网。
- 每个 P0 页面至少 1 个 UI 冒烟用例。

### 12.2 兼容矩阵

| 维度 | 覆盖 |
|---|---|
| 系统 | iOS 14.0、15.x、16.x、17.x、18.x、26.x |
| 设备 | iPhone SE 2/3、iPhone 11、13、15/16/17（含刘海/灵动岛） |
| 屏幕 | 4.7"、5.4"、6.1"、6.7" |
| 模式 | 浅色/深色、标准/大字号、粗体、降低动态效果 |
| 语言 | zh-Hans、zh-Hant、en、ja；伪本地化 |
| 网络 | Wi-Fi、5G、弱网、超时、飞行模式 |
| 播放 | 横竖屏、全屏、PiP、后台、来电中断、耳机拔出 |
| 账号 | 未登录、已登录、多账号、Cookie 过期、风控 |

> 本机只有 iOS 26.3 模拟器 runtime；iOS 14 必须用真机或安装旧 runtime 验证。可在 CI 用 Xcode 15/16 的 iOS 14/15 模拟器补测（如果 CI 镜像支持）。

### 12.3 性能

- Instruments：Time Profiler、Allocations、Leaks、Energy Log。
- 首页/评论列表：`UICollectionView` 复用、预取、图片降采样、文本高度缓存。
- 播放器：避免每帧创建对象；弹幕层独立，不触发整页布局。
- 启动：依赖懒加载；首屏前不做全量缓存清理/数据库迁移。
- 内存警告：清图片内存缓存、清弹幕缓存、释放非当前 Tab 的列表数据。

### 12.4 无障碍

- VoiceOver：所有可点击元素有 label/trait；卡片合并朗读。
- Dynamic Type：AX3 不截断关键内容；卡片改单列。
- 对比度：浅/深都 ≥ 4.5:1。
- Reduce Motion：关闭 shimmer、弹幕飞行动画可改为淡入。
- 键盘：全键盘导航（iPad 后续）。

### 12.5 发布与合规

- TestFlight 先发内测；P0 稳定后再考虑公开。
- App Store 风险较高（第三方 B 站客户端），建议：
  - 不使用 B 站商标/官方图标作为 App 名称/图标。
  - 明确“非官方、与哔哩哔哩无合作关系”。
  - 不提供 VIP 破解、付费内容下载、去广告。
  - 提供用户协议、隐私政策、内容举报/屏蔽。
- GPLv3：本工程是现有 GPLv3 项目的衍生重写，继续 GPLv3，保留版权头与 `LICENSE`；分发二进制时提供对应源码。
- 隐私清单：`PrivacyInfo.xcprivacy` + App Store 隐私问卷。
- 不收集无关个人数据；日志脱敏。

---

## 13. 风险与对策

| 风险 | 影响 | 对策 |
|---|---|---|
| B 站接口/WBI 变更 | 首页/搜索/用户页不可用 | 接口集中 + 单测 + 监控；`-352` 自动刷新 key；保留旧版 fallback |
| 风控 `-412`/`-799` | 请求被拒、账号受限 | 合理 UA/Referer/Cookie、限流、退避、不并发轰炸；必要时引导网页登录 |
| 登录验证码/短信 | 登录失败 | 二维码为主；WKWebView 兜底；短信 P1 |
| 大会员/DRM | 无法播放/下载 | 只播账号有权内容；明确提示；不做绕过 |
| AV1/HEVC 兼容 | 部分设备黑屏 | 优先 H.264；按设备能力选流；失败回退 durl |
| 弹幕性能 | 掉帧/发热 | 限 500 条、CATextLayer、前后 10s 窗口、暂停停止 |
| 直播弹幕协议 | 解析失败 | 先 protover=2 zlib；brotli 放 P2；断线重连 |
| 下载 DASH 合并 | 音画不同步/失败 | P0 只做 durl MP4；P1 用 AVMutableComposition 并测多编码 |
| KafkaRefresh 仅 CocoaPods | 包管理复杂 | 只接一个 pod；封装协议隔离；备选 vendoring |
| 依赖升级抬最低系统 | 编译失败 | 精确锁版本 + `Package.resolved` + CI |
| iOS 14 兼容 | API 不可用/布局异常 | `#available` 封装 + 真机矩阵；不引入 iOS 15+ 主路径 |
| 范围蔓延 | 延期 | P0/P1/P2 明确；变更走评审；P1 可裁剪 |
| App Store 审核 | 无法上架 | TestFlight/自签优先；合规文案与内容治理 |
| GPL 合规 | 法律风险 | 继续 GPLv3、保留声明、分发附源码 |

---

## 14. 已确认事项

| # | 决策 |
|---|---|
| 1 | 下拉刷新使用 **KafkaRefresh**（用户确认 KakaRefresh 即 KafkaRefresh）。 |
| 2 | **独立 App**，新 Bundle ID，与现有 SwiftUI 工程并存。 |
| 3 | **先做 P0**，P1/P2 后续迭代。 |
| 4 | 名称 **滴滴哒哒**，Bundle ID **`com.kian.dididada`**。 |
| 5 | **仅 iPhone**，不做 iPad/watchOS。 |
| 6 | 风格不追求复刻，**代码轻量高效**优先。 |
| 7 | 去掉 Darock 专属能力（公告、版本更新、Darock 推荐、皮肤商店等）。 |
| 8 | **GPLv3 开源**。 |

剩余可后续决定：App 图标/视觉细化、P1 优先级（番剧/直播/下载/私信）、是否迁 SPM、是否加 iPad。

---

## 14.1 P0 实施进度（2026-12-11）

已落地并通过模拟器验证：

| 模块 | 状态 |
|---|---|
| 独立工程 DidiDada + CocoaPods（Alamofire/Rx/Kingfisher/SnapKit/SwifterSwift/KafkaRefresh） | ✅ 编译、启动 |
| 5 Tab 壳 + 深色模式三态 + 设置 | ✅ |
| 首页推荐（真实接口、分页、KafkaRefresh 下拉） | ✅ |
| 搜索（热搜、历史、视频/用户、分页） | ✅ |
| 排行榜（19 入口 + 榜单） | ✅ |
| 视频详情 + AVPlayer（Referer、后台音频、系统全屏） | ✅ |
| 评论（主楼、置顶、分页） | ✅ |
| 用户主页（card 接口、关注/粉丝/签名） | ✅ |
| 二维码登录（Keychain 持久化） | ✅ |
| 动态（未登录提示；登录后接口） | ✅ 代码就绪 |
| 用户投稿列表 | ✅ 已对齐空间接口参数/UA/Referer/buvid_fp，待登录态实测 |
| P1 首批：收藏夹、历史、稍后再看、关注/粉丝、收藏到收藏夹 | ✅ 已实现 |
| P1 第二批：番剧、专栏、私信 | ✅ 已实现，待登录态 UI 验证 |
| P1 收尾：用户私信入口、真实粉丝数、稍后再看动作 | ✅ 已实现 |
| 直播、下载 | 按需求跳过 |
| P2：视频弹幕、双击快进/快退、合集、评论发送 | ✅ 已实现 |
| P2：消息通知、动态发布 | 按需求跳过 |
| 直播、下载 | 按需求跳过 |

工程入口：`DidiDada/README.md`。

---

## 15. 附录

### A. Podfile（P0 实际使用）

```ruby
platform :ios, '14.0'
use_frameworks! :linkage => :static

target 'DidiDada' do
  pod 'Alamofire', '5.11.1'
  pod 'RxSwift', '6.9.0'
  pod 'RxCocoa', '6.9.0'
  pod 'RxAlamofire', '6.1.1'
  pod 'Kingfisher', '8.12.0'
  pod 'SnapKit', '5.7.1'
  pod 'SwifterSwift', '7.0.0'
  pod 'KafkaRefresh', '1.7.0'
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '14.0'
    end
  end
end
```

### B. 若迁 SPM（精确版本参考）

```text
Alamofire                 5.11.1
RxSwift                   6.9.1
RxCocoa                   6.9.1
RxAlamofire               6.1.2
RxGesture                 4.0.4
RxKeyboard                2.0.1
Kingfisher                8.12.0
SnapKit                   5.7.1
SwifterSwift              7.0.0
```

> 在 Xcode 里选 “Exact Version”，不要用 “Up to Next Major”。  
> 若 SPM 解析出更高版本，检查 `Package.resolved` 并回退。

### C. BiliEndpoint 示例

```swift
enum BiliEndpoint {
    case nav
    case recommend(cursor: RecommendCursor)
    case videoDetail(bvid: String)
    case playURL(bvid: String, cid: Int64, qn: Int)
    case comments(oid: String, type: Int, page: Int, sort: Int)

    var path: String {
        switch self {
        case .nav: return "/x/web-interface/nav"
        case .recommend: return "/x/web-interface/wbi/index/top/feed/rcmd"
        case .videoDetail: return "/x/web-interface/view"
        case .playURL: return "/x/player/playurl"
        case .comments: return "/x/v2/reply"
        }
    }

    var requiresWBI: Bool {
        switch self {
        case .recommend: return true
        default: return false
        }
    }

    var requiresAuth: Bool {
        switch self {
        case .nav, .comments, .playURL: return true
        default: return false
        }
    }
}
```

### D. 目录命名速查

| 层 | 后缀 | 示例 |
|---|---|---|
| ViewController | `ViewController` | `HomeViewController` |
| ViewModel | `ViewModel` | `HomeViewModel` |
| Cell | `Cell` | `VideoCardCell` |
| Service | `Service` | `HomeService` |
| Mapper | `Mapper` | `VideoMapper` |
| Coordinator | `Coordinator` | `AppCoordinator` |
| Route | `Route` | `Route.video(...)` |

### E. 建议的 P0 文件顺序

1. `AppDelegate` / `SceneDelegate` / `AppEnvironment`
2. `BiliColor` / `BiliFont` / `ThemeManager` / `BaseViewController`
3. `MainTabBarController` + 5 个空 VC
4. `BiliClient` + `BiliEndpoint` + `BiliResponse` + `BiliError`
5. `WBISigner` + `WBIKeyStore` + `CookieStore`
6. `HomeViewController` + `HomeViewModel` + `HomeService` + `VideoCardCell`
7. `LoginViewController` + `LoginService`
8. `VideoDetailViewController` + `PlayerViewController` + `DanmakuView`
9. `CommentsViewController`
10. `SearchViewController` / `RankingsViewController` / `DynamicViewController` / `ProfileViewController` / `UserViewController`
11. `SettingsViewController`
12. 测试、深色走查、TestFlight

---

## 16. 参考

- 现有工程：`MeowBili/Backend/BiliAPI.swift`、`MeowBili/Extension/CodeExt.swift`（WBI/BV/AV）、`MeowBili/InMain/*`、`MeowBili/Video/*`。
- 现有本地化：`Localizable.xcstrings`（634 key，zh-Hans/zh-Hant/en/ja）。
- 接口样例：`JSONReturnExamples/`。
- KafkaRefresh：<https://github.com/BeatsKitano/KafkaRefresh>
- Kingfisher：<https://github.com/onevcat/Kingfisher>
- Alamofire：<https://github.com/Alamofire/Alamofire>
- RxSwift：<https://github.com/ReactiveX/RxSwift>
- SnapKit：<https://github.com/SnapKit/SnapKit>
- SwifterSwift：<https://github.com/SwifterSwift/SwifterSwift>
- RxAlamofire：<https://github.com/RxSwiftCommunity/RxAlamofire>
- RxGesture：<https://github.com/RxSwiftCommunity/RxGesture>
- RxKeyboard：<https://github.com/RxSwiftCommunity/RxKeyboard>
- B 站 API 社区文档：<https://github.com/SocialSisterYi/bilibili-API-collect>
