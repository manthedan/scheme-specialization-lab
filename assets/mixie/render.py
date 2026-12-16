import re
import subprocess
import sys
import time
from pathlib import Path

import freetype
import moderngl as gl
import numpy as np
from motion import ao, doc, idx, joints, mats, n, skin, v, weights

base = Path(__file__).resolve().parent
output_path = base.parents[1] / "out" / "mixie"
output_path.mkdir(parents=True, exist_ok=True)
ctx = gl.create_standalone_context(require=330, backend="egl")
preview = "test" in sys.argv
W, H = (1120, 630) if preview else (1920, 1080)
width, height = W * 2, H * 2


# Typeset the actual self evaluator. Break only on whitespace and retain
# the indentation within each of the two columns.
def typeset(lines):
    ft = freetype.Face("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf")
    ft.set_pixel_sizes(0, 56)
    h = 94
    w = 34
    a = np.zeros((h * (len(lines) + 1), w * 52, 4), np.uint8)
    for row, line in enumerate(lines):
        for piece in re.finditer(r";;.*|[()]|[^\s()]+", line):
            token = piece[0]
            rgb = (115, 200, 255)
            if token in ["rec", "let", "lambda", "if"]:
                rgb = (239, 148, 255)
            if token in ["self", "evaluate"]:
                rgb = (114, 255, 214)
            if token.startswith("'"):
                rgb = (255, 186, 101)
            if token in ["(", ")"]:
                rgb = (116, 140, 231)
            if token.startswith(";;"):
                rgb = (62, 145, 195)
            for i, ch in enumerate(token):
                ft.load_char(ch)
                g = ft.glyph
                b = g.bitmap
                if b.rows == 0:
                    continue
                mask = np.array(b.buffer, "u1").reshape((b.rows, b.width))
                x = w * (piece.start() + i) + g.bitmap_left
                y = 64 + h * row - g.bitmap_top
                if x < 0 or x + b.width > a.shape[1]:
                    continue
                a[y : y + b.rows, x : x + b.width, :3] = np.array(rgb)[
                    None, None, :
                ] * (mask[:, :, None] / 255)
                a[y : y + b.rows, x : x + b.width, 3] = mask
    tex = ctx.texture(a.shape[1::-1], 4, a.tobytes())
    tex.build_mipmaps()
    tex.repeat_x = tex.repeat_y = False
    return tex


code = (base.parents[1] / "lisp" / "self.scm").read_text().splitlines()[3:]


def block(a, b, d):
    return [l[d:] for l in code[a:b] if ";;" not in l]


left = typeset(block(0, 12, 0) + [""] + block(12, 17, 18) + [""] + block(19, None, 30))
right = typeset(
    block(11, 15, 18) + [""] + block(15, 18, 29) + [""] + block(19, None, 30)
)
far = typeset([s[4:] for s in code[3:]])

color = ctx.texture((width, height), 4, dtype="f2")
depth = ctx.depth_renderbuffer((width, height))
scene = ctx.framebuffer([color], depth)
output = ctx.simple_framebuffer((W, H), components=3)
quadvs = """#version 330
out vec2 uv;
void main(){uv=vec2(float((gl_VertexID<<1)&2),float(gl_VertexID&2));gl_Position=vec4(uv*2.-1.,0.,1.);}
"""


def quad(frag):
    p = ctx.program(
        vertex_shader=quadvs,
        fragment_shader="#version 330\nin vec2 uv;out vec4 result;\n" + frag,
    )
    return p, ctx.vertex_array(p, [])


bg, bgvao = quad("""
uniform sampler2D a,b,c;
uniform float t;
float sat(float x){return clamp(x,0.,1.);}
vec3 hash(vec2 p){
 vec3 q=fract(p.xyx*vec3(.133631,.14527,.11235));
 q+=dot(q,q.yzx+34.45);
 return fract((q.xxy+q.yzx)*q.zyx);
}
vec3 stars(vec2 p,float size,float seed,float power){
 vec2 q=p*size;
 vec2 uv=fract(q)-.5;
 vec3 h=hash(floor(q)+seed);
 vec2 st=uv-(h.xy-.5)*.74;
 float r=length(st);
 float brightness=smoothstep(.54,.96,h.z)*(.53+.47*cos(3.*t+76.*h.x));
 float body=exp(-r*r*2450.)+.13*exp(-r*r*182.);
 float star=.65*exp(-32.*(abs(st.x)+abs(st.y)))*exp(-225.*min(abs(st.x),abs(st.y)));
 vec3 hue=mix(vec3(.44,.87,1.),vec3(.98,.49,1.),h.y);
 return hue*brightness*(body+star)*power;
}
float disc(vec2 a){return dot(a,a);}
void main(){
 vec2 p=(uv-.5)*vec2(1.777778,1.);
 vec2 q=vec2(uv.x,1.-uv.y);
 vec3 col=vec3(.013,.022,.074);
 col+=vec3(.023,.151,.221)*exp(-4.1*disc(p+vec2(.33,-.16+.065*sin(t))));
 col+=vec3(.159,.044,.315)*exp(-5.6*disc(p-vec2(.32,.10*sin(t))));
 col+=vec3(.15,.045,.136)*exp(-13.*disc(p-vec2(-.23,-.40)));
 col+=vec3(.024,.23,.42)*exp(-13.*disc(p-vec2(.04,-.315)));
 float edge=1.-smoothstep(.2,1.14,length(p));
 vec2 l=vec2((q.x-.038+.009*sin(t)+.014*(q.y-.4))/.516,(q.y-.078+.038*sin(t+.31))/.963);
 vec2 r=vec2((q.x-.652-.009*cos(t)-.014*(q.y-.6))/.515,(q.y-.103-.054*sin(t-.45))/.82);
 vec2 g=vec2((q.x-.21+.017*cos(t))/.624,(q.y+.2+.058*sin(t)) /1.5);
 vec3 aa=texture(a,l,.04).rgb;
 vec3 bb=texture(b,r,.23).rgb;
 float fade=smoothstep(0.,.025,q.y)*smoothstep(0.,.12,1.-q.y);
 float swing=.5+.5*cos(6.283185*q.y+t*2.);
 col+=texture(c,g,1.4).rgb*.038*fade;
 col+=aa*(.31+.15*swing)*fade*(1.-smoothstep(.19,.46,q.x));
 col+=bb*(.245+.145*(1.-swing))*fade*smoothstep(.52,.77,q.x);
 col+=stars(p+vec2(.009*cos(t),.021*sin(t)),24.,1.,.91);
 col+=stars(p+vec2(.023*cos(t+.3),.024*sin(t-.4)),11.,4.,1.32);
 col+=stars(p+vec2(.006*cos(t),.005*sin(t)),58.,3.,.5);
 col*=.73+.27*edge;
 result=vec4(col,1.);
}
""")
for i, k in enumerate("abc"):
    bg[k] = i
modelvs = """#version 330
uniform mat4 skin[74];
uniform vec3 palette[12];
uniform float irid[12];
uniform float t;
in vec3 p,n;
in vec2 surf;
in vec4 j,w;
out vec3 N,P,base,leaf,grain;
out float label;
out vec2 v;
void main(){
  mat4 m=skin[int(j.x)]*w.x+skin[int(j.y)]*w.y+skin[int(j.z)]*w.z+skin[int(j.w)]*w.w;
  P=(m*vec4(p,1.)).xyz;
  N=mat3(m)*n;
  leaf=p; grain=mat3(m)*vec3(.73,.64,.2);
  int mat=int(surf.y+.5);
  label=surf.y;base=palette[mat];v=vec2(surf.x,irid[mat]);
  float zoom=1.475-.024*sin(3.*t)+.044*sin(t)*sin(t);
  vec2 q=(P.xy+vec2(.039,-.005))*vec2(.5625,1.)*zoom;
  gl_Position=vec4(q,-P.z,1.-P.z*.082);
}
"""
frag = (base / "foil.frag").read_text()
model = ctx.program(vertex_shader=modelvs, fragment_shader=frag)
model["palette"].write(
    np.array(
        [
            np.array(m["pbrMetallicRoughness"]["baseColorFactor"][:3]) ** (1 / 2.2)
            for m in doc["materials"]
        ],
        dtype="f",
    ).tobytes()
)
model["irid"].write(
    np.array(
        [1, 0.91, 0.02, 0.03, 0.46, 0.56, 0.94, 0.82, 0.89, 0.03, 0, 0.05], dtype="f"
    ).tobytes()
)
mesh = ctx.vertex_array(
    model,
    [
        (
            ctx.buffer(
                np.column_stack((v, n, ao, mats, joints, weights)).astype("f").tobytes()
            ),
            "3f 3f 2f 4f 4f",
            "p",
            "n",
            "surf",
            "j",
            "w",
        )
    ],
    ctx.buffer(idx.astype("i").tobytes()),
)
# Scatter the brightest reflections into the nearby air and keep the edge of the silhouette crisp.
bloom, bv = quad("""
uniform sampler2D source;
uniform vec2 axis;
uniform float cutoff;
void main(){
 vec3 blur=vec3(0.);float total=0.;
 for(int i=-10;i<=10;i++){
   float a=float(i);float k=exp(-.036*a*a);total+=k;
   vec3 c=texture(source,uv+a*axis).rgb;
   blur+=k*max(c-cutoff,vec3(0.));
 }
 result=vec4(blur/total,1.);
}
""")
a = ctx.texture((W // 3, H // 3), 4, dtype="f2")
b = ctx.texture((W // 3, H // 3), 4, dtype="f2")
a.repeat_x = a.repeat_y = b.repeat_x = b.repeat_y = False
ga = ctx.framebuffer([a])
gb = ctx.framebuffer([b])
color.repeat_x = color.repeat_y = False
post, pv = quad("""
uniform sampler2D original,bloom;
void main(){
 vec3 rgb=texture(original,uv).rgb;
 vec3 glow=texture(bloom,uv).rgb;
 rgb+=.36*glow;
 rgb=rgb*vec3(.96,.964,.988);
 rgb=1.06*(rgb-.34)+.34;
 rgb=mix(vec3(dot(rgb,vec3(.2126,.7152,.0722))),rgb,1.075);
 rgb=min(rgb,vec3(.78))+.218*(1.-exp(-max(rgb-.78,0.)*4.57));result=vec4(clamp(rgb,0.,1.),1.);
}
""")
post["original"] = 0
post["bloom"] = 1


def render(frame):
    phase = frame * np.pi / 180
    scene.use()
    ctx.clear(0.0, 0.0, 0.0, 1.0, depth=1.0)
    ctx.disable(gl.DEPTH_TEST)
    left.use(0)
    right.use(1)
    far.use(2)
    bg["t"] = phase
    bgvao.render(vertices=3)
    ctx.enable(gl.DEPTH_TEST)
    model["t"] = phase
    model["skin"].write(skin(frame).transpose(0, 2, 1).astype("f").tobytes())
    mesh.render()
    ctx.disable(gl.DEPTH_TEST)
    ga.use()
    color.use(0)
    bloom["axis"] = (4 / W, 0)
    bloom["cutoff"] = 0.72
    bv.render(vertices=3)
    gb.use()
    a.use(0)
    bloom["axis"] = (0, 4 / H)
    bloom["cutoff"] = 0
    bv.render(vertices=3)
    output.use()
    color.use(0)
    b.use(1)
    pv.render(vertices=3)
    return output.read(components=3, alignment=1)


if preview:
    for i in [0, 25, 32, 39, 46, 52, 60, 66, 85, 118, 175, 225, 285, 315]:
        frame = render(i)
        subprocess.run(
            [
                "ffmpeg",
                "-v",
                "error",
                "-y",
                "-f",
                "rawvideo",
                "-pixel_format",
                "rgb24",
                "-video_size",
                f"{W}x{H}",
                "-i",
                "pipe:",
                "-vf",
                "vflip",
                "-frames:v",
                "1",
                str(output_path / f"f{i}.png"),
            ],
            input=frame,
            check=True,
        )
else:
    fps = 60
    out = output_path / "mixie-in-the-loop.mp4"
    proc = subprocess.Popen(
        [
            "ffmpeg",
            "-nostdin",
            "-v",
            "error",
            "-y",
            "-f",
            "rawvideo",
            "-pixel_format",
            "rgb24",
            "-video_size",
            f"{W}x{H}",
            "-framerate",
            str(fps),
            "-i",
            "pipe:",
            "-an",
            "-vf",
            "vflip,scale=out_color_matrix=bt709,format=yuv420p",
            "-c:v",
            "libx264",
            "-preset",
            "fast",
            "-crf",
            "16",
            "-threads",
            "8",
            "-colorspace",
            "bt709",
            "-color_primaries",
            "bt709",
            "-color_trc",
            "bt709",
            "-movflags",
            "+faststart",
            "-metadata",
            "title=Mixie in the Loop",
            "-metadata",
            "artist=Scheme Specialization Lab",
            str(out),
        ],
        stdin=subprocess.PIPE,
    )
    start = time.time()
    for i in range(fps * 10):
        proc.stdin.write(render(i * 36 / fps))
        if not i % 60:
            print(i, "of", fps * 10, round(time.time() - start, 2), flush=True)
    proc.stdin.close()
    assert proc.wait() == 0
