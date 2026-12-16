#version 330
out vec4 result;uniform float t;


in vec3 N,P,base,leaf,grain; in float label;
in vec2 v;
float positive(float x){return max(0.,x);}
float panel(vec3 r,vec3 focus,vec3 tangent,float extent,float width){
  vec3 w=normalize(focus);
  vec3 b=normalize(cross(w,tangent));
  vec3 a=cross(b,w);
  vec2 uv=abs(vec2(dot(r,a)/extent,dot(r,b)/width));
  float d=pow(uv.x,4.)+pow(uv.y,4.);
  return smoothstep(.68,.93,dot(w,r))*(.79*(1.-smoothstep(.24,1.12,d))+.21*exp(-.25*d));
}
vec3 sparkHash(vec3 p3) {
  p3=fract(p3*vec3(.1031,.1030,.0973));
  p3+=dot(p3,p3.yxz+33.33);
  return fract((p3.xxy+p3.yxx)*p3.zyx);
}
// Reflective groove spacing selects which wavelengths can reach the camera.
vec3 spectrum(vec3 diff) {
  vec3 q=(abs(diff)-vec3(.642,.536,.448)) / vec3(.074,.059,.047);
  return exp(-q*q);
}
vec3 foilLight(vec3 n,vec3 eye,vec3 lamp,vec3 facet,vec3 axis) {
  vec3 sum=eye+lamp;
  vec3 tangent=normalize(axis-n*dot(n,axis)+vec3(.00003));
  vec3 bitangent=cross(n,tangent);
  float along=dot(sum,bitangent);
  float across=dot(sum,tangent);
  float groove=1.11+.21*sin(leaf.x*22.+leaf.y*8.+leaf.z*10.);
  vec3 diffraction=spectrum(vec3(across*groove))*exp(-6.6*along*along);
  float glitter=pow(positive(dot(normalize(sum),facet)),330.);
  vec3 color=.5+.5*cos(vec3(.2,2.3,4.4)+dot(leaf,vec3(367.,178.,217.))+4.*across);
  return (diffraction*.96+glitter*color*color*2.45)*smoothstep(-.17,.59,dot(n,lamp));
}
void main(){
  vec3 n=normalize(N),eye=normalize(vec3(-.11*P.xy,1.)),r=reflect(-eye,n);
  float ndv=clamp(dot(n,eye),0.,1.);
  float edge=pow(1.-ndv,2.);
  float f=v.y,ao=clamp(v.x,.15,1.);
  vec3 albedo=pow(base,vec3(2.2));
  float diffuse=positive(dot(n,normalize(vec3(-.45,.85,.66))));
  float bounce=positive(dot(n,vec3(.75,-.4,.47)));
  float rim=positive(dot(n,normalize(vec3(.24,.89,-.4))));
  float foil=1.35*(1.-ndv)+.36*r.y-.18*r.x+dot(P,vec3(.97,.64,.56));
  vec3 rainbow=.5+.5*cos(6.283185*(foil+vec3(.0,.33,.67)));
  rainbow*=rainbow;
  vec3 c=albedo*(.24+.71*diffuse+.22*bounce+.19*n.y)*(1.-.25*f);
  c+=albedo*(.06+.26*pow(positive(r.y),3.));
  float strip=pow(positive(1.-abs(.23+r.y+.23*r.x)*3.1),2.);
  c+=f*(.028+1.1*edge+.23*strip+.23*pow(rim,3.))*rainbow*(.61+.82*albedo);
  c+=vec3(.25,.76,1.)*pow(positive(dot(n,normalize(vec3(-.97,.12,-.16)))),4.)*(.09+.58*f);
  c+=vec3(1.,.25,.58)*pow(positive(dot(n,normalize(vec3(.99,-.25,.01)))),5.)*(.08+.48*f);
  c+=vec3(.69,.23,1.)*pow(positive(-r.y),8.)*(.06+.23*f);
  c*=ao*ao; if(abs(label-2.)<.05)c=c*.83;
  vec3 boxes=vec3(1.,.98,.95)*panel(r,vec3(-.63,.9,.2),vec3(.95,.27,-.28),.59,.15)
    +vec3(.46,.94,1.)*.79*panel(r,vec3(.84,.54,-.66),vec3(.3,-1.,0.),.64,.085)
    +vec3(1.,.52,.77)*.64*panel(r,vec3(-.5,-.62,-.76),vec3(.88,-.27,-.3),.68,.065)
    +vec3(.67,.71,1.)*.68*panel(r,vec3(-.45,.1,-.96),vec3(.13,1.,.1),.78,.12)
    +vec3(1.,.96,.77)*1.22*panel(r,vec3(.29,.9,.57),vec3(.95,.05,.05),.1,.095);
  c+=(boxes*(.39+f*.39)+vec3(.19,.23,.38)*edge)*(ao*.82+.18);
  c+=pow(positive(dot(r,normalize(vec3(-.36,.48,.71)))),180.)*vec3(1.,.99,.96)*ao;
  c+=pow(positive(dot(r,normalize(vec3(.73,.27,.49)))),240.)*vec3(.49,.83,1.)*ao;
  if(f>.25||abs(label-9.)<.1){
    vec3 cell=floor(leaf*306.);
    vec3 chips=sparkHash(cell)-.5;
    vec3 micron=normalize(n+.56*chips);
    vec3 axis=normalize(grain+.07*chips);
    vec3 diffract=foilLight(n,eye,normalize(vec3(-.8+.15*sin(t),.62,.38+.22*cos(t))),micron,axis)
               +foilLight(n,eye,normalize(vec3(.79,.27+.24*sin(2.*t),.74)),micron,axis)*.96
               +foilLight(n,eye,normalize(vec3(-.29,-.69,.47)),micron,axis)*.69;
    float ink=step(8.8,label);
    float activeFoil=mix(f*.73,.87,ink);
    c*=1.-ink*.24;
    c+=diffract*activeFoil*ao;
    c+=max(0.,chips.z)*.051*f;
  }
  c+=.6*vec3(.165,.51,.91)*edge*(.6+.4*cos(t+n.y*3.));
  c+=vec3(.032,.008,.06)*pow(1.-ndv,3.);
  result=vec4(pow(max(c,vec3(0.)),vec3(.4545)),1.);
}
