#!/usr/bin/env python3
"""不依赖 Xcode 的协议自检：用与 Swift 端完全相同的字段号、公共参数、隐私编码、
multipart 边界和请求头，直连 tiebac.baidu.com 打一遍主要接口。

    python3 tools/verify_protocol.py

改动 Swift 端字段号后先跑它，确认服务器还认这套参数，再去 Xcode 里编。
"""
import ssl
import struct
import time
import random
import urllib.request

ALPHA = "qogjOuCRNkfil5p4SQ3LAmxGKZTdesvB6z_YPahMI9t80rJyHW1DEwFbc7nUVX2-"
KEY = 0x2D382324
BOUNDARY = "--------7da3d81520810*"
VERSION = "22.10.1.0"
CHANNEL = "1020031h"


def rotate_right(value, n):
    return ((value >> n) | (value << (32 - n))) & 0xFFFFFFFF


def privacy_encode(value):
    """PrivacyEncoding.encode: 32 位小端字 XOR + 循环右移 3，再 6 bit 查表。"""
    if not value.strip():
        return ""
    data = value.encode()
    length = len(data)
    words = [0] * ((length + 3) // 4)
    for i, byte in enumerate(data):
        words[i // 4] |= byte << (8 * (i % 4))
    for i in range(length // 4):
        words[i] = KEY ^ rotate_right(words[i], 3)
    if length % 4:
        words[length // 4] ^= KEY

    def byte_at(i):
        return (words[i // 4] >> (8 * (i % 4))) & 0xFF if i < length else 0

    out = []
    i = 0
    while i < length:
        b0, b1, b2 = byte_at(i), byte_at(i + 1), byte_at(i + 2)
        out.append(ALPHA[b0 & 0x3F])
        out.append(ALPHA[b1 & 0x3F])
        out.append(ALPHA[b2 & 0x3F])
        out.append(ALPHA[((b1 >> 6) << 2) | ((b0 >> 6) << 4) | (b2 >> 6)])
        i += 3
    out.append(chr(65 + length % 3))
    return "".join(out)


def varint(value):
    value &= (1 << 64) - 1
    out = bytearray()
    while True:
        byte = value & 0x7F
        value >>= 7
        out.append(byte | 0x80 if value else byte)
        if not value:
            return bytes(out)


def tag(field, wire):
    return varint((field << 3) | wire)


def f_varint(field, value):
    return tag(field, 0) + varint(value)


def f_string(field, value):
    data = value.encode() if isinstance(value, str) else value
    return tag(field, 2) + varint(len(data)) + data


def f_double(field, value):
    return tag(field, 1) + struct.pack("<d", value)


def parse(message):
    i = 0
    out = []
    while i < len(message):
        result = 0
        shift = 0
        while True:
            byte = message[i]
            i += 1
            result |= (byte & 0x7F) << shift
            if not byte & 0x80:
                break
            shift += 7
        field, wire = result >> 3, result & 7
        if wire == 0:
            value = 0
            shift = 0
            while True:
                byte = message[i]
                i += 1
                value |= (byte & 0x7F) << shift
                if not byte & 0x80:
                    break
                shift += 7
            out.append((field, wire, value))
        elif wire == 2:
            length = 0
            shift = 0
            while True:
                byte = message[i]
                i += 1
                length |= (byte & 0x7F) << shift
                if not byte & 0x80:
                    break
                shift += 7
            out.append((field, wire, message[i:i + length]))
            i += length
        elif wire == 5:
            i += 4
            out.append((field, wire, None))
        elif wire == 1:
            i += 8
            out.append((field, wire, None))
        else:
            break
    return out


class Client:
    def __init__(self):
        self.now = int(time.time() * 1000)
        self.cuid = "".join(random.choice("0123456789abcdef") for _ in range(32))
        self.cuid += "|V" + "".join(random.choice("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567") for _ in range(8))
        self.c3 = "A00-" + "".join(random.choice("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567") for _ in range(32))
        self.c3 += "-" + "".join(random.choice("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567") for _ in range(8))
        self.android_id = "".join(random.choice("0123456789abcdef") for _ in range(16))
        self.ua = ("Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X) AppleWebKit/605.1.15 "
                   "(KHTML, like Gecko) Mobile/15E148 tieba/" + VERSION)
        self.event_day = time.strftime("%Y") + str(int(time.strftime("%m"))) + str(int(time.strftime("%d")))
        self.context = ssl.create_default_context()
        self.context.check_hostname = False
        self.context.verify_mode = ssl.CERT_NONE

    def common(self):
        now = self.now
        return b"".join([
            f_varint(1, 2), f_string(2, VERSION), f_varint(8, now), f_varint(49, now),
            f_string(90, ""), f_string(29, ""), f_string(35, self.c3), f_string(66, ""),
            f_varint(55, 1), f_string(7, self.cuid), f_string(32, self.cuid), f_string(33, ""),
            f_string(70, "0.95"), f_string(68, privacy_encode(self.android_id)), f_string(74, ""),
            f_string(76, privacy_encode("Apple")), f_string(53, self.event_day), f_string(61, ""),
            f_varint(50, now), f_varint(51, now), f_string(43, "4220001"), f_string(6, CHANNEL),
            f_string(64, privacy_encode("000000000000000")), f_varint(41, 0),
            f_string(73, privacy_encode("iPhone")), f_string(28, "3.0.0"), f_string(44, "2035000"),
            f_varint(82, 1), f_varint(81, 1), f_varint(12, 1), f_string(75, privacy_encode("17.2")),
            f_string(88, "hybrid-main-pb_1.0.386.1"), f_varint(63, 1), f_string(24, "1.0.3"),
            f_varint(40, 0), f_double(39, 3.0), f_varint(38, 2556), f_varint(37, 1179),
            f_string(42, "3.36.0"), f_string(56, ""), f_varint(57, 1), f_string(87, "jepgwebp"),
            f_string(62, self.ua),
        ])

    def app_pos(self):
        return (f_string(1, "02:00:00:00:00:00") + f_varint(2, 1) + f_string(3, "BD09LL")
                + f_varint(6, 0) + f_string(7, ""))

    def transmit(self):
        return f_varint(6, 0) + f_string(4, "") + f_string(15, "Asia/Shanghai") + f_string(3, "")

    def headers(self):
        return {
            "Cookie": ("DNARBBT=" + privacy_encode("iPhone") + ";CUID=" + self.cuid
                       + ";ka=open;BAIDUCUID=" + privacy_encode(self.cuid) + ";need_cookie_decrypt=1;"),
            "cuid": self.cuid,
            "c3_aid": self.c3,
            "User-Agent": self.ua,
            "Connection": "Keep-Alive",
            "cuid_gid": "",
            "Charset": "UTF-8",
            "cuid_galaxy2": self.cuid,
            "Accept-Encoding": "identity",
            "x_bd_data_type": "protobuf",
            "client_logid": str(self.now),
            "X-Bd-Traceid": "%032x" % random.getrandbits(128),
            "Content-Type": "multipart/form-data; boundary=" + BOUNDARY,
        }

    def post(self, path, message):
        body = (("--" + BOUNDARY + "\r\n"
                 'Content-Disposition: form-data; name="data"; filename="file"' + "\r\n\r\n").encode()
                + message + b"\r\n" + ("--" + BOUNDARY + "--\r\n").encode())
        request = urllib.request.Request("https://tiebac.baidu.com/" + path, data=body,
                                         headers=self.headers(), method="POST")
        with urllib.request.urlopen(request, timeout=25, context=self.context) as response:
            return response.read()

    def check(self, name, path, message, note):
        try:
            raw = self.post(path, message)
        except Exception as error:  # noqa: BLE001 - the point is to report it
            print(f"  {name:24} HTTP FAIL  {type(error).__name__}")
            return
        top = parse(raw)
        code, text = 0, ""
        for field, _, value in top:
            if field == 1:
                for inner_field, _, inner in parse(value):
                    if inner_field == 1:
                        code = inner
                    if inner_field == 2:
                        text = inner.decode("utf-8", "ignore")
        print(f"  {name:24} error_code={code:<8} {len(raw):>6}B  {note}"
              + (f"  ({text})" if code else ""))


def main():
    client = Client()
    common = client.common()

    print("Oolong iOS 协议自检 → tiebac.baidu.com\n")

    # 吧页面
    forum_data = b"".join([
        f_string(1, "孙笑川"), f_varint(2, 90), f_varint(3, 30), f_varint(8, 1),
        f_varint(11, 1179), f_varint(12, 2556), f_double(13, 3.0), f_varint(14, 2), f_varint(15, 1),
        f_string(16, "recom_flist"), f_varint(17, 0), f_varint(18, 0), f_varint(19, 0),
        f_varint(23, 0), f_varint(27, 0), f_string(39, common), f_string(40, ""), f_varint(44, 0),
        f_string(45, ""), f_varint(47, 0), f_varint(48, 0), f_varint(49, 1),
        f_string(50, client.app_pos()), f_string(51, f_varint(1, 0) + f_varint(2, 1) + f_string(3, "")),
        f_string(52, "2"), f_string(53, "-2"), f_varint(55, 0), f_varint(56, 3), f_varint(58, 0),
        f_varint(59, 1), f_string(60, ""), f_string(61, ""),
        f_string(62, '{"pre_ad_thread_count":0,"iadex":"","req_type":0,"floor_info":"","nad_core_version":"6.54.5"}'),
        f_varint(63, 0), f_string(64, client.transmit()), f_string(65, ""), f_varint(66, 0),
        f_string(67, "6051009916-1474920995"), f_double(68, 0.0), f_varint(69, 1), f_varint(70, 0),
        f_string(72, ""), f_varint(73, 0), f_string(74, ""), f_string(75, ""), f_string(76, "%7B%7D"),
        f_string(78, ""), f_varint(80, 0), f_string(82, ""), f_varint(84, 0), f_string(86, ""),
        f_varint(87, 0), f_varint(88, 0), f_varint(89, 0), f_varint(90, 0), f_varint(91, 0),
        f_varint(92, 1),
    ])
    client.check("c/f/frs/page", "c/f/frs/page?cmd=301001&format=protobuf",
                 f_string(1, forum_data), "吧页面 thread_list")

    # 帖子页
    thread_data = b"".join([
        f_varint(1, 0), f_varint(2, 0), f_varint(3, 0), f_varint(4, 11241864308), f_varint(5, 0),
        f_varint(6, 0), f_varint(7, 0), f_varint(8, 1), f_varint(9, 4), f_varint(10, 0),
        f_varint(13, 15), f_varint(14, 1179), f_varint(15, 2556), f_double(16, 3.0), f_varint(17, 2),
        f_varint(18, 1), f_varint(20, 0), f_varint(21, 0), f_varint(23, 0), f_string(25, common),
        f_varint(33, 0), f_varint(34, 0), f_varint(35, 0), f_string(50, ""), f_string(51, ""),
        f_string(52, "10"), f_string(53, client.app_pos()), f_varint(54, 0), f_varint(56, 21841105),
        f_varint(57, 0), f_string(58, f_varint(1, 0) + f_varint(2, 1) + f_varint(4, 1)),
        f_varint(65, 0), f_varint(71, 0), f_varint(73, 0), f_varint(74, 1), f_varint(75, 2),
        f_varint(76, 0), f_varint(78, 0), f_varint(80, 0), f_varint(81, 0), f_varint(82, 0),
    ])
    client.check("c/f/pb/page", "c/f/pb/page?cmd=302001&format=protobuf",
                 f_string(1, thread_data), "帖子页 post_list")

    # 吧详情（forum_id 1、common 2，与多数消息相反）
    client.check("c/f/forum/getforumdetail", "c/f/forum/getforumdetail?cmd=303021&format=protobuf",
                 f_string(1, f_varint(1, 21841105) + f_string(2, common)), "吧信息 RecommendForumInfo")

    # 推荐流
    personalized = b"".join([
        f_string(1, common), f_varint(2, 0), f_varint(3, 0), f_varint(4, 1), f_varint(5, 0),
        f_varint(6, 1), f_varint(7, 0), f_varint(8, 1179), f_varint(9, 2556), f_double(10, 3.0),
        f_varint(11, 2), f_varint(22, 0), f_varint(23, 1), f_varint(26, 0), f_varint(27, 0),
        f_varint(28, 1), f_string(29, ""), f_string(30, ""), f_string(36, client.app_pos()),
        f_string(37, '{"pre_ad_thread_count":0,"iadex":"","req_type":0,"floor_info":"","nad_core_version":"6.54.5"}'),
        f_string(38, client.transmit()), f_varint(40, 1), f_varint(44, 0), f_string(45, ""),
        f_varint(46, 1),
    ])
    client.check("c/f/excellent/personalized",
                 "c/f/excellent/personalized?cmd=309264&format=protobuf",
                 f_string(1, personalized), "推荐流 thread_list")

    # 热帖榜 / 话题榜
    client.check("c/f/forum/hotThreadList", "c/f/forum/hotThreadList?cmd=309661&format=protobuf",
                 f_string(1, f_string(1, common) + f_string(2, "1") + f_string(3, "all")), "热帖榜")
    client.check("c/f/recommend/topicList", "c/f/recommend/topicList?cmd=309289&format=protobuf",
                 f_string(1, f_string(1, common) + f_string(2, "newbang") + f_string(3, "all")
                          + f_string(4, "0") + f_varint(5, 0)), "话题榜")

    # 搜索联想
    client.check("c/s/searchSug", "c/s/searchSug?cmd=309438&format=protobuf",
                 f_string(1, f_string(1, common) + f_string(2, "原神") + f_string(3, "0")), "联想词")

    # 个人主页 / 发帖（friend_uid 是必需的）
    profile = (f_varint(3, 6995473927) + f_varint(1, 0) + f_varint(2, 1) + f_varint(4, 1)
               + f_string(5, "") + f_varint(6, 1) + f_varint(7, 20) + f_varint(8, 1)
               + f_string(9, common) + f_varint(10, 1179) + f_varint(11, 2556) + f_varint(12, 0)
               + f_double(13, 3.0) + f_varint(14, 1) + f_varint(15, 1) + f_string(16, ""))
    client.check("c/u/user/profile", "c/u/user/profile?cmd=303012&format=protobuf",
                 f_string(1, profile), "个人主页")

    userpost = (f_varint(1, 6995473927) + f_varint(2, 20) + f_varint(4, 1) + f_varint(5, 1)
                + f_varint(26, 1) + f_string(27, common) + f_varint(29, 1179) + f_varint(30, 2556)
                + f_double(31, 3.0) + f_varint(32, 1) + f_varint(33, 1))
    client.check("c/u/feed/userpost", "c/u/feed/userpost?cmd=303002&format=protobuf",
                 f_string(1, userpost), "用户主题")

    print("\n全部 error_code=0 即为正常；非 0 时会附上服务器给的中文原因。")


if __name__ == "__main__":
    main()
