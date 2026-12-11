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
- 用户主页（用户卡片、关注、粉丝、签名）
- 登录（B 站二维码扫码登录，Keychain 持久化 Cookie）
- 设置（外观三态、清缓存、关于、GPLv3 声明）

已知限制：

- 用户主页“投稿”列表仍受 B 站空间接口风控影响，部分账号可能为空；后续换用带 `buvid_fp` 的签名方案或登录后重试。
- 动态流需要登录后才有内容。
- 收藏夹、历史、稍后再看、番剧、直播、下载、私信为 P1，目前是入口占位。
- 弹幕渲染、自定义播放器手势暂未接入，当前使用系统 `AVPlayerViewController`。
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
