# tools/verify_protocol.py

不依赖 Xcode 的协议自检：用 Python 复刻 iOS 端的两个请求（`c/f/frs/page`、
`c/f/pb/page`），字段号、公共参数、隐私编码、multipart 边界、请求头都与
`Sources/Core/Network` 和 `Sources/API` 一致。

```bash
python3 tools/verify_protocol.py
```

正常输出形如：

```
frs ok: threads 12 tid 11241864308 title 我问一个事 forum 孙笑川 21841105
pb ok: posts 4 thread 1
  first floor text: 女生来姨妈应该怎么办？
```

改动 Swift 端的请求字段后，先跑它确认贴吧还认这套参数，再去 Xcode 里编。
