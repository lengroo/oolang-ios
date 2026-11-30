# Oolong iOS（乌龙 iOS 移植）

把 [HuanCheng65/Oolong](https://github.com/HuanCheng65/Oolong)（Android 第三方贴吧客户端，Kotlin +
Compose）搬到 iOS：**同一套贴吧 HTTP／protobuf 协议**、同样的签名与隐私编码、同一批接口，
界面用 SwiftUI 重写。登录与上游一致（Baidu passport 网页登录 + cookie 回传），其余功能全量移植。

## 已完成

| 能力 | 说明 |
|---|---|
| 登录 | wappass 网页登录，监听跳转 `tieba.baidu.com/index/tbwise/` 取 BDUSS/STOKEN/BAIDUID → `c/s/login` → `c/s/sync` |
| 多账号 | 账号列表、切换、退出 |
| 逛吧 | 吧名搜索、最近逛过、帖子列表（回复时间/发帖时间/热度）、分页 |
| 帖子页 | 正序/倒序/热门、只看楼主、楼中楼展开、点赞、收藏、举报、删帖、跳到指定页、关注本吧、长按复制楼层 |
| 回复 | 回复楼层、楼中楼、表情面板（上游同样只支持回复，没有发主题的接口） |
| 发现 | 推荐流、关注流、热帖榜、话题榜 |
| 搜索 | 联想词 + 最近搜过（可删可清空）+ 帖子/吧/用户三段原生结果（mo/q/search/* JSON，可翻页、可直接进帖子），以及吧内搜索 |
| 消息 | 回复我的、@我的、赞我的，未读角标 |
| 我的 | 资料、关注吧（含一键签到）、收藏、黑名单接口 |
| 一键签到 | 先查 getforumlist 的等级门槛与名额，过滤已签，符合的批量 msign、其余逐个 sign（对齐上游 OKSigner） |
| 个人主页 | 资料、主题/回复列表、关注/取关、屏蔽/解除屏蔽 |
| 逛吧首页 | 关注吧横向卡片、一键签到、全部关注入口、最近逛过 |
| 图片 | 双指/双击缩放、长图整图滚动、左右翻页、存相册、分享、NSCache 缓存 |
| 视频 | AVPlayer 播放、进度拖动、画中画、保存到相册、封面卡片与时长角标 |
| 设置 | 16 项（浏览/图片视频/外观/签到/存储/关于），键名对齐上游 SettingKeys.kt |
| 吧务 | 删主题、删楼层（bawu/delthread、bawu/delpost） |
| 缓存 | SQLite 帖子列表与楼层，6 小时过期，设置页可清；下拉刷新绕过缓存 |
| 后台签到 | BGTaskScheduler，标识 oolong.client.sign，分批 msign |
| 深链 | oolong:// 与 tieba://，以及 https://tieba.baidu.com/p/<tid>、/f?kw=<吧名> |

协议自检（不依赖 Xcode，直连服务器）：

```
$ python3 tools/verify_protocol.py
  c/f/frs/page             error_code=0        150225B  吧页面 thread_list
  c/f/pb/page              error_code=0         58817B  帖子页 post_list
  c/f/forum/getforumdetail error_code=0          5913B  吧信息 RecommendForumInfo
  c/f/excellent/personalized error_code=0       236050B  推荐流 thread_list
  c/f/forum/hotThreadList  error_code=0         10397B  热帖榜
  c/f/recommend/topicList  error_code=0         10081B  话题榜
  c/s/searchSug            error_code=0          1427B  联想词
  c/u/user/profile         error_code=0          5069B  个人主页
  c/u/feed/userpost        error_code=0         25179B  用户主题
```

工作流分两个 job：`build-unsigned-ipa` 必定产出未签名 ipa 并保留构建日志；
`sign-ipa` 只在手动触发、且仓库配了 `P12_BASE64` / `P12_PASSWORD` / `PROVISION_BASE64`
三个 secret 时才跑，用 `scripts/sign_ipa.sh`（zsign）签出可装包。没有证书的仓库照常拿到未签名包，不会失败。

```bash
# 配好 secret 后手动跑一次
gh workflow run ios.yml
gh run watch
gh run download --name Oolong-signed-ipa
```

## 目录

```
Sources/
├── Core/Protobuf/     手写 protobuf 读写（ProtoReader / ProtoWriter）
├── Core/Network/      设备身份、公共参数、签名、隐私编码、multipart、HTTP 客户端、网页登录
├── Models/            模型与响应解码
├── API/               OolongAPI（吧页/帖子页/发帖/上传）、FormAPI、ProtobufAPI、AccountAPI
├── UI/                逛吧、帖子、回复、发现、搜索、消息、我的、个人主页、网页登录
└── App/               入口与五个 tab
Resources/             Info.plist、Assets（1024 图标）
tools/verify_protocol.py  免 Xcode 的协议自检
MIGRATION.md           逐项对照上游的迁移清单
PORTING.md             协议移植细节
```

## 出 ipa

iPhone 的包只能在 macOS 上用 Xcode 编（本机是 proot Linux）。

1. **GitHub Actions**：推仓库，`.github/workflows/ios.yml` 在 macos-15（Xcode 16）上
   `xcodegen` + `xcodebuild archive`（`CODE_SIGNING_ALLOWED=NO`），产出未签名
   `Oolong-unsigned.ipa` artifact。

   `sign-ipa` 这个 job 只在你手动触发（`workflow_dispatch`）时进入；进入后先跑一步
   `Check signing secrets` 看仓库里有没有 `P12_BASE64`，没有就把它后面所有步骤跳过。
   这样少证书时不会把工作流写成失败，但也不会产出 `Oolong-signed-ipa` —— 日志里那一步
   显示 `has_cert=false` 就是没配证书。
2. **自己的 Mac**：`brew install xcodegen && ./scripts/build_ipa.sh`。

手机上重签：

```bash
./scripts/sign_ipa.sh Oolong-unsigned.ipa cert.p12 证书密码 app.mobileprovision
```

装法见 `/root/workspace/ipa-sign/README.md`（TrollStore 或证书 + OTA）。

## 用 Xcode 打开

```bash
xcodegen generate && open Oolong.xcodeproj
```

Bundle id 默认 `oolong.client`，签名时换成证书允许的 id。
