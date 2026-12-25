# Mochi pixel faces: 48 x 32 grid, 10 px cells = 480 x 320. Sprites use # white, o pink, b blue, y yellow, . empty
import json,sys
E={ # left-eye sprites, 13 wide; mirrored for the right eye
'open':"""
....#####....
...#######...
..#########..
..##__#####..
..##__#####..
..#########..
..#########..
..#########..
..#########..
...#######...
....#####....""",
'happy':"""
.....###.....
...#######...
..####.####..
.###.....###.
###.......###
##.........##""",
'squeeze':"""
###..........
.####........
...####......
.....####....
.......####..
.....####....
...####......
.####........
###..........""",
'sad':"""
..........##.
.......####..
.....###.....
.............
....#####....
...#######...
..#########..
..##__#####..
..##__#####..
..#########..
...#######...
....#####....""",
'angry':"""
##...........
####.........
.#####.......
..#######....
..#########..
..##########.
..##__#####..
..##__#####..
..#########..
...#######...
....#####....""",
'cry':"""
.............
.............
.............
.............
#############
#############
..bb.....bb..
..bb.....bb..
..bb.....bb..
..bb.....bb..
..bb.....bb..
..bb.....bb..""",
'heart':"""
..ooo...ooo..
.ooooo.ooooo.
.o__oooooooo.
.o__oooooooo.
.ooooooooooo.
..ooooooooo..
...ooooooo...
....ooooo....
.....ooo.....
......o......""",
'wide':"""
....#####....
..#########..
.####...####.
.##.......##.
##.........##
##...###...##
##...###...##
##...###...##
##.........##
.##.......##.
.####...####.
..#########..
....#####....""",
'shock':"""
....#####....
..#########..
.###########.
.##___######.
###___#######
###___#######
#############
#############
#############
.###########.
.###########.
..#########..
....#####....""",
'up':"""
....#####....
...#######...
..#####__##..
..#####__##..
..#########..
..#########..
..#########..
..#########..
..#########..
...#######...
....#####....""",
'half':"""
.............
.............
.............
.............
#############
#############
..##__#####..
..##__#####..
..#########..
...#######...
....#####....""",
'closed':"""
.............
.............
.............
.............
.............
.............
##.........##
###.......###
.####...####.
...#######...""",
'flat':"""
.............
.............
.............
.............
.............
.............
#############
#############""",
'small':"""
.............
.............
....#####....
...#######...
...#__####...
...#__####...
...#######...
...#######...
....#####....""",
'shades':"""
##############
##############
#############.
##__#########.
#__##########.
############..
.###########..
..#########...""",
'brow':"""
.........###.
.....#####...
...###.......
.............
....#####....
...#######...
..#########..
..##__#####..
..##__#####..
..#########..
...#######...
....#####....""",
}
M={ # mouths, centred
'smile':"""
#....##....#
##..####..##
.####..####.""",
'open':"""
o...oooo...o
.oooooooooo.
.oooooooooo.
..oooooooo..
...oooooo...""",
'big':"""
oooooooooooooo
oooooooooooooo
.oooooooooooo.
.oooooooooooo.
..oooooooooo..
...oooooooo...""",
'frown':"""
...######...
.####..####.
##........##""",
'wail':"""
...oooooo...
.oooooooooo.
.oooooooooo.
oooooooooooo
oooooooooooo""",
'o':"""
.oooo.
oooooo
oooooo
oooooo
.oooo.""",
'bigo':"""
..oooo..
.oooooo.
oooooooo
oooooooo
oooooooo
oooooooo
.oooooo.
..oooo..""",
'flat':"""
########
########""",
'wavy':"""
.##....##...
####..####..
#..####..###
....##....#.""",
'smirk':"""
..........##
.........###
##########..
########....""",
'tongue':"""
############
############
.....ooooo..
.....ooooo..
.....ooooo..
......ooo...""",
'lick':"""
#....##....#
##..####..##
.####..####.
.......oooo.
.......oooo.
........oo..""",
'kiss':"""
ooo..
..oo.
...oo
.ooo.
...oo
..oo.
ooo..""",
'teeth':"""
############
##.##.##.##.
##.##.##.##.
############""",
'tiny':"""
.oo.
oooo
.oo.""",
}
X={ # extras: sprite text
'heart':""".oo.oo.
ooooooo
ooooooo
.ooooo.
..ooo..
...o...""",
'z':"""#####
...##
..##.
.##..
#####""",
'zs':"""####
..#.
.#..
####""",
'q':""".yyyy.
yy..yy
....yy
..yyy.
..yy..
......
..yy..""",
'bang':"""yy
yy
yy
yy
..
yy""",
'dots':"""yy..yy..yy
yy..yy..yy""",
'drop':"""..b..
.bbb.
bbbbb
bbbbb
.bbb.""",
'anger':""".o..o.
oo..oo
......
oo..oo
.o..o.""",
'spark':"""..y..
..y..
yyyyy
..y..
..y..""",
'note':"""..yyyy
..y..y
..y..y
yyy.yy
yy..y.""",
}
W={ # left whiskers, 7 wide; mirrored on the right
'rest':"""#####..
....###
.......
...####
####...
.......
.....##
...###.
.###...""",
'up':"""##.....
.####..
....###
.......
...####
####...
.......
....###
.####..""",
'droop':"""...####
.####..
##.....
.....##
..####.
###....
.....##
...###.
..##...""",
}
BL="""oooooo
oooooo"""
# name: (left eye, right eye, mouth, mouth row, whiskers, blush, [(extra,col,row)])
F={
'neutral':('open','open','smile',19,'rest',0,[]),
'happy':('happy','happy','open',18,'rest',0,[]),
'laughing':('squeeze','squeeze','big',19,'up',0,[]),
'funny':('happy','happy','tongue',19,'up',0,[]),
'sad':('sad','sad','frown',22,'droop',0,[]),
'angry':('angry','angry','teeth',21,'up',0,[('anger',21,3)]),
'crying':('cry','cry','wail',22,'none',0,[]),
'loving':('heart','heart','open',19,'rest',1,[]),
'embarrassed':('small','small','wavy',20,'droop',1,[('drop',39,4)]),
'surprised':('shock','shock','o',21,'up',0,[]),
'shocked':('wide','wide','bigo',20,'up',0,[('bang',23,3)]),
'thinking':('up','up','flat',21,'rest',0,[('dots',35,3)]),
'winking':('open','happy','open',18,'rest',0,[]),
'cool':('shades','shades','smirk',20,'rest',0,[]),
'relaxed':('closed','closed','smile',20,'rest',1,[]),
'delicious':('happy','happy','lick',19,'rest',1,[]),
'kissy':('open','happy','kiss',19,'rest',1,[('heart',30,23)]),
'confident':('half','half','smirk',20,'up',0,[('spark',39,3)]),
'sleepy':('flat','flat','tiny',21,'droop',0,[('z',39,3),('zs',33,5)]),
'silly':('wide','squeeze','tongue',20,'up',0,[]),
'confused':('brow','small','wavy',21,'droop',0,[('q',39,3)]),
}
def rows(t): return t.strip('\n').split('\n')
def face(n,name=None):
    name=name or n
    l,r,m,my,w,bl,ex=F[n]; g=[['.']*48 for _ in range(32)]
    def put(s,x,y,flip=False):
        R=rows(s); wd=max(map(len,R)); fill='o' if 'o' in s else '#'
        for j,a in enumerate(R):
            a=a.ljust(wd,'.'); b=a.replace('_',fill); b=b[::-1] if flip else b
            for i,c in enumerate(b):
                if c!='.': g[y+j][x+i]=c
            for i,c in enumerate(a):
                if c=='_': g[y+j][x+i+(2 if flip and wd==14 and s==E['shades'] else 0)]='.'
    ey=lambda e:{'happy':8,'squeeze':6,'wide':4,'shock':4,'cry':8,'sad':4,'brow':4}.get(e.split('@')[0],5)+(1 if name=='thinking' else 0)
    put(E[l],7,ey(l)); 
    R=rows(E[r]); wd=max(map(len,R)); put(E[r],41-wd,ey(r),flip=r not in('up',))
    if name=='cool':
        for x in range(20,28): g[5][x]=g[6][x]='#'
    mw=max(map(len,rows(M[m]))); put(M[m],24-mw//2,my)
    if w=='none' and not bl: pass
    elif bl: put(BL,7,20); put(BL,35,20)
    else: put(W[w],3,18); put(W[w],38,18,True)
    for e,x,y in ex: put(X[e],x,y)
    return [''.join(a) for a in g]
C={'#':'#F7ECF8','o':'#FF8FB1','b':'#7CCBFF','y':'#FFD479'}

BL_SH=['open','up','small','shock','wide','sad','brow','half','angry']
def lids(k):
    R=[r.ljust(13,'.') for r in rows(E[k])]
    keep=[]
    if k in('sad','brow'): z=R.index('.'*13); keep=R[:z+1]; body=R[z+1:]
    elif k=='angry': keep=['##...........','####.........','.#####.......','...####......','.............']; body=R[5:]
    else: body=R[:]
    top=len(R)-len(body); f=next(i for i,r in enumerate(body) if r.strip('.')); body2=body[f:]; off=top+f; h=len(body2)
    solid=[r.replace('_','#') for r in body2]; wmax=max(solid,key=lambda r:len(r.strip('.'))); x0=len(wmax)-len(wmax.lstrip('.')); w=len(wmax.strip('.'))
    pad=(keep+['.'*13]*99)
    if k=='half': half=['.'*13]*6+['#'*13]*2+['..#########..','...#######...','....#####....']; shut=['.'*13]*7+['#'*13,'.###########.']
    else:
        m=max(1,round(h*.45)); m=max(m,0)
        low=body2[m:]; low=['.'*x0+'#'*w+'.'*(13-x0-w)]*2+low[2:]
        half=pad[:off+m]+low
        y=off+h-(5 if h>9 else 4 if h>7 else 3)
        shut=pad[:y]+['.'*x0+'#'*w+'.'*(13-x0-w),'.'*(x0+1)+'#'*(w-2)+'.'*(12-x0-w+1)]
    return half,shut
for k in BL_SH:
    a_,b_=lids(k); E[k+'@half']='\n'.join(a_); E[k+'@shut']='\n'.join(b_)
T={('Smile','Small'):""".oooooooo.
..oooooo..
...oooo...""",('Smile','Wide'):"""oooooooooooo
oooooooooooo
.oooooooooo.
.oooooooooo.
..oooooooo..
...oooooo...""",('Round','Small'):""".oooo.
oooooo
.oooo.""",('Round','Wide'):"""..oooo..
.oooooo.
oooooooo
oooooooo
oooooooo
.oooooo.
..oooo..""",('Frown','Small'):"""...oooo...
..oooooo..
.oooooooo.""",('Frown','Wide'):"""...oooooo...
..oooooooo..
.oooooooooo.
.oooooooooo.
oooooooooooo
oooooooooooo"""}
for k,v in T.items(): M['talk'+k[0]+k[1]]=v
MOOD={k:'Smile' for k in F}; MOOD.update(sad='Frown',angry='Frown',crying='Frown',embarrassed='Round',surprised='Round',shocked='Round',thinking='Round',kissy='Round',sleepy='Round',confused='Round')
def talkpos(n,sz):
    m,my=F[n][2],F[n][3]; c=my+len(rows(M[m]))/2; R=rows(M['talk'+MOOD[n]+sz]); y=int(c-len(R)/2+.5); y=max(18,min(y,29-len(R))); return 24-max(map(len,R))//2,y
def frame(n,lid=None,talk=None):
    l,r,m,my,w,bl,ex=F[n]
    if lid: l,r=[e+'@'+lid if e in BL_SH else e for e in(l,r)]
    if talk: m='talk'+MOOD[n]+talk; my=talkpos(n,talk)[1]
    F['_f']=(l,r,m,my,w,bl,ex); g=face('_f',n); del F['_f']; return g
def can_blink(n): return any(e in BL_SH for e in F[n][:2])
FRAMES=[('Rest',None,None),('Blink half','half',None),('Blink shut','shut',None),('Talk small',None,'Small'),('Talk wide',None,'Wide')]
if __name__=='__main__':
    from PIL import Image,ImageDraw
    S=sys.argv[1]; ns=list(F); s=4; cw,ch=48*s+10,32*s+10; sh=Image.new('RGB',(cw*10+60,ch*11+10),'#777'); d=ImageDraw.Draw(sh)
    for k,n in enumerate(ns):
        for fi,(fn,l,tk) in enumerate(FRAMES):
            if l and not can_blink(n): continue
            x0=(k//11)*(cw*5+40)+fi*cw+10; y0=(k%11)*ch+10; d.rectangle([x0,y0,x0+48*s-1,y0+32*s-1],fill='#0C0C0F')
            for j,a in enumerate(frame(n,l,tk)):
                for i,c in enumerate(a):
                    if c!='.':
                        d.rectangle([x0+i*s,y0+j*s,x0+i*s+s-1,y0+j*s+s-1],fill=C[c])
                        if not(3<=i<=44 and 3<=j<=28): print('margin',n,fn,i,j)
    sh.save(S+'/out/frames.png'); print({n:(MOOD[n],talkpos(n,'Small'),talkpos(n,'Wide')) for n in ns}); print([n for n in ns if can_blink(n)])
