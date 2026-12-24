import struct, wave, math, sys, zlib, tempfile, subprocess
from pathlib import Path
from math import sin, exp, pi
root=sys.argv[1]
with wave.open(root+"/beat.wav","wb") as f:
    f.setparams((1,2,48000,0,"NONE","NONE"))
    for j in range(192000):
        t=j/48000
        u=t%0.5
        v=t%0.25
        n=[220,330,440,660,880,1320,1760,2640,392,523,784,1046,1568,2093,1175,587][int(t*4)]
        kick=sin(2*pi*(65*u+3.5*(1-exp(-25*u))))*exp(-12*u)
        bell=(sin(2*pi*n*v)+0.23*sin(4*pi*n*v))*exp(-18*v)*(1-exp(-480*v))
        val=(kick*0.067+bell*0.029)*min(1,(4-t)*12)
        f.writeframesraw(struct.pack('<h',int(32767*val)))

def block(name, data):
    return struct.pack('>I',len(data))+name+data+struct.pack('>I',zlib.crc32(name+data))
def png(N):
    buf=bytearray()
    for y in range(N):
        buf.append(0)
        for x in range(N):
            a,b=abs((x+.5)/N-.5),abs((y+.5)/N-.5)
            edge=math.hypot(max(0,a-.23),max(0,b-.23))
            alpha=int(255*min(1,max(0,(.20-edge)*N+.5)))
            i=round(((x+.5)/N-.5)/.09)+3
            color=(18,22,38)
            if i in range(7):
                d=math.hypot(abs((x+.5)/N-.5-(i-3)*.09),max(0,b-[.05,.12,.22,.10,.18,.09,.04][i]))
                rgb=[(64,255,180),(43,235,213),(31,205,255),(87,143,255),(146,95,255),(218,76,252),(255,80,169)][i]
                p=min(1,max(0,(.032-d)*N+.5))
                color=tuple(int(r*p+q*(1-p)) for r,q in zip(rgb,color))
            buf.extend((*color,alpha))
    return b'\x89PNG\r\n\x1a\n'+block(b'IHDR',struct.pack('>IIBBBBB',N,N,8,6,0,0,0))+block(b'IDAT',zlib.compress(buf,9))+block(b'IEND',b'')
# 让 macOS 编码小尺寸图标并生成对应的 Retina 资源。
with tempfile.TemporaryDirectory() as temp:
    iconset = Path(temp) / "Pulse.iconset"
    iconset.mkdir()
    images = {}
    for points in (16, 32, 128, 256, 512):
        for scale, suffix in ((1, ""), (2, "@2x")):
            pixels = points * scale
            if pixels not in images:
                images[pixels] = png(pixels)
            (iconset / f"icon_{points}x{points}{suffix}.png").write_bytes(images[pixels])
    subprocess.run(["/usr/bin/iconutil", "-c", "icns", "-o",
                    str(Path(root) / "Pulse.icns"), str(iconset)], check=True)
