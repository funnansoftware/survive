"""Bake the field and the terrain masks used by rendering and footsteps.
Run with Python 3, Pillow, NumPy and SciPy. Game builds use the checked-in PNGs.
"""
from pathlib import Path
from random import Random
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import CubicSpline

OUT = Path(__file__).resolve().parents[2] / "art/field"
W, H = 1440, 900
rng = np.random.default_rng(98)
r = Random(98)
pick, rand = r.choice, r.randint
Y, X = np.mgrid[0:H, 0:W].astype('f')


def noise(w, h):
    data = rng.standard_normal((H//h+1, W//w+1)).astype('f')
    return np.array(Image.fromarray(data).resize((W, H), Image.Resampling.BICUBIC))


def palette(colors, value):
    ramp = np.array([tuple(bytes.fromhex(c)) for c in colors.split()], dtype=np.uint8)
    return ramp[np.clip(value, 0, len(ramp)-1).astype(int)]


def spline(a, b, v):
    return CubicSpline(a, b, bc_type="natural")(v)


def track():
    """Two worn ruts and a few less-traveled paths."""
    main = Y-spline([0,140,360,500,720,914,1140,1440],
                    [405,391,488,523,446,392,452,315],X)
    off = X-spline([0,140,325,420,580,720,900],[532,547,701,701,739,657,608],Y)
    branch = X-(1170+48*np.sin(Y/86))
    trail = Y-(187+29*np.sin(X/79))
    side = X-(252+70*np.sin(Y/88))
    minor = np.minimum.reduce([abs(off),abs(branch)*1.4,
                              abs(trail)*1.6+np.maximum(0, X-550),abs(side)*1.35])
    rut = abs(abs(main+noise(32,18)*1.7)-20)
    return np.minimum(abs(main)/1.65,minor), rut


def pool_depth():
    """Connected lobes give pools a low, foreshortened silhouette."""
    pools = [(796,469,72,28),(849,449,37,11),(756,461,33,16),(830,484,25,12),
             (661,407,28,11),(929,385,46,12),(983,396,35,9),(532,554,52,18),
             (279,390,70,20),(242,407,38,18),(305,451,32,8),
             (366,160,50,13),(145,174,41,18),
             (929,210,80,28),(966,227,38,25),(1008,192,57,16),
             (1177,369,25,13),(650,678,53,25),(682,660,35,15),(317,668,52,21),
             (184,613,34,21),(1100,607,78,26),(1076,632,44,15),
             (1276,152,62,26),(1230,163,32,18),(413,796,32,10),
             (597,854,41,13),(77,408,43,9),(514,60,41,13)]
    clay = [(599,491,46,18),(560,501,24,10),(633,497,31,12),(740,365,28,10),
            (353,515,61,15),(618,248,43,15),(580,230,27,13),(1088,440,49,14),
            (1183,415,40,18),(560,749,54,13),(845,716,45,19),(1251,768,49,19),
            (1369,350,60,21)]
    roughness = noise(11,5)*1.8+noise(5,2)*1.2+noise(3,1)*.6
    water_depth, clay_depth = lobes(pools), lobes(clay)
    return np.maximum(water_depth, clay_depth)+roughness, clay_depth>water_depth


def lobes(pools):
    depth = np.full_like(X, -90)
    for x,y,w,h in pools:
        area = np.s_[y-h-12:y+h+12,x-w-20:x+w+20]
        d = h*(1-np.hypot((X[area]-x)/w,(Y[area]-y)/h))
        depth[area] = np.maximum(depth[area],d)
    return depth


road, rut = track()
depth, clay = pool_depth()
wet = depth>0
soft = wet & clay
rough = noise(6,4)
fine = noise(3,2)
flecks = noise(2,1)
cloud = noise(129,83)+noise(50,35)*.5
edge = road+noise(45,18)*5+noise(12,8)*3+rough*1.9+fine*1.1+flecks*.75
meadow = (edge > 31) & (depth<-5+rough*1.6+fine)
# Blend muddy patches into the meadow and islands of weeds between the wheel tracks.
meadow |= (edge>10) & (rut>9) & (depth<-5) & (noise(19,9)+rough*.43>1.32)
meadow &= (cloud*.4+noise(36,21)+rough*.24<1.7)
light = cloud*.58+noise(19,10)*.52+rough*.47+fine*.28+flecks*.21
grass = palette("1c3430 244136 304d38 3f5c3e 536e43 67804b 829352 99a95f",light+3.7)
# Soil gets cooler and darker beside water; traces of sky in the wheel tracks.
damp = np.clip((depth+7)/5,0,1)
# The track soaks gradually into clay. Only clear water has a sharp bank.
damp[clay] *= .48
ruts = np.clip(1-rut/6+fine*.15,0,1)
soil = 3.6+light*.78+noise(8,2)*.34+flecks*.17 - damp*1.8-ruts*1.25
soil += np.clip((25-edge)/21,0,1)*.81
mud = palette("292b2a 373231 493b32 574337 684f3f 795d48 8f7155 a48360",soil)
mud[(ruts>.72)&(noise(15,3)>.22)] = (85,78,72)
mud[(ruts>.73)&(noise(9,2)>1.1)] = (111,102,88)
mud[~clay&(depth>-2)&(depth<-.9)&(flecks>-.4)] = (120,97,73)
mud[~clay&(depth>=-.9)] = (52,47,42)
# Broken cloud reflections and sharp glints at the downhill lip.
silver = noise(62,24)+noise(26,9)*.6+noise(12,2)*.24
v = 3.85+silver*.86+np.clip(depth/6,0,1)-np.clip((3-depth)*.48,0,2)
water = palette("34403e 424e4c 455b5e 4d696f 5d7a82 708f99 85a3ac 9eb7bc",v)
water[(depth<1.25)&(np.roll(depth,2,0)>depth)&(rough>-.65)] = (153,176,175)
water[(depth<1.15)&(np.roll(depth,-2,0)>depth)] = (53,58,53)
# A thin film of rain cools the deeper mud. Keep the rut texture at the edge.
glaze = np.clip((depth + rough*.8 + fine*.5 + 1.5)/6, 0, 1)
ooze = palette("3b332f 493b33 534237 5c4b40 6b584b 7b695c 867769",
               3.55 + light*.4 + rough*.32 + fine*.28 + silver*.38)
ooze[(fine>1.1)&(flecks>.1)] = (126,111,97)
blend = glaze[soft, None]
water[soft] = mud[soft]*(1-blend) + ooze[soft]*blend
field = Image.fromarray(np.where(wet[:,:,None],water,np.where(meadow[:,:,None],grass,mud)))
draw = ImageDraw.Draw(field)
for name, mask in [('water',wet & ~clay), ('mud',soft), ('meadow',meadow)]:
    Image.fromarray(mask.astype('uint8')*255).save(OUT/f'{name}.png')


def dash(x,y,l,color):
    draw.line((x,y,x+l,y),color)


def tuft(x,y,h,colors):
    shadow,dark,mid,lit = colors
    dash(x-h//2-1,y,h+2,shadow)
    for i in range(rand(3,6)):
        a = x+rand(-h//2,h//2)
        b = a+rand(-2,2)
        tip = y-rand(max(1,h//3),h)
        draw.line((a,y,b,tip),dark)
        draw.line((a-1,y-1,b-1,tip),mid)
        if i%2:
            dash(b-1,tip,0,lit)


sedges = [
    ('#233e31','#334f31','#66823e','#99a95a'),
    ('#20392f','#2b4735','#4e743e','#769754'),
    ('#24392c','#3e502c','#85833d','#baac55'),
    ('#24372a','#404929','#736c34','#978c43'),
]
# scattered mineral chips, sod, tiny debris, and dashes of reflected sky
for _ in range(41000):
    x,y=rand(0,W-1),rand(0,H-1)
    if wet[y,x]:
        if rand(1,15)==1:
            glints = ('#8c7d6d','#90867b','#a19a8f') if soft[y,x] else ('#89a6ae','#9bb7be','#c4d3ca')
            dash(x,y,rand(1,6),pick(glints))
    elif meadow[y,x]:
        color = pick(('#496238','#6a8045','#354b32','#314b32','#51683a'))
        dash(x,y,rand(0,2),color)
        if rand(0,2)==0:
            dash(x+1,y-1,1,color)
    else:
        color = pick(('#443a32','#564639','#93745a','#916f50','#705642'))
        dash(x,y,rand(0,3),color)
        if rand(0,6)==0:
            dash(x+1,y-1,rand(0,2),'#a07f5e')

# Weathered stones embedded in ground.
def stone(x,y,w):
    h=max(2,int(w*.59))
    dash(x-2,y+1,w+5,'#32322b')
    draw.polygon([(x,y),(x-1,y-h//2),(x+1,y-h),(x+w-2,y-h),
                  (x+w,y-h//2),(x+w,y-1),(x+w-2,y+1)],'#353536')
    dash(x,y-1,w-1,'#53504a')
    draw.polygon([(x,y-2),(x+1,y-h),(x+w-2,y-h),(x+w-1,y-2)],pick(('#726c5b','#68685e','#867862')))
    dash(x+1,y-h,max(1,w-4),'#a39979')
    if w>6:
        dash(x+1,y-h+1,1,'#99957c')


for _ in range(680):
    x,y=rand(1,W-1),rand(2,H-1)
    if depth[y,x]<-4:
        stone(x,y,pick([2,3,3,4,4,5,6,8,10]) if road[y,x]>28 else rand(2,4))

clusters = noise(19,11)
for _ in range(23600):
    x,y=rand(0,W-1),rand(0,H-1)
    if meadow[y,x] and clusters[y,x]>-.8:
        tuft(x,y,rand(2,5),pick(sedges[:2]))
    elif not wet[y,x] and road[y,x]>19 and depth[y,x]<-2 and rand(0,8)==0:
        tuft(x,y,rand(3,6),pick(sedges))
for _ in range(1700):
    x,y=rand(12,W-12),rand(15,H-10)
    if not meadow[y,x]:
        continue
    style = pick(sedges)
    for i in range(rand(2,6)):
        a,b=x+rand(-10,10),y+rand(-4,4)
        if depth[b,a] < -1:
            tuft(a,b,rand(4,10),style)
    # small clumps of wildflowers, long stems, a few seed heads
    if rand(0,2)==0:
        flower = pick(('#d3d4a4','#f2db91','#e09755','#a1afcd','#bb9150'))
        for i in range(rand(3,9)):
            a,b=x+rand(-9,9),y+rand(-3,3)
            tip = b-rand(3,9)
            draw.line((a,b,a+1,tip),'#414f2c')
            dash(a,tip+1,1,'#77573a')
            dash(a,tip,1,flower)
            if i%2:
                dash(a+1,tip-1,0,flower)

field.save(OUT/'ground.png')

# Split-rail fencing, mossy boards and a hanging storm lantern.
bark = ['#262527','#473634','#644537','#865f44','#a57f56','#c69f6b']
def box(x,y,w,h,c):
    draw.rectangle((x,y,x+w-1,y+h-1),c)


def plank(x,y,w,h):
    box(x,y,w,h,bark[0])
    box(x+1,y+1,w-2,h-2,bark[2])
    box(x+1,y+1,w-2,1,bark[4])
    box(x+1,y+h-2,w-2,1,bark[1])
    for i in range(w//4):
        dash(x+rand(1,w-7),y+rand(2,h-3),rand(2,5),pick(bark[1:4]))


def post(x,y,h):
    box(x-4,y,9,h,bark[0])
    box(x-3,y+1,7,h-3,bark[1])
    box(x-3,y+1,4,h-4,bark[3])
    box(x-3,y+1,1,h-6,bark[4])
    box(x,y+7,1,h-11,bark[2])
    box(x-3,y+1,7,2,bark[5])
    box(x-1,y+2,3,1,bark[3])
    for j in range(4):
        box(x+rand(-3,2),y+rand(4,h-6),1,4,bark[1])


for n in range(3):
    tile = Image.new('RGBA',(96,30))
    draw = ImageDraw.Draw(tile)
    for x in [4,48]:
        for y in [7,18]:
            plank(x,y,44,6)
        for _ in range(4):
            dash(x+rand(2,32),rand(6,7),rand(1,6),pick(['#778049','#536339']))
    for x in [4,48,91]:
        post(x,rand(0,4),26)
        for y in [9,20]:
            box(x-1,y,2,2,'#282725')
            dash(x-1,y,0,'#ac9783')
        tuft(x,28,rand(5,8),pick(sedges))
    tile.save(OUT/f'rail{n}.png')

lamp = Image.new('RGBA',(52,62))
draw = ImageDraw.Draw(lamp)
post(26,3,57)
draw.line((29,25,44,10),bark[0],5)
draw.line((29,24,44,9),bark[3],2)
plank(17,6,34,6)
for y in [5,8,11]:
    box(23,y,7,2,'#3b3029')
    dash(23,y,5,'#99876b')
for i in range(5):
    box(44,12+i*2,2,2,pick(bark[:2]))
box(42,19,6,4,'#212328')
box(39,23,12,13,'#352a28')
box(40,24,10,10,'#e87727')
box(41,25,8,8,'#ffd052')
box(42,26,6,6,'#fff7b1')
box(44,25,1,9,'#cb772d')
box(38,22,14,2,'#302930')
dash(41,21,7,'#907055')
box(39,34,12,2,'#29232a')
plank(5,24,30,10)
plank(13,36,28,9)
for y in [24,36]:
    right = y==36
    a = 35 if right else 10
    for i in range(-4,5):
        side = abs(i) if right else -abs(i)
        dash(a+side,y+i+4,4,'#5c4432' if abs(i)>2 else '#86623e')
    for i in range(-2,3):
        x = (35-abs(i)) if right else (10+abs(i))
        dash(x,y+4+i,1,'#eddbab')
    dash(26 if right else 11,y+4,9,'#eddbab')
for x in [19,24,30]:
    tuft(x,61,rand(5,9),pick(sedges))
lamp.save(OUT/'lantern.png')


def plant_atlas(width, height, colors, stems=()):
    """Four overlapping layers, grouped by root so a stalk is never cut in two."""
    shadow, dark, mid, lit = colors
    atlas = Image.new('RGBA', (width*4, height))
    floor = height-1
    for group in range(4):
        plant = Image.new('RGBA', (width, height))
        pen = ImageDraw.Draw(plant)
        center = round(width * (0.2 + group*0.2))
        if group in stems:
            x = center
            top = rand(1, 5)
            pen.line((x,floor-1,x+1,top+4),'#8c964c')
            pen.line((x+1,top-1,x+1,top+8),'#443327')
            pen.rectangle((x,top,x+2,top+6),'#48291e')
            pen.rectangle((x,top+1,x+1,top+5),pick(('#814529','#95602f')))
            pen.line((x,top+1,x,top+3),'#c78842')
        # The tips may lean over another section's roots. Keeping that overlap
        # in the atlas gives a natural edge as the two sections separate.
        for length_scale in (1, .72):
            for i in range(3):
                x = center + i - 1
                side = -1 if x < width//2 else 1
                length = int(rand(9,17 if stems else 15) * length_scale)
                tip = min(width-1,max(1,x+side*rand(0,5)))
                y = floor-length
                bend = (x+side, y+length//3)
                pen.line([(x,floor),bend,(tip,y)], shadow, 2)
                pen.line([(x-1,floor-1),bend,(tip,y)], pick([dark,mid,mid]))
                pen.line([bend,(tip,y)], pick([lit,mid]))
                pen.line((x-1,floor,x,floor),shadow)
        atlas.alpha_composite(plant, (group*width,0))
    return atlas


for n in range(3):
    plant_atlas(20,16,sedges[n]).save(OUT/f'tall{n}.png')
    heads = [(0,2), (0,1,3), (0,2,3)][n]
    plant_atlas(24,27,sedges[n],heads).save(OUT/f'reeds{n}.png')
