#!/usr/bin/env python3
# Makes scripts/track/circuit_data.gd from models/tracks/silverstone/silverstone.glb. Run from the project folder: python3 tools/make_line.py
import json,struct,collections,math
f=open('models/tracks/silverstone/silverstone.glb','rb'); f.read(12); n,_=struct.unpack('<II',f.read(8)); j=json.loads(f.read(n)); f.read(8); B=f.read()
def acc(i):
    a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]; o=bv.get('byteOffset',0)+a.get('byteOffset',0)
    fm='<'+{'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']].__str__()+{5126:'f',5125:'I',5123:'H'}[a['componentType']]; k=struct.calcsize(fm); st=bv.get('byteStride',k)
    return [struct.unpack_from(fm,B,o+x*st) for x in range(a['count'])]
def mul(A,C): return [[sum(A[r][k]*C[k][c] for k in range(4)) for c in range(4)] for r in range(4)]
def mat(nd):
    if 'matrix' in nd: m=nd['matrix']; return [[m[c*4+r] for c in range(4)] for r in range(4)]
    t=nd.get('translation',[0,0,0]); x,y,z,w=nd.get('rotation',[0,0,0,1]); s=nd.get('scale',[1,1,1])
    R=[[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
    return [[R[r][c]*s[c] for c in range(3)]+[t[r]] for r in range(3)]+[[0,0,0,1]]
P=[];U=[];I=[]
def walk(i,M):
    nd=j['nodes'][i]; M=mul(M,mat(nd))
    if 'mesh' in nd:
        for p in j['meshes'][nd['mesh']]['primitives']:
            if j['materials'][p['material']]['name'].lower()=='asphalt.001':
                b=len(P)
                for v in acc(p['attributes']['POSITION']): P.append(tuple(M[r][0]*v[0]+M[r][1]*v[1]+M[r][2]*v[2]+M[r][3] for r in range(3)))
                U.extend(acc(p['attributes']['TEXCOORD_0'])); ix=[x[0]+b for x in acc(p['indices'])]
                I.extend(tuple(ix[k:k+3]) for k in range(0,len(ix),3))
    for c in nd.get('children',[]): walk(c,M)
E4=[[float(r==c) for c in range(4)] for r in range(4)]
for r in j['scenes'][0]['nodes']: walk(r,E4)

# 1. Split the asphalt into connected pieces; the three largest are the track, the rest is run-off and pit lane
key={}; V=[key.setdefault((round(p[0],2),round(p[1],2),round(p[2],2),round(u[0],3),round(u[1],2)),len(key)) for p,u in zip(P,U)]
par=list(range(len(key)))
def find(a):
    while par[a]!=a: par[a]=par[par[a]]; a=par[a]
    return a
for t in I:
    a=find(V[t[0]])
    for x in t[1:]: par[find(V[x])]=a
comp=collections.defaultdict(list)
for t in I: comp[find(V[t[0]])].append(t)
rows=[]
for ts in comp.values():
    ar=sum(abs((P[b][0]-P[a][0])*(P[c][2]-P[a][2])-(P[c][0]-P[a][0])*(P[b][2]-P[a][2])) for a,b,c in ts)/2
    rows.append((ar,ts))
rows.sort(key=lambda r:-r[0]); pc=[r[1] for r in rows[:3]]

# 2. Follow the track. The texture runs from white line to white line, so it tells where the middle is
G=collections.defaultdict(list)
for k in range(3):
    mid=.505 if k==2 else .17
    for t in pc[k]:
        a,b,c=(P[v] for v in t); ua,ub,uc=(U[v][0] for v in t)
        x1,z1,x2,z2=b[0]-a[0],b[2]-a[2],c[0]-a[0],c[2]-a[2]; det=x1*z2-x2*z1
        if abs(det)<1e-4: continue
        gx=((ub-ua)*z2-(uc-ua)*z1)/det; gz=((uc-ua)*x1-(ub-ua)*x2)/det; g=math.hypot(gx,gz)
        if not .335/22<g<.335/8: continue
        T=(a,b,c,ua,gx,gz,g,mid,x1,z1,x2,z2,det)
        for gi in range(int(min(a[0],b[0],c[0])//10),int(max(a[0],b[0],c[0])//10)+1):
            for gj in range(int(min(a[2],b[2],c[2])//10),int(max(a[2],b[2],c[2])//10)+1): G[gi,gj].append(T)
def at(x,z,hx,hz):
    best=None
    for T in G[int(x//10),int(z//10)]:
        a,b,c,ua,gx,gz,g,mid,x1,z1,x2,z2,det=T; px,pz=x-a[0],z-a[2]
        s=(px*z2-x2*pz)/det; t=(x1*pz-px*z1)/det
        if s<-.01 or t<-.01 or s+t>1.01: continue
        tx,tz=-gz/g,gx/g; dot=tx*hx+tz*hz
        if dot<0: tx,tz,dot=-tx,-tz,-dot
        if dot>.85 and (best is None or dot>best[0]): best=(dot,tx,tz,(mid-(ua+gx*px+gz*pz))/g,gx/g,gz/g,.335/g,a[1]+s*(b[1]-a[1])+t*(c[1]-a[1]))
    return best
x,z=-352.81,194.96; hx,hz=2.63,-3.63; l=math.hypot(hx,hz); hx/=l; hz/=l
C=[]; miss=0; worst=0
for step in range(6000):
    r=at(x,z,hx,hz)
    if r:
        miss=0; _,tx,tz,off,nx,nz,w,y=r; k=1 if not C else .5
        x+=nx*off*k; z+=nz*off*k; hx,hz=hx*.6+tx*.4,hz*.6+tz*.4; l=math.hypot(hx,hz); hx/=l; hz/=l
        C.append((x,y,z,w))
    else:
        miss+=1; worst=max(worst,miss)
        if miss>40: print('lost at',x,z,'after',step); break
        C.append((x,None,z,None))
    if step>500 and math.hypot(x-C[0][0],z-C[0][2])<1.2: print('closed after',step,'m'); break
    x+=hx; z+=hz
print('points',len(C),'longest gap',worst,'missing',sum(c[3] is None for c in C)); ws=sorted(c[3] for c in C if c[3]); print('width 1/50/99%',[round(ws[int(q*len(ws))],1) for q in(.01,.5,.99)])

# 3. Between the white lines, find the line that bends the least (coarse first, then finer)
C=C[:-1]
for i,c in enumerate(C):
    if c[3] is None: p=C[i-1]; C[i]=(c[0],p[1],c[2],p[3])
def smooth(v,r): n=len(v); return [sum(v[(i+k)%n] for k in range(-r,r+1))/(2*r+1) for i in range(n)]
X,Y,Z=(smooth([c[k] for c in C],3) for k in range(3)); W=smooth([c[3] for c in C],8)
N=round(len(X)/5)
def pick(v,n): return [v[int(i*len(v)/n)%len(v)] for i in range(n)]
MARGIN=1.6                      # half a car and some air
def normals(x,z):
    n=len(x); r=[]
    for i in range(n):
        dx,dz=x[(i+1)%n]-x[i-1],z[(i+1)%n]-z[i-1]; l=math.hypot(dx,dz); r.append((-dz/l,dx/l))     # to the right
    return r
e=None
for n,it in ((N//8,6000),(N//4,4000),(N//2,3000),(N,3000)):
    x,z,w=pick(X,n),pick(Z,n),pick(W,n); nr=normals(x,z)
    e=[0.]*n if e is None else [e[int(i*len(e)/n)%len(e)]*(1-(i*len(e)/n)%1)+e[(int(i*len(e)/n)+1)%len(e)]*((i*len(e)/n)%1) for i in range(n)]
    px=[x[i]+nr[i][0]*e[i] for i in range(n)]; pz=[z[i]+nr[i][1]*e[i] for i in range(n)]
    for s in range(it):
        for i in range(n):
            a,b,c,d=i-2,i-1,(i+1)%n,(i+2)%n
            gx=px[a]-4*px[b]+6*px[i]-4*px[c]+px[d]; gz=pz[a]-4*pz[b]+6*pz[i]-4*pz[c]+pz[d]
            lim=w[i]/2-MARGIN; v=max(-lim,min(lim,e[i]-1.5*(gx*nr[i][0]+gz*nr[i][1])/6))
            e[i]=v; px[i]=x[i]+nr[i][0]*v; pz[i]=z[i]+nr[i][1]*v
y=pick(Y,N); cur=[]
for i in range(N):
    ax,az,bx,bz,cx,cz=px[i-2],pz[i-2],px[i],pz[i],px[(i+2)%N],pz[(i+2)%N]
    A=abs((bx-ax)*(cz-az)-(cx-ax)*(bz-az)); cur.append(2*A/(math.dist((ax,az),(bx,bz))*math.dist((bx,bz),(cx,cz))*math.dist((ax,az),(cx,cz))))
print('points',N,'length',round(sum(math.dist((px[i-1],pz[i-1]),(px[i],pz[i])) for i in range(N))),'tightest radius',round(1/max(cur),1),'at',cur.index(max(cur)),'offset at start',round(e[0],2),'width',round(w[0],1))
# jumps in curvature show kinks
print('biggest curvature step',max(abs(cur[i]-cur[i-1]) for i in range(N)))
fmt=lambda v:','.join('%.2f'%a for a in v)
open('scripts/track/circuit_data.gd','w').write('''class_name CircuitData
## Racing line of the Silverstone model, one point every ~5 m, in the model's own world coordinates.
## Point 0 is the start/finish line on the pit straight; the list runs in racing direction.
## Made by tools/make_line.py: it follows the white lines in the road mesh around the lap, then finds
## the line between them that bends the least, at least 1.6 m away from them.

const XYZ: Array = [%s]

## Metres from the racing line to the white line on its left and right, for every point.
const ROOM: Array = [%s]


static func line() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in range(0, XYZ.size(), 3):
		pts.append(Vector3(XYZ[i], XYZ[i + 1], XYZ[i + 2]))
	return pts


## x = to the left, y = to the right.
static func room() -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in range(0, ROOM.size(), 2):
		r.append(Vector2(ROOM[i], ROOM[i + 1]))
	return r
'''%(fmt(v for i in range(N) for v in (px[i],y[i],pz[i])),fmt(v for i in range(N) for v in (w[i]/2+e[i],w[i]/2-e[i]))))
