# Oolong iOS（乌龙 iOS 移植）

把 [HuanCheng65/Oolong](https://github.com/HuanCheng65/Oolong)（Android 第三方贴吧客户端，Kotlin +
Compose）的核心能力搬到 iOS：同一套贴吧 HTTP／protobuf 协议、同样的签名参数、同一批接口，
界面用 SwiftUI 重写。

- 协议层：`Sources/Core`、`Sources/API` —— 对照 `core/network` 的 Kotlin 实现逐字段移植
- 模型层：`Sources/Models` —— 手写 protobuf 解码，不引第三方依赖
- 界面层：`Sources/UI` —— 逛吧、帖子列表、帖子详情（楼中楼展开）、回复、登录、我的

## 出 ipa

iPhone 的包只能在 macOS 上用 Xcode 编出来（本机是 proot Linux）。两条路：

1. **GitHub Actions**：把目录推成仓库，`.github/workflows/ios.yml` 在 macos-14 上跑
   `xcodegen` + `xcodebuild archive`，产出未签名 `Oolong-unsigned.ipa` 作为 artifact。
2. **自己的 Mac**：`brew install xcodegen && ./scripts/build_ipa.sh`。

拿到未签名 ipa 后在手机上重签：

```bash
./scripts/sign_ipa.sh Oolong-unsigned.ipa cert.p12 证书密码 app.mobileprovision
```

装法见 `/root/workspace/ipa-sign/README.md`（TrollStore，或证书 + OTA）。

## 用 Xcode 打开

```bash
xcodegen generate && open Oolong.xcodeproj
```

Bundle id 默认 `oolong.client`，签名时会被换成证书允许的 id。详细移植说明见
[PORTING.md](PORTING.md)。
