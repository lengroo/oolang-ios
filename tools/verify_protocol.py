
import ssl, urllib.request, time, random, struct

ALPHA = "qogjOuCRNkfil5p4SQ3LAmxGKZTdesvB6z_YPahMI9t80rJyHW1DEwFbc7nUVX2-"
KEY = 0x2d382324
def rot(v, n): return ((v >> n) | (v << (32 - n))) & 0xFFFFFFFF
def pe(value):
    if not value.strip(): return ""
    d = value.encode(); L = len(d); w = [0]*((L+3)//4)
    for i, b in enumerate(d): w[i//4] |= b << (8*(i % 4))
    for i in range(L//4): w[i] = KEY ^ rot(w[i], 3)
    if L % 4: w[L//4] ^= KEY
    bb = lambda i: (w[i//4] >> (8*(i % 4))) & 0xFF if i < L else 0
    out=[]; i=0
    while i < L:
        b0,b1,b2 = bb(i),bb(i+1),bb(i+2)
        out += [ALPHA[b0&0x3F], ALPHA[b1&0x3F], ALPHA[b2&0x3F], ALPHA[((b1>>6)<<2)|((b0>>6)<<4)|(b2>>6)]]
        i += 3
    out.append(chr(65 + L % 3))
    return "".join(out)
def varint(v):
    v &= (1<<64)-1; o=bytearray()
    while True:
        b=v&0x7F; v>>=7
        o.append(b|0x80 if v else b)
        if not v: return bytes(o)
def tag(f,w): return varint((f<<3)|w)
def sv(f,v): return tag(f,0)+varint(v)
def ss(f,v):
    b=v.encode() if isinstance(v,str) else v
    return tag(f,2)+varint(len(b))+b
def sd(f,v): return tag(f,1)+struct.pack("<d", v)
def parse(b):
    i=0; out=[]
    while i < len(b):
        r=0;s=0
        while True:
            x=b[i];i+=1;r|=(x&0x7F)<<s
            if not x&0x80: break
            s+=7
        f,w=r>>3,r&7
        if w==0:
            r2=0;s=0
            while True:
                x=b[i];i+=1;r2|=(x&0x7F)<<s
                if not x&0x80: break
                s+=7
            out.append((f,w,r2))
        elif w==2:
            n=0;s=0
            while True:
                x=b[i];i+=1;n|=(x&0x7F)<<s
                if not x&0x80: break
                s+=7
            out.append((f,w,b[i:i+n])); i+=n
        elif w==5: i+=4; out.append((f,w,None))
        elif w==1: i+=8; out.append((f,w,None))
        else: break
    return out

now=int(time.time()*1000)
cuid="".join(random.choice("0123456789abcdef") for _ in range(32))+"|V"+"".join(random.choice("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567") for _ in range(8))
c3aid="A00-"+"".join(random.choice("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567") for _ in range(32))+"-"+"".join(random.choice("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567") for _ in range(8))
aid="".join(random.choice("0123456789abcdef") for _ in range(16))
V="22.10.1.0"
UA="Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 tieba/"+V
ed=time.strftime("%Y")+str(int(time.strftime("%m")))+str(int(time.strftime("%d")))
common=b"".join([sv(1,2),ss(2,V),sv(8,now),sv(49,now),ss(90,""),ss(29,""),ss(35,c3aid),ss(66,""),sv(55,1),
 ss(7,cuid),ss(32,cuid),ss(33,""),ss(70,"0.95"),ss(68,pe(aid)),ss(74,""),ss(76,pe("Apple")),ss(53,ed),ss(61,""),
 sv(50,now),sv(51,now),ss(43,"4220001"),ss(6,"1020031h"),ss(64,pe("000000000000000")),sv(41,0),ss(73,pe("iPhone")),
 ss(28,"3.0.0"),ss(44,"2035000"),sv(82,1),sv(81,1),sv(12,1),ss(75,pe("17.2")),ss(88,"hybrid-main-pb_1.0.386.1"),
 sv(63,1),ss(24,"1.0.3"),sv(40,0),sd(39,3.0),sv(38,2556),sv(37,1179),ss(42,"3.36.0"),ss(56,""),sv(57,1),
 ss(87,"jepgwebp"),ss(62,UA)])
app_pos=ss(1,"02:00:00:00:00:00")+sv(2,1)+ss(3,"BD09LL")+sv(6,0)+ss(7,"")
BOUND="--------7da3d81520810*"
H={"Cookie":"DNARBBT="+pe("iPhone")+";CUID="+cuid+";ka=open;BAIDUCUID="+pe(cuid)+";need_cookie_decrypt=1;",
   "cuid":cuid,"c3_aid":c3aid,"User-Agent":UA,"Connection":"Keep-Alive","cuid_gid":"","Charset":"UTF-8",
   "cuid_galaxy2":cuid,"Accept-Encoding":"identity","x_bd_data_type":"protobuf","client_logid":str(now),
   "X-Bd-Traceid":"%032x"%random.getrandbits(128),"Content-Type":"multipart/form-data; boundary="+BOUND}
ctx=ssl.create_default_context(); ctx.check_hostname=False; ctx.verify_mode=ssl.CERT_NONE
def post(path, message):
    body=("--"+BOUND+"\r\n"+'Content-Disposition: form-data; name="data"; filename="file"'+"\r\n\r\n").encode()+message+b"\r\n"+("--"+BOUND+"--\r\n").encode()
    req=urllib.request.Request("https://tiebac.baidu.com/"+path, data=body, headers=H, method="POST")
    with urllib.request.urlopen(req, timeout=25, context=ctx) as r: return r.read()

# 1) frs/page
adp=sv(1,0)+sv(2,1)+ss(3,"")
tr=sv(6,0)+ss(4,"")+ss(15,"Asia/Shanghai")+ss(3,"")
ae='{"pre_ad_thread_count":0,"iadex":"","req_type":0,"floor_info":"","nad_core_version":"6.54.5"}'
d=b"".join([ss(1,"孙笑川"),sv(2,90),sv(3,30),sv(8,1),sv(11,1179),sv(12,2556),sd(13,3.0),sv(14,2),sv(15,1),
 ss(16,"recom_flist"),sv(17,0),sv(18,0),sv(19,0),sv(23,0),sv(27,0),ss(39,common),ss(40,""),sv(44,0),ss(45,""),
 sv(47,0),sv(48,0),sv(49,1),ss(50,app_pos),ss(51,adp),ss(52,"2"),ss(53,"-2"),sv(55,0),sv(56,3),sv(58,0),sv(59,1),
 ss(60,""),ss(61,""),ss(62,ae),sv(63,0),ss(64,tr),ss(65,""),sv(66,0),ss(67,"6051009916-1474920995"),sd(68,0.0),
 sv(69,1),sv(70,0),ss(72,""),sv(73,0),ss(74,""),ss(75,""),ss(76,"%7B%7D"),ss(78,""),sv(80,0),ss(82,""),
 sv(84,0),ss(86,""),sv(87,0),sv(88,0),sv(89,0),sv(90,0),sv(91,0),sv(92,1)])
raw=post("c/f/frs/page?cmd=301001&format=protobuf", ss(1,d))
top=parse(raw); data=[v for f,w,v in top if f==2][0]; inner=parse(data)
threads=[v for f,w,v in inner if f==7]
forum=[v for f,w,v in inner if f==2][0]
fid=None; fname=None
for f,w,v in parse(forum):
    if f==1: fid=v
    if f==2: fname=v.decode()
tid=None; title=None
for f,w,v in parse(threads[0]):
    if f==1: tid=v
    if f==3: title=v.decode()
print("frs ok: threads", len(threads), "tid", tid, "title", title, "forum", fname, fid)

# 2) pb/page with the Swift field set
tidc = tid & ((1<<63)-1)
d2=b"".join([sv(1,0),sv(2,0),sv(3,0),sv(4,tidc),sv(5,0),sv(6,0),sv(7,0),sv(8,1),sv(9,4),sv(10,0),sv(13,15),
 sv(14,1179),sv(15,2556),sd(16,3.0),sv(17,2),sv(18,1),sv(20,0),sv(21,0),sv(23,0),ss(25,common),sv(33,0),sv(34,0),
 sv(35,0),ss(50,""),ss(51,""),ss(52,"10"),ss(53,app_pos),sv(54,0),sv(56,fid&((1<<63)-1) if fid else 0),sv(57,0),
 ss(58,sv(1,0)+sv(2,1)+sv(4,1)),sv(65,0),sv(71,0),sv(73,0),sv(74,1),sv(75,2),sv(76,0),sv(78,0),sv(80,0),sv(81,0),sv(82,0)])
raw2=post("c/f/pb/page?cmd=302001&format=protobuf", ss(1,d2))
top2=parse(raw2)
err=[v for f,w,v in top2 if f==1]
if err: print("pb error:", parse(err[0]))
data2=[v for f,w,v in top2 if f==2]
if not data2:
    print("pb/page: no data, top fields", [(f,w) for f,w,v in top2]); raise SystemExit
inner2=parse(data2[0])
posts=[v for f,w,v in inner2 if f==6]
thread=[v for f,w,v in inner2 if f==8]
print("pb ok: posts", len(posts), "thread", len(thread))
for f,w,v in parse(posts[0]):
    if f in (1,3,4): print("  post field", f, w, v if not isinstance(v,bytes) else len(v))
for f,w,v in parse(posts[0]):
    if f==5 and isinstance(v,bytes):
        txt=[x.decode("utf-8","ignore") for ff,ww,x in parse(v) if ff==2 and isinstance(x,bytes)]
        print("  first floor text:", "".join(txt)[:40]); break

