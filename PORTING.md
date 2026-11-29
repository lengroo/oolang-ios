# 移植说明：Oolong（Android/Kotlin）→ iOS（SwiftUI）

## 一、这版做到哪

| 能力 | Android（Oolong 原版） | iOS（本工程） | 状态 |
|---|---|---|---|
| 客户端身份（cuid / c3_aid / 隐私编码 / UA / 屏幕参数） | `core/network/identity` | `Sources/Core/Network/DeviceIdentity.swift` | 移植完成 |
| 公共参数与请求头（三套 stack） | `CommonParams.kt` | `CommonParams.swift` | 移植完成 |
| 表单签名 sign / sig | `form/FormSignature.kt` | `FormSignature`（CryptoKit MD5） | 移植完成 |
| protobuf 编解码 | Wire + 206 个 .proto | 手写 `ProtoReader`/`ProtoWriter` | 按用到的消息移植 |
| 吧页面 `c/f/frs/page` | `ForumRemoteDataSource.page` | `OolongAPI.forumPage` | 实测通过 |
| 帖子页 `c/f/pb/page` | `ThreadRemoteDataSource.page` | `OolongAPI.threadPage` | 实测通过 |
| 楼中楼 `c/f/pb/floor` | `ThreadRemoteDataSource.floor` | `OolongAPI.floorPage` | 已移植（未单独实测） |
| 回复 `c/c/post/add` | `PostRemoteDataSource.addPost` | `OolongAPI.addPost` | 已移植（需登录态才可测） |
| 账号信息 `c/u/user/getuserinfo` | `AccountRemoteDataSource` | `OolongAPI.userInfo` | 已移植 |
| 登录 | `c/s/login`（账号密码 + 图形验证） | 粘贴 BDUSS / STOKEN | 改为凭据导入 |
| 界面 | Compose + Material 3 + Haze | SwiftUI：逛吧 / 帖子列表 / 帖子详情 / 回复 / 我的 | 核心链路 |

### 还没搬的部分（原版有）

Room 本地库与迁移、WorkManager 后台任务、消息中心（`c/s/msg`）、签到（`c/c/forum/sign`、`msign`）、
点赞/收藏（`opAgree`、`addstore`）、关注吧列表（`getforumlist`）、搜索（`mo/q/search/*`）、
图片上传（`c/s/uploadPicture`）、视频播放、吧务管理、多账号切换、个性化首页（feed 布局
`page_data`，字段 126）、Lottie/模糊/动态取色等视觉细节。

## 二、协议移植的关键点

### 1. 三套 stack，各自的头和参数

- `CLASSIC`（`NetWork`）：表单接口，cookie 只有 `ka=open;BAIDUID=…`
- `MESSAGE_TASK`（`TbHttpMessageTask`）：protobuf 接口，带 `x_bd_data_type: protobuf`、
  `client_user_token`、加密后的 `DNARBBT`/`BAIDUCUID` cookie
- `WEB_VIEW`：站内网页，只带 UA 和会话 cookie

三者都在 `TiebaProfile` + `CommonParams.headers(_:)` 里。

### 2. 每次请求都会变的头

`client_logid` 是「进程内第 N 个请求」：第一个是启动时刻的毫秒时间戳，之后 +1；
`X-Bd-Traceid` 是随机 UUID 去掉横线。实现见 `TiebaClient.nextLogId()` / `traceId()`。

### 3. 隐私编码（`need_decrypt=1`）

设备字段（机型、品牌、系统版本、androidId、imei、cuid）都要过 `PrivacyEncoding`：
32 位小端字 XOR 固定 key 后循环右移 3 位，再按 6 bit 查表输出，末尾补一个表示余数的字母。
这份实现逐行对照 `PrivacyEncoding.kt`，Python 版本在 `tools/verify_protocol.py`，两边一致。

### 4. 表单签名

`sign` = 所有参数按名排序拼成 `k=v` 后接 `tiebaclient!!!` 的 MD5（大写）；
`sig` = 同样字符串前加 `xYQnTnvXWuWqZxyc` 的 MD5（小写）。写操作要 `tbs`。

### 5. protobuf 请求的包体

不是裸 protobuf：是 multipart，表单字段在前，消息作为名为 `data` 的文件字段，
边界固定 `--------7da3d81520810*`，各段不带 Content-Length。
`c/c/post/add` 额外把这些表单字段按 `sign` 签一遍塞进同一个 multipart。

### 6. 列表为什么是 thread_list 而不是 feed

原版请求 `is_newfrs=1` 时，贴吧改回新 feed 结构（`page_data`，字段 126），解析要整套
`Feed/FeedLayout.proto`。iOS 这版发 `is_newfrs=0`，直接拿传统 `thread_list`（字段 7），
12 条线程一次到位，解析量小一个数量级。

## 三、实测证据（2026-11-29，本机 proot Linux）

`tools/verify_protocol.py` 用与 Swift 完全相同的字段号与参数直连 `tiebac.baidu.com`：

```
frs ok: threads 12 tid 11241864308 title 我问一个事 forum 孙笑川 21841105
pb ok: posts 4 thread 1
  first floor text: 女生来姨妈应该怎么办？
```

即：`c/f/frs/page` 与 `c/f/pb/page` 都 HTTP 200、`error.error_code = 0`、数据可解析。

## 四、怎么出 ipa

1. 推成 GitHub 仓库 → Actions 的 `macos-14` 跑 `.github/workflows/ios.yml`，
   产出未签名 `Oolong-unsigned.ipa`（artifact）。
2. 或有 Mac：`brew install xcodegen && ./scripts/build_ipa.sh`。
3. 手机上重签：`./scripts/sign_ipa.sh Oolong-unsigned.ipa cert.p12 密码 app.mobileprovision`，
   然后 TrollStore / 证书 OTA 安装（见 `/root/workspace/ipa-sign/README.md`）。

## 五、继续搬的顺序建议

1. `getforumlist` + 关注吧首页（表单接口，返回 JSON，最容易接）
2. 签到 `c/c/forum/sign` + `msign`（表单 + sign）
3. 点赞 `c/c/agree/opAgree`、收藏 `c/c/thread/addstore`
4. 消息中心 `c/u/feed/replyme`、`atme`（protobuf，照 `MessageService` 抄）
5. 图片上传 `c/s/uploadPicture`（multipart，图片压缩用 ImageIO）
6. 本地缓存：SQLite（`GRDB` 或 `SQLite3`）替代 Room
