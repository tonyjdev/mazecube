"""Comprueba la sala de El Guardián de cristal (ver docs/jefe_guardian.md): que
desde cualquier casilla y rumbo se pueda salir del carril, que no haya tramos a
los que no pueda disparar, qué carril alimenta cada espejo y si se puede huir
del rayo giratorio (jugando perfecto). No forma parte del juego.

Uso (desde la raíz del repositorio): python3 tools/boss_sim/guardian_geometry.py
"""
import sys; sys.path.insert(0,'tools')
from level_solver import solve
L=["#####################",
"##...............C..#",
"####.............##.#",
"####.............##.#",
"####......N......##.#",
"#A##..N...K...N..##B#",
"#.##......N......####",
"#.##.............####",
"#.##.............####",
"#................####",
"#####################"]
import itertools
G=(10,5); M={(6,5):((0,1),(1,0)),(14,5):((0,-1),(-1,0)),(10,4):((-1,0),(0,1)),(10,6):((1,0),(0,-1))}  # entrada -> salida del rayo
area=lambda c:4<=c[0]<=16 and 1<=c[1]<=9
solid=lambda c: L[c[1]][c[0]] in '#NK' or c in M or c==G
free=[(x,y) for x in range(4,17) for y in range(1,10) if not solid((x,y))]
def seg(c,d):
    s=[c]
    for sg in (1,-1):
        p=c
        while True:
            p=(p[0]+sg*d[0],p[1]+sg*d[1])
            if not area(p): end='muro'; break
            if solid(p): end='guardian' if p==G else 'espejo'; break
            s.append(p)
        yield s if sg==-1 else None,end,p
nolane=[];nododge=[];one=[]
for c in free:
    for d in ((1,0),(0,1)):
        r=list(seg(c,d)); ends={r[0][1],r[1][1]}
        if ends=={'espejo'}: nolane.append((c,d))
        n=(d[1],d[0]); k=[q for q in ((c[0]+n[0],c[1]+n[1]),(c[0]-n[0],c[1]-n[1])) if q in free]
        if not k: nododge.append((c,d))
        if len(k)==1: one.append((c,d))
print('libres',len(free),'tramos sin emisor',nolane,'sin salida lateral',nododge,'un solo lado',len(one))
for m,(i,o) in M.items():
    p=(m[0]-i[0],m[1]-i[1]); feed=[]
    while area(p) and not solid(p): feed.append(p); p=(p[0]-i[0],p[1]-i[1])
    q=(m[0]+o[0],m[1]+o[1]); ref=[]
    while q!=G: assert not solid(q); ref.append(q); q=(q[0]+o[0],q[1]+o[1])
    print('espejo',m,'alimenta',feed,'rebote',ref)
W=[r.replace('N','#').replace('K','#').replace('C','c') for r in L]
for k in (None,(2,1)): print('giros',solve(W,(0,1),collectible=k)[:2])
# alcance: desde cualquier estado llegar a chocar con cada espejo y despues a su carril, solo girando
from collections import deque
D=((1,0),(0,1),(-1,0),(0,-1))
def nxt(c,h):
    out=[]
    for a in (0,1,-1):
        k=(D.index(h)+a)%4; n=D[k]; p=(c[0]+n[0],c[1]+n[1])
        if solid(p):
            if a: continue
            hit=p; n=(-n[0],-n[1]); p=(c[0]+n[0],c[1]+n[1]); out.append(((p,n),hit)) if not solid(p) else None
        else: out.append(((p,n),None))
    return out
worst={}
for m,(i,o) in M.items():
    w=0
    for c in free:
        for h in D:
            q=deque([((c,h),0)]); v={(c,h)}; r=None
            while q:
                s,n=q.popleft()
                for s2,hit in nxt(*s):
                    if hit==m: r=n+1; q.clear(); break
                    if s2 not in v and area(s2[0]): v.add(s2); q.append((s2,n+1))
            assert r; w=max(w,r)
    p1=(m[0]-i[0],m[1]-i[1])
    w2=0
    feed=set(); p=p1
    while area(p) and not solid(p): feed.add(p); p=(p[0]-i[0],p[1]-i[1])
    for a in D:
        c=(m[0]+a[0],m[1]+a[1]); st=(c,a); q=deque([(st,0)]); v={st}
        while q:
            s,n=q.popleft()
            if s[0] in feed and s[1] in (i,(-i[0],-i[1])): w2=max(w2,n); break
            for s2,hit in nxt(*s):
                if s2 not in v and area(s2[0]): v.add(s2); q.append((s2,n+1))
    worst[m]=(w,w2)
print('pasos (peor): chocar con el espejo, y luego entrar en su carril',worst)

# Rayo giratorio: desde el centro, para en muros y espejos (dan sombra). Gira SWEEP grados a W grados/s.
import math
from functools import lru_cache
def lit(px,py,a):
    dx,dy=px-10,py-5; ux,uy=math.cos(a),math.sin(a); al=dx*ux+dy*uy; pe=abs(dx*uy-dy*ux)
    if al<=0 or pe>=0.55: return False
    for m in M:
        mx,my=m[0]-10,m[1]-5; ma=mx*ux+my*uy
        if ma>0 and abs(mx*uy-my*ux)<0.5 and ma<al-0.3: return False
    return True
def sweep(W,S,margin,walk=None):
    bad=0; tot=0
    for c0 in free:
        for h0 in D:
            base=math.atan2(c0[1]-5,c0[0]-10)
            for sg in (1,-1):
                a0=base-sg*math.radians(margin); T=S/W; cur={(c0,h0)}; t=0.0
                while t<1.0:   # aviso: se mueve libre
                    cur={s for x in cur for s,_ in nxt(*x) if area(s[0])}; t+=0.4
                t=0.0
                while t<T and cur:
                    nw=set()
                    for (c,h) in cur:
                        for (s,_) in nxt(c,h):
                            if not area(s[0]): continue
                            ok=True
                            for k in range(8):
                                f=min(1,k*0.05/0.35); x=c[0]+(s[0][0]-c[0])*f; y=c[1]+(s[0][1]-c[1])*f
                                if lit(x,y,a0+sg*math.radians(W)*(t+k*0.05)): ok=False; break
                            if ok: nw.add(s)
                    cur=nw; t+=0.4
                tot+=1; bad+=not cur
    return bad,tot
print("\n".join(L))
for W in (30,50):
    for S in (180,360): print('rayo giratorio',W,'grados/s, barrido',S,'sin salida (de total):',sweep(W,S,90))
