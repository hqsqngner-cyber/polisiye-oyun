"""Bina içlerini Blender'da kuran parçalar: duvar, pencere, mobilya, malzeme ve ışık haritası pişirme.

Oda koordinatı: x = sağ, y = derinlik (kapı -y duvarında), z = yukarı; metre. Oyunda oda düğümü 180° döner,
yani oyundaki yerel konum (-x, z, y) olur. Her parça bir gruba girer: sabit, on, arka, sol, sag, tavan;
kamera önüne gelen duvar grubu oyunda gizlenir.
"""
import bpy, bmesh, json, math, os, random, sys
from mathutils import Matrix, Vector

KOK = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PBR = os.path.join(KOK, "assets", "pbr")
MOB = os.environ.get("MOBILYA", "/tmp/mob")

grup = "sabit"
rasgele = random.Random(5)
_mal = {}      # ad -> (bpy malzemesi)
TANIM = {}     # ad -> dict (oyuna json olarak gider)
CARPISMA = []  # [x, y, genişlik, derinlik, yükseklik, dönüş]
_mobilya = {}
nesneler = []


def hexrenk(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def baslat():
    global grup
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mal.clear(); TANIM.clear(); CARPISMA.clear(); _mobilya.clear(); nesneler.clear()
    grup = "sabit"
    rasgele.seed(5)


def g(ad):
    global grup
    grup = ad


# ---------- Malzemeler ----------

def malz(ad, doku=None, ton="#FFFFFF", olcek=1.0, puruz=1.0, metal=0.0, tur="pbr", isik=0.0, kes=False, cift=False, don=False, guc=1.0):
    """doku: assets/pbr içindeki ad. olcek: bir döşemenin metre karşılığı. tur: pbr, isik (kendi ışır), cam, resim."""
    if ad in _mal:
        return ad
    TANIM[ad] = {"doku": doku, "ton": ton, "puruz": puruz, "metal": metal, "tur": tur, "isik": isik, "kes": kes, "cift": cift}
    if guc != 1.0:
        TANIM[ad]["guc"] = guc
    m = bpy.data.materials.new(ad)
    m["olcek"], m["don"] = olcek, don
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    renk = [c * guc for c in hexrenk(ton)]
    b.inputs["Roughness"].default_value = 0.6 if metal == 0 else 0.35
    b.inputs["Metallic"].default_value = metal * 0.0  # ışık haritasında metal de dağınık yüzey sayılır
    b.inputs["Specular IOR Level"].default_value = 0.2
    if tur == "isik":
        b.inputs["Emission Color"].default_value = (*renk, 1)
        b.inputs["Emission Strength"].default_value = 0.0
        b.inputs["Base Color"].default_value = (*renk, 1)
    elif doku:
        t = nt.nodes.new("ShaderNodeTexImage")
        yol = os.path.join(PBR, doku + "_renk.webp")
        t.image = bpy.data.images.get(os.path.basename(yol)) or bpy.data.images.load(yol)
        t.name = "renk"
        c = nt.nodes.new("ShaderNodeMix")
        c.data_type = "RGBA"; c.blend_type = "MULTIPLY"; c.inputs[0].default_value = 1.0
        nt.links.new(t.outputs[0], c.inputs[6]); c.inputs[7].default_value = (*renk, 1)
        nt.links.new(c.outputs[2], b.inputs["Base Color"])
        if kes:
            nt.links.new(t.outputs[1], b.inputs["Alpha"])
        u = nt.nodes.new("ShaderNodeUVMap"); u.uv_map = "UVMap"
        nt.links.new(u.outputs[0], t.inputs[0])
    else:
        b.inputs["Base Color"].default_value = (*renk, 1)
    _mal[ad] = m
    return ad


# ---------- Geometri ----------

def _uv_kutu(me, olcek, don, kay):
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if ax == 0:
                a, b = v.y, v.z
            elif ax == 1:
                a, b = v.x, v.z
            else:
                a, b = v.x, v.y
            if don:
                a, b = b, a
            uv.data[li].uv = (a / olcek + kay[0], b / olcek + kay[1])


def ekle(bm, mal, konum=(0, 0, 0), don=0.0, uv=True, duz=False, dondur=None, yogunluk=1.0, uvkay=None, uvdon=None, acilim=None):
    """acilim: ışık haritası için hazır açılım, bmesh UV katmanı "isik" olarak yazılmıştır; yoksa kendiliğinden açılır."""
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    m = _mal[mal]
    if len(me.uv_layers):  # "UVMap" ilk katman olsun
        me.uv_layers[0].name = "isik"
    if uv:
        kay = uvkay if uvkay is not None else (rasgele.random(), rasgele.random())
        _uv_kutu(me, m["olcek"], bool(m["don"]) if uvdon is None else uvdon, kay)
    me.materials.append(m)
    ob = bpy.data.objects.new("p", me)
    bpy.context.scene.collection.objects.link(ob)
    M = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z")
    if dondur is not None:
        M = M @ dondur
    ob.matrix_world = M
    if not duz:
        for p in me.polygons:
            p.use_smooth = True
    ob["grup"], ob["yog"], ob["kendi"] = grup, yogunluk, 2 if acilim else 1
    nesneler.append(ob)
    return ob


def kutu(boy, konum, mal, don=0.0, pah=0.004, dondur=None, uvdon=None, yogunluk=1.0, altsiz=False):
    """konum: tabanın ortası. Kenarları pahlı kutu."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * boy[0], v.co.y * boy[1], (v.co.z + 0.5) * boy[2]))
    if altsiz or (konum[2] < 0.012 and dondur is None):
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -0.9], context="FACES_ONLY")
    if pah > 0:
        p = min(pah, min(boy) * 0.3)
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=p, segments=1, affect="EDGES", harden_normals=False)
    _kutu_ac(bm, boy)
    # uzun eksen boyunca damar
    ob = ekle(bm, mal, konum, don, duz=True, dondur=dondur, yogunluk=yogunluk, acilim=True,
              uvdon=uvdon if uvdon is not None else (boy[2] > max(boy[0], boy[1]) or (boy[1] > boy[0] and boy[1] > boy[2])) ^ bool(_mal[mal]["don"]))
    return ob


def _kutu_ac(bm, boy):
    """Kutunun yanlarını tek şerit, üstünü ve altını ayrı ada olarak ışık haritasına açar."""
    bm.normal_update()
    uv = bm.loops.layers.uv.new("isik")
    a, b, c = boy
    # şerit en uzun eksenin çevresinde döner: uzun ince parçalar tek uzun ada olur
    ax = max(range(3), key=lambda i: boy[i])
    e1, e2 = [i for i in range(3) if i != ax]
    A, B = boy[e1], boy[e2]
    def yer(v):
        co = (v.co.x, v.co.y, v.co.z - c / 2)
        return co[e1], co[e2], co[ax]
    def cevre(p, q, n1, n2):
        # normalin baktığı kenara göre çevre üzerindeki yer
        if abs(n1) >= abs(n2):
            return (A / 2 + B / 2 + q) if n1 > 0 else (A * 1.5 + B * 1.5 - q)
        return (A / 2 - (-p) + 0) if n2 < 0 else (A * 1.5 + B - p)
    for f in bm.faces:
        n = (f.normal.x, f.normal.y, f.normal.z)
        for l in f.loops:
            p, q, r = yer(l.vert)
            if abs(n[ax]) > 0.9:
                l[uv].uv = (p + A, q + (max(boy) * 0.5 + B) * (3 if n[ax] > 0 else 5))
            else:
                l[uv].uv = (cevre(p, q, n[e1], n[e2]), r)


def _izgara_ac(bm, halkalar, boylar, cevreler, kapali=False):
    """Halkalardan örülü yüzey (dönel, boru) tek ada olur."""
    uv = bm.loops.layers.uv.new("isik")
    no = {}
    for i, h in enumerate(halkalar):
        for k, v in enumerate(h):
            no[v] = (i, k)
    kes = max(len(h) for h in halkalar)
    son = len(halkalar) - 1
    gen = max(cevreler) or 0.01
    for f in bm.faces:
        ii = [no[l.vert] for l in f.loops]
        uc = len({i for i, _ in ii}) == 1
        ks = [k for i, k in ii if len(halkalar[i]) > 1]
        sar = max(ks) - min(ks) > kes / 2 if ks else False
        yi = [i for i, _ in ii]
        dikis = kapali and max(yi) - min(yi) > 1
        for l, (i, k) in zip(f.loops, ii):
            if uc:  # uç kapağı
                a = 2 * math.pi * k / kes
                l[uv].uv = (gen * (0.2 + 0.16 * math.cos(a)) + (gen * 0.5 if i else 0), -gen * 0.4 + gen * 0.16 * math.sin(a))
                continue
            kk = k + (kes if sar and k < kes / 2 else 0)
            if len(halkalar[i]) == 1:
                kk = sum(q + (kes if sar and q < kes / 2 else 0) for q in ks) / max(1, len(ks))
            ii2 = i + (son + 1 if dikis and i == 0 else 0)
            y = boylar[ii2] if ii2 < len(boylar) else boylar[-1] + (boylar[1] - boylar[0])
            l[uv].uv = (gen * kk / kes, y)


def silindir(r, h, konum, mal, kesit=16, r2=None, eksen="z", don=0.0, pah=0.0, kapak=True, yogunluk=1.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=kapak, segments=kesit, radius1=r, radius2=r if r2 is None else r2, depth=h)
    if pah:
        es = [e for e in bm.edges if len(e.link_faces) == 2 and any(abs(f.normal.z) > 0.9 for f in e.link_faces) and not all(abs(f.normal.z) > 0.9 for f in e.link_faces)]
        bmesh.ops.bevel(bm, geom=es, offset=pah, segments=2, affect="EDGES")
    D = {"z": Matrix.Translation((0, 0, h / 2)), "x": Matrix.Rotation(math.pi / 2, 4, "Y"), "y": Matrix.Rotation(math.pi / 2, 4, "X")}[eksen]
    ob = ekle(bm, mal, konum, don, dondur=D, yogunluk=yogunluk)
    _kenar(ob, 40)
    return ob


def _kenar(ob, derece):
    """Keskin kenarları keskin bırakır (yumuşak gölgelemede)."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    s = math.radians(derece)
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < s
    bm.to_mesh(me); bm.free()


def donel(profil, konum, mal, kesit=20, dondur=None, don=0.0, olcek=(1, 1, 1), yogunluk=1.0):
    """profil: [(yarıçap, yükseklik)...] döndürülerek yüzey olur."""
    bm = bmesh.new()
    halkalar = []
    for r, z in profil:
        if r < 1e-5:
            halkalar.append([bm.verts.new((0, 0, z))])
        else:
            halkalar.append([bm.verts.new((r * math.cos(2 * math.pi * i / kesit) * olcek[0], r * math.sin(2 * math.pi * i / kesit) * olcek[1], z * olcek[2])) for i in range(kesit)])
    for a, b in zip(halkalar, halkalar[1:]):
        for i in range(kesit):
            j = (i + 1) % kesit
            v = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            v = list(dict.fromkeys(v))
            if len(v) >= 3:
                bm.faces.new(v)
    boylar = [0.0]
    for (r0, z0), (r1, z1) in zip(profil, profil[1:]):
        boylar.append(boylar[-1] + math.hypot(r1 - r0, z1 - z0))
    _izgara_ac(bm, halkalar, boylar, [2 * math.pi * r for r, _ in profil])
    ob = ekle(bm, mal, konum, don, dondur=dondur, yogunluk=yogunluk, acilim=True)
    _kenar(ob, 45)
    return ob


def boru(noktalar, r, mal, kesit=8, konum=(0, 0, 0), don=0.0, kapali=False):
    """Noktalardan geçen boru (kol, musluk, kablo, ray)."""
    P = [Vector(p) for p in noktalar]
    bm = bmesh.new()
    n = len(P)
    hal = []
    onceki = None
    for i, p in enumerate(P):
        t = (P[(i + 1) % n] - P[i - 1]) if (kapali or 0 < i < n - 1) else (P[1] - P[0] if i == 0 else P[-1] - P[-2])
        t.normalize()
        if onceki is None:
            u = t.orthogonal().normalized()
        else:
            u = (onceki - t * onceki.dot(t)).normalized()
        onceki = u
        w = t.cross(u)
        hal.append([bm.verts.new(p + (u * math.cos(2 * math.pi * k / kesit) + w * math.sin(2 * math.pi * k / kesit)) * r) for k in range(kesit)])
    cift = list(zip(hal, hal[1:])) + ([(hal[-1], hal[0])] if kapali else [])
    for a, b in cift:
        for k in range(kesit):
            bm.faces.new((a[k], a[(k + 1) % kesit], b[(k + 1) % kesit], b[k]))
    if not kapali:
        bm.faces.new(hal[0][::-1]); bm.faces.new(hal[-1])
    boylar = [0.0]
    for a, b in zip(P, P[1:]):
        boylar.append(boylar[-1] + (b - a).length)
    _izgara_ac(bm, hal, boylar, [2 * math.pi * r], kapali)
    ob = ekle(bm, mal, konum, don, acilim=True, yogunluk=0.8)
    _kenar(ob, 50)
    return ob


def yuzey(koseler, mal, uv=None, yogunluk=1.0, bol=1):
    """Dört köşeli düz yüzey (saat yönünün tersine; normal sağ el kuralı). uv verilirse 0..1 kaplar."""
    bm = bmesh.new()
    vs = [bm.verts.new(k) for k in koseler]
    bm.faces.new(vs)
    if bol > 1:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=bol - 1, use_grid_fill=True)
    ob = ekle(bm, mal, uv=uv is None, duz=True, yogunluk=yogunluk, uvkay=(0, 0))
    if uv is not None:
        me = ob.data
        l = me.uv_layers.new(name="UVMap")
        for li, k in zip(me.polygons[0].loop_indices, uv):
            l.data[li].uv = k
    return ob


def levha(gen, yuk, konum, mal, don=0.0, egim=0.0, uv=True):
    """Dik duran resim levhası: ön yüzü yerel -y'ye bakar. konum: alt orta."""
    M = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z") @ Matrix.Rotation(egim, 4, "X")
    k = [(-gen / 2, 0, 0), (gen / 2, 0, 0), (gen / 2, 0, yuk), (-gen / 2, 0, yuk)]
    return yuzey([M @ Vector(p) for p in k], mal, uv=[(0, 0), (1, 0), (1, 1), (0, 1)])


def yatay(gen, der, konum, mal, don=0.0):
    """Masaya ya da yere yatan resim (kâğıt, halı, tozu dökülmüş un)."""
    M = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z")
    k = [(-gen / 2, -der / 2, 0), (gen / 2, -der / 2, 0), (gen / 2, der / 2, 0), (-gen / 2, der / 2, 0)]
    return yuzey([M @ Vector(p) for p in k], mal, uv=[(0, 0), (1, 0), (1, 1), (0, 1)])


def resim(ad, dosya=None, kes=False, puruz=0.9, ton="#FFFFFF"):
    """assets/pbr/resim_<ad>_renk.webp dokulu düz malzeme (afiş, tabela, kâğıt)."""
    return malz("resim_" + ad, "resim_" + (dosya or ad), ton=ton, tur="resim", puruz=puruz, kes=kes)


def carp(x, y, gen, der, yuk=1.0, don=0.0):
    CARPISMA.append([round(v, 3) for v in (x, y, gen, der, yuk, don)])


# ---------- Hazır mobilya (Poly Haven, CC0) ----------

def mobilya(ad, konum, don=0.0, olcek=1.0, ton=None, sadelestir=1.0, carpis=True, boyut=1024, atla=()):
    """MOB klasöründeki modeli koyar. Modelin önü yerel +y'dir; don=0 iken arkası kameraya bakar.
    ton: malzeme sırası -> renk (dokunun üstüne çarpılır)."""
    if ad not in _mobilya:
        once = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MOB, ad, "m.glb"))
        yeni = [o for o in bpy.data.objects if o not in once]
        J = json.load(open(os.path.join(MOB, ad, "bilgi.json")))
        parca = []
        for o in yeni:
            if o.type != "MESH":
                continue
            me = o.data.copy()
            me.transform(o.matrix_world)
            for i, mt in enumerate(list(me.materials)):
                k = next(k for k, j in enumerate(J) if mt.name.split(".0")[0] == j["n"] or mt.name.startswith(j["n"]))
                me.materials[i] = _mal[_mob_malz(ad, k, J[k], boyut)]
            parca.append(me)
        for o in yeni:
            bpy.data.objects.remove(o)
        _mobilya[ad] = parca
    out = []
    mn, mx = Vector((9, 9, 9)), Vector((-9, -9, -9))
    for me in _mobilya[ad]:
        me2 = me.copy()
        if ton:
            for i, mt in enumerate(list(me2.materials)):
                k = int(mt.name.rsplit("_", 1)[1].split("~")[0])
                if k in ton:
                    me2.materials[i] = _mal[_tonla(mt.name, ton[k])]
        if any(me2.materials[i].name in atla for i in range(len(me2.materials))):
            continue
        ob = bpy.data.objects.new("mob", me2)
        bpy.context.scene.collection.objects.link(ob)
        ob.matrix_world = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z") @ Matrix.Scale(olcek, 4)
        if sadelestir < 1.0:
            d = ob.modifiers.new("d", "DECIMATE"); d.ratio = sadelestir
        ob["grup"], ob["yog"], ob["kendi"] = grup, 1.0, 0
        nesneler.append(ob); out.append(ob)
        for v in me2.vertices:
            for c in range(3):
                mn[c], mx[c] = min(mn[c], v.co[c]), max(mx[c], v.co[c])
    if carpis and mx.z * olcek > 0.3 and konum[2] < 0.4:
        c = Matrix.Rotation(don, 4, "Z") @ ((mn + mx) / 2 * olcek)
        carp(konum[0] + c.x, konum[1] + c.y, (mx.x - mn.x) * olcek * 0.92, (mx.y - mn.y) * olcek * 0.92, mx.z * olcek, don)
    return out


def _mob_malz(ad, k, j, boyut):
    """Mobilyanın dokularını assets/pbr'ye oyun biçiminde yazar, malzemesini kurar."""
    n = "mob_%s_%d" % (ad.replace(".", "_").replace("-", "_"), k)
    if n in _mal:
        return n
    cam = "glass" in j["n"].lower() and "pendant-modern" not in ad
    if cam:
        return malz(n, None, ton="#C8D4D8", tur="cam")
    if "renk" not in j:
        return malz(n, "boya", ton="#%02X%02X%02X" % tuple(int(255 * x ** (1 / 2.2)) for x in j["c"][:3]))
    hedef = os.path.join(PBR, n)
    if not os.path.exists(hedef + "_renk.webp"):
        import subprocess
        subprocess.check_call(["python3", os.path.join(KOK, "tools", "mob_doku.py"), os.path.join(MOB, ad), json.dumps(j), hedef, str(boyut)])
    return malz(n, n, metal=1.0 if j.get("m", 0) > 0.5 and "orm" in j else 0.0, kes=j["a"] != "OPAQUE", cift=j["a"] != "OPAQUE")


def _tonla(ad, ton):
    """ton: "#RRGGBB" ya da ("#RRGGBB", güç)."""
    ton, guc = ton if isinstance(ton, tuple) else (ton, 1.0)
    n = ad + "~" + ton[1:]
    if n not in _mal:
        t = TANIM[ad]
        malz(n, t["doku"], ton=ton, metal=t["metal"], kes=t["kes"], cift=t["cift"], tur=t["tur"], guc=guc)
    return n


# ---------- Duvar, pencere, kapı ----------

YON = {  # duvar grubu -> (başlangıç köşesi işareti, uzunluk yönü, içe bakan normal)
    "on": (Vector((1, 0, 0)), Vector((0, 1, 0))), "arka": (Vector((-1, 0, 0)), Vector((0, -1, 0))),
    "sol": (Vector((0, -1, 0)), Vector((1, 0, 0))), "sag": (Vector((0, 1, 0)), Vector((-1, 0, 0))),
}


class Duvar:
    """Odanın bir duvarı. u: duvar boyunca (duvara içeriden bakınca soldan sağa), v: yükseklik."""

    def __init__(self, ad, hw, hd, h):
        self.ad, self.h = ad, h
        ug, n = YON[ad]
        self.u, self.n = -ug, n
        self.uz = 2 * (hw if ad in ("on", "arka") else hd)
        merkez = {"on": (0, -hd, 0), "arka": (0, hd, 0), "sol": (-hw, 0, 0), "sag": (hw, 0, 0)}[ad]
        self.o = Vector(merkez)
        self.don = math.atan2(self.n.x, -self.n.y)  # levha() ile duvara asmak için
        self.bosluk = []

    def nokta(self, u, v, d=0.0):
        """u: duvar ortasından, d: duvardan içeri doğru."""
        return self.o + self.u * u + self.n * d + Vector((0, 0, v))

    def yuz(self, u0, u1, v0, v1, mal, d=0.0, yog=1.0):
        k = [self.nokta(u0, v0, d), self.nokta(u1, v0, d), self.nokta(u1, v1, d), self.nokta(u0, v1, d)]
        ob = yuzey(k, mal, yogunluk=yog)
        # doku duvar boyunca kesintisiz aksın
        me, s = ob.data, _mal[mal]["olcek"]
        l = me.uv_layers["UVMap"]
        for li in me.polygons[0].loop_indices:
            p = me.vertices[me.loops[li].vertex_index].co
            a, b = (p - self.o).dot(self.u) / s, p.z / s
            l.data[li].uv = (b, a) if _mal[mal]["don"] else (a, b)
        return ob

    def kur(self, bantlar, bosluklar=(), kesit="kesit", derinlik=0.16, pervaz_mal=None):
        """bantlar: [(v0, v1, malzeme, öne çıkıntı)...]; bosluklar: [(u0, u1, v0, v1)...]"""
        g(self.ad)
        us = sorted({-self.uz / 2, self.uz / 2, *[x for b in bosluklar for x in b[:2]]})
        for v0, v1, mal, d in bantlar:
            vs = sorted({v0, v1, *[y for b in bosluklar for y in b[2:4] if v0 < y < v1]})
            for a, b in zip(us, us[1:]):
                for c, e in zip(vs, vs[1:]):
                    mu, mv = (a + b) / 2, (c + e) / 2
                    if any(q[0] < mu < q[1] and q[2] < mv < q[3] for q in bosluklar):
                        continue
                    self.yuz(a, b, c, e, mal, d)
        ust = pervaz_mal or bantlar[-1][2]
        for q in bosluklar:
            u0, u1, v0, v1 = q[:4]
            for (a, b), (c, e) in (((u0, v0), (u0, v1)), ((u0, v1), (u1, v1)), ((u1, v1), (u1, v0)), ((u1, v0), (u0, v0))):
                if v0 < 0.02 and b == v0 and e == v0:
                    continue
                yuzey([self.nokta(a, b, 0), self.nokta(c, e, 0), self.nokta(c, e, -derinlik), self.nokta(a, b, -derinlik)][::-1], ust)
        # yukarıdan bakınca görünen duvar kesiti
        x = 0.14
        k = [self.nokta(-self.uz / 2 - x, self.h, 0), self.nokta(self.uz / 2 + x, self.h, 0), self.nokta(self.uz / 2 + x, self.h, -x), self.nokta(-self.uz / 2 - x, self.h, -x)]
        yuzey(k, kesit, yogunluk=0.3)
        g("sabit")

    def serit(self, v, yuk, kal, mal, bosluklar=(), pah=0.004):
        """Süpürgelik, bordür, kartonpiyer: boşlukları atlayarak duvar boyunca çıta."""
        g(self.ad)
        us = sorted([(b[0], b[1]) for b in bosluklar if b[2] < v + yuk and b[3] > v])
        a = -self.uz / 2
        for b0, b1 in us + [(self.uz / 2, None)]:
            if b0 - a > 0.02:
                p = self.nokta((a + b0) / 2, v, kal / 2)
                kutu((b0 - a, kal, yuk), p, mal, don=self.don, pah=pah, uvdon=False)
            a = b1
        g("sabit")

    def as_(self, islev, u, v, d=0.0, **k):
        """islev(konum, don) biçimindeki parçayı duvara asar."""
        g(self.ad)
        islev(tuple(self.nokta(u, v, d)), self.don, **k)
        g("sabit")


def pencere(d, u0, u1, v0, v1, mal, manzara, kanat=2, cam="cam", derin=0.10, ustcam=0.0, mermer=None):
    """Doğramalı pencere: kasa, kanatlar, kayıtlar, cam, mermer denizlik, arkada bulanık sokak."""
    g(d.ad)
    kl, kd = 0.055, 0.06
    don = d.don
    gen, yuk = u1 - u0, v1 - v0

    def cubuk(ua, va, w, h, dd=-derin, kal=kd):
        kutu((w, kal, h), d.nokta(ua + w / 2, va, dd), mal, don=don, pah=0.006)
    cubuk(u0, v0, kl, yuk); cubuk(u1 - kl, v0, kl, yuk); cubuk(u0, v0, gen, kl); cubuk(u0, v1 - kl, gen, kl)
    ic = gen - 2 * kl
    ust = v1 - kl
    if ustcam:
        cubuk(u0 + kl, v1 - kl - ustcam - 0.05, ic, 0.05)
        ust = v1 - kl - ustcam - 0.05
    for i in range(kanat):
        a = u0 + kl + ic * i / kanat
        w = ic / kanat
        for x, y, ww, hh in ((a, v0 + kl, 0.045, ust - v0 - kl), (a + w - 0.045, v0 + kl, 0.045, ust - v0 - kl), (a, v0 + kl, w, 0.05), (a, ust - 0.05, w, 0.05)):
            cubuk(x, y, ww, hh, -derin + 0.018, 0.045)
    # kol
    kutu((0.025, 0.03, 0.12), d.nokta(u0 + kl + ic / kanat - 0.02, v0 + yuk * 0.42, -derin + 0.055), "celik_mat", don=don)
    cy = d.nokta(0, 0, -derin)
    k = [d.nokta(u0 + kl, v0 + kl, -derin), d.nokta(u1 - kl, v0 + kl, -derin), d.nokta(u1 - kl, v1 - kl, -derin), d.nokta(u0 + kl, v1 - kl, -derin)]
    yuzey(k, cam, uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
    k = [d.nokta(u0 - 0.3, v0 - 0.3, -derin - 0.12), d.nokta(u1 + 0.3, v0 - 0.3, -derin - 0.12), d.nokta(u1 + 0.3, v1 + 0.3, -derin - 0.12), d.nokta(u0 - 0.3, v1 + 0.3, -derin - 0.12)]
    r = (gen + 0.6) / (yuk + 0.6) * 0.5
    a = rasgele.random() * 0.3
    yuzey(k, manzara, uv=[(a, 0.05), (a + r * 0.6, 0.05), (a + r * 0.6, 0.95), (a, 0.95)])
    kutu((gen + 0.12, 0.20, 0.03), d.nokta((u0 + u1) / 2, v0 - 0.03, 0.03), mermer or "mermer", don=don)
    PENCERELER.append((d, u0, u1, v0, v1))
    g("sabit")


PENCERELER = []


def radyator(konum, don, gen=1.0, yuk=0.55):
    n = int(gen / 0.06)
    for i in range(n):
        x = -gen / 2 + (i + 0.5) * gen / n
        M = Matrix.Rotation(don, 4, "Z") @ Vector((x, 0, 0))
        kutu((0.048, 0.07, yuk), (konum[0] + M.x, konum[1] + M.y, konum[2]), "boya_beyaz", don=don, pah=0.012)
    kutu((gen, 0.045, 0.03), (konum[0], konum[1], konum[2] + 0.05), "boya_beyaz", don=don)
    kutu((gen, 0.045, 0.03), (konum[0], konum[1], konum[2] + yuk - 0.07), "boya_beyaz", don=don)


def priz(konum, don, adet=1):
    for i in range(adet):
        kutu((0.08, 0.012, 0.08), konum, "plastik_beyaz", don=don, pah=0.004)


def temel_malzemeler():
    malz("kesit", None, "#0E1013", tur="kesit")
    malz("celik", "celik", "#D5D8DA", 0.8, metal=1.0)
    malz("celik_mat", "celik", "#A9ADB0", 0.5, puruz=1.3, metal=1.0)
    malz("krom", None, "#D9DCDF", puruz=0.12, metal=1.0)
    malz("pirinc", "pirinc", "#E8C98A", 0.6, metal=1.0)
    malz("dokme", "dokme", "#FFFFFF", 0.6)
    malz("siyah_metal", "boya", "#1C1E20", 0.7, puruz=1.1)
    malz("boya_beyaz", "boya", "#CFCCC2", 0.8)
    malz("plastik_beyaz", "plastik", "#E6E5DF", 0.5)
    malz("plastik_siyah", "plastik", "#17191B", 0.5)
    malz("plastik_gri", "plastik", "#6E7377", 0.5)
    malz("mermer", "epoksi", "#D6D2C8", 0.9, puruz=0.7)
    malz("cam", None, "#C9D6DA", tur="cam")
    malz("kagit", "keten", "#DDD9CE", 0.4)
    malz("karton", "kaba_siva", "#A98458", 0.5)


# ---------- Pişirme ve dışa aktarma ----------

def _birlestir():
    import numpy as np
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    grupadi = ["sabit", "on", "arka", "sol", "sag", "tavan"]
    parca = []
    for ob in nesneler:
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)) if ob.modifiers else ob.data.copy()
        me.transform(ob.matrix_world)
        if ob.matrix_world.determinant() < 0:
            me.flip_normals()
        for ad, deger in (("grup", grupadi.index(ob["grup"])), ("kendi", ob["kendi"])):
            a = me.attributes.new(ad, "INT", "FACE")
            a.data.foreach_set("value", [deger] * len(me.polygons))
        a = me.attributes.new("yog", "FLOAT", "FACE")
        a.data.foreach_set("value", [ob["yog"]] * len(me.polygons))
        if not ob["kendi"]:
            me.uv_layers[0].name = "UVMap"
            while len(me.uv_layers) > 1:
                me.uv_layers.remove(me.uv_layers[-1])
        if "isik" not in me.uv_layers:
            me.uv_layers.new(name="isik", do_init=False)
            k = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers["UVMap"].data.foreach_get("uv", k); me.uv_layers["isik"].data.foreach_set("uv", k)
        # katman sırası her parçada aynı olsun
        if me.uv_layers[0].name != "UVMap":
            n2 = len(me.loops) * 2
            a, b = np.zeros(n2, np.float32), np.zeros(n2, np.float32)
            me.uv_layers["UVMap"].data.foreach_get("uv", a); me.uv_layers["isik"].data.foreach_get("uv", b)
            while len(me.uv_layers):
                me.uv_layers.remove(me.uv_layers[0])
            for ad, d in (("UVMap", a), ("isik", b)):
                me.uv_layers.new(name=ad, do_init=False); me.uv_layers[ad].data.foreach_set("uv", d)
        parca.append(me)
    for ob in nesneler:
        bpy.data.objects.remove(ob)
    nesneler.clear()
    obs = []
    for me in parca:
        o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o); obs.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = "oda"
    return o


def _isik_uv(o, boy, pay):
    """İkinci UV: kendi parçalarımız açılır, hazır mobilya kendi açılımını kullanır; hepsi tek haritaya dizilir."""
    import numpy as np
    me = o.data
    me.uv_layers.active = me.uv_layers["isik"]
    n = len(me.polygons)
    kendi = np.zeros(n, np.int32); me.attributes["kendi"].data.foreach_get("value", kendi)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.context.tool_settings.mesh_select_mode = (False, False, True)
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    me.polygons.foreach_set("select", kendi == 1)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, area_weight=0.0, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    yog = np.zeros(n, np.float32); me.attributes["yog"].data.foreach_get("value", yog)
    ls = np.zeros(n, np.int32); me.polygons.foreach_get("loop_total", ls)
    uv = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers["isik"].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * np.repeat(yog, ls)[:, None]
    me.uv_layers["isik"].data.foreach_set("uv", uv.ravel())
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="AXIS_ALIGNED", scale=True, margin_method="FRACTION", margin=pay / boy, shape_method="AABB")
    bpy.ops.object.mode_set(mode="OBJECT")


def bitir(ad, isik_kur, boy=2048, ornek=64, merkez=(0, 0, 1.4), bak=None, aydinlik=None):
    """Odayı birleştirir, iki ışık haritası (gunduz, lamba) ve iki yansıma panoraması pişirir, glb ve json yazar."""
    import subprocess, time
    aydinlik = {"gunduz": 0.125, "lamba": 0.10, **(aydinlik or {})}
    t0 = time.time()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = ornek
    sc.cycles.max_bounces = 6; sc.cycles.diffuse_bounces = 5
    sc.cycles.sample_clamp_indirect = 4.0
    sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0, 0, 0)
    gecici = f"/tmp/oda/{ad}"; os.makedirs(gecici, exist_ok=True)
    o = _birlestir()
    print("BIRLESTI %d yüz %.0fs" % (len(o.data.polygons), time.time() - t0))
    # camlar ışığı kesmez, haritaya girmez: ayrı nesne
    cam_i = [i for i, m in enumerate(o.data.materials) if TANIM.get(m.name, {}).get("tur") in ("cam", "gokyuzu")]
    cam = None
    if cam_i:
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
        for p in o.data.polygons:
            p.select = p.material_index in cam_i
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="SELECTED"); bpy.ops.object.mode_set(mode="OBJECT")
        cam = [x for x in bpy.context.selected_objects if x is not o][0]
        cam.visible_shadow = cam.visible_diffuse = cam.visible_glossy = False
        for i, m in enumerate(cam.data.materials):
            t = TANIM[m.name]["tur"]
            b = m.node_tree.nodes["Principled BSDF"]
            if t == "cam":
                b.inputs["Alpha"].default_value = 0.04
            elif t == "gokyuzu":
                k = b.inputs["Base Color"].links[0].from_socket
                m.node_tree.links.new(k, b.inputs["Emission Color"]); b.inputs["Base Color"].default_value = (0, 0, 0, 1)
                m.node_tree.links.remove(b.inputs["Base Color"].links[0])
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    _isik_uv(o, boy, 2)
    print("UV %.0fs" % (time.time() - t0))
    isiklar = isik_kur()  # {"gunduz": [...nesne], "lamba": [...]}; malzeme ışımaları: isik_malz
    im = bpy.data.images.new("pisir", boy, boy, float_buffer=True, alpha=False)
    im.colorspace_settings.name = "Non-Color"
    for m in o.data.materials:
        nt = m.node_tree
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = im
        u = nt.nodes.new("ShaderNodeUVMap"); u.uv_map = "isik"; nt.links.new(u.outputs[0], t.inputs[0])
        for n in nt.nodes:
            n.select = n == t
        nt.nodes.active = t
    bk = sc.render.bake
    bk.use_pass_direct = bk.use_pass_indirect = True; bk.use_pass_color = False
    bk.margin = 4; bk.use_clear = True
    for tur in ("gunduz", "lamba"):
        for k, l in isiklar.items():
            for x in l:
                x.hide_render = k != tur
        for m in (list(o.data.materials) + (list(cam.data.materials) if cam else [])):
            T = TANIM.get(m.name, {})
            if T.get("tur") == "isik":
                m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = T["isik"] if tur == "lamba" else 0.0
            if T.get("tur") == "gokyuzu":
                m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 2.5 if tur == "gunduz" else 0.0
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.bake(type="DIFFUSE", uv_layer="isik")
        im.filepath_raw = f"{gecici}/{tur}.exr"; im.file_format = "OPEN_EXR"; im.save()
        # yansıma panoraması
        c = bpy.data.cameras.new("pan"); c.type = "PANO"; c.panorama_type = "EQUIRECTANGULAR"
        co = bpy.data.objects.new("pan", c); co.location = merkez; co.rotation_euler = (math.pi / 2, 0, 0)
        sc.collection.objects.link(co); sc.camera = co
        sc.render.resolution_x, sc.render.resolution_y = 512, 256
        sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
        sc.render.image_settings.file_format = "OPEN_EXR"
        sc.render.filepath = f"{gecici}/{tur}_pan.exr"
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(co)
        print("PISTI %s %.0fs" % (tur, time.time() - t0))
    if bak:  # Blender'dan deneme görüntüsü
        for l in isiklar.values():
            for x in l:
                x.hide_render = False
        c = bpy.data.cameras.new("k"); c.lens = 30; co = bpy.data.objects.new("k", c); co.location, co.rotation_euler = bak
        sc.collection.objects.link(co); sc.camera = co
        sc.render.resolution_x, sc.render.resolution_y = 1280, 720; sc.render.image_settings.file_format = "PNG"; sc.render.filepath = f"{gecici}/bak.png"; sc.cycles.samples = 48
        bpy.ops.render.render(write_still=True)
    # gruplara ayır ve dışa aktar
    for m in o.data.materials:
        for n in list(m.node_tree.nodes):
            if n.type not in ("OUTPUT_MATERIAL", "BSDF_PRINCIPLED"):
                m.node_tree.nodes.remove(n)
    grupadi = ["sabit", "on", "arka", "sol", "sag", "tavan"]
    cikan = []
    for kaynak, ek in ((o, ""), (cam, "_cam")):
        if kaynak is None:
            continue
        for gi, gn in enumerate(grupadi):
            me = kaynak.data.copy()
            bm = bmesh.new(); bm.from_mesh(me)
            k = bm.faces.layers.int["grup"]
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[k] != gi], context="FACES")
            if not bm.faces:
                bm.free(); continue
            bm.to_mesh(me); bm.free()
            kul = sorted({p.material_index for p in me.polygons})
            esle = {a: b for b, a in enumerate(kul)}
            mats = [me.materials[i] for i in kul]
            idx = [esle[p.material_index] for p in me.polygons]
            me.materials.clear()
            for m in mats:
                me.materials.append(m)
            me.polygons.foreach_set("material_index", idx)
            for a in ("grup", "kendi", "yog"):
                if a in me.attributes:
                    me.attributes.remove(me.attributes[a])
            x = bpy.data.objects.new(gn + ek, me); sc.collection.objects.link(x); cikan.append(x)
    bpy.ops.object.select_all(action="DESELECT")
    for x in cikan:
        x.select_set(True)
    hedef = os.path.join(KOK, "assets", "oda"); os.makedirs(hedef, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=f"{hedef}/{ad}.glb", use_selection=True, export_format="GLB", export_image_format="NONE", export_yup=True,
                              export_texcoords=True, export_normals=True, export_tangents=False, export_materials="EXPORT", export_animations=False, export_apply=False)
    kul = {m.name for x in cikan for m in x.data.materials}
    json.dump({"malzeme": {k: v for k, v in TANIM.items() if k in kul}, "carpisma": CARPISMA, "merkez": list(merkez), "aydinlik": aydinlik}, open(f"{gecici}/bilgi.json", "w"))
    subprocess.check_call(["python3", os.path.join(KOK, "tools", "isik_haritasi.py"), gecici, f"{hedef}/{ad}", next(os.path.join(k, "bpy", "lib") for k in sys.path if os.path.exists(os.path.join(k, "bpy", "lib", "libOpenImageDenoise.so.2")))])
    print("BITTI %s %.0fs" % (ad, time.time() - t0))


def alan_isigi(konum, don, gen, yuk, guc, renk="#FFFFFF", tur="RECTANGLE", yayilma=math.pi):
    l = bpy.data.lights.new("a", "AREA"); l.shape = tur; l.size, l.size_y = gen, yuk; l.energy = guc; l.color = hexrenk(renk); l.spread = yayilma
    o = bpy.data.objects.new("a", l); o.location = konum; o.rotation_euler = don
    bpy.context.scene.collection.objects.link(o)
    return o


def nokta_isigi(konum, guc, renk="#FFFFFF", r=0.05, acik=None):
    l = bpy.data.lights.new("n", "SPOT" if acik else "POINT"); l.energy = guc; l.color = hexrenk(renk); l.shadow_soft_size = r
    if acik:
        l.spot_size = acik; l.spot_blend = 0.5
    o = bpy.data.objects.new("n", l); o.location = konum
    bpy.context.scene.collection.objects.link(o)
    return o


def pencere_isiklari(guc_gok=220, gunes=None, gunes_guc=5.0, gok="#BFD6F2", gunes_renk="#FFE2B8"):
    """Her pencereye gök ışığı; gunes: (x, y, z) yönünden gelen güneş."""
    out = []
    for d, u0, u1, v0, v1 in PENCERELER:
        p = d.nokta((u0 + u1) / 2, (v0 + v1) / 2, -0.02)
        n = d.n
        q = Vector(n).to_track_quat("-Z", "Z").to_euler()
        out.append(alan_isigi(p, q, u1 - u0 - 0.1, v1 - v0 - 0.1, guc_gok * (u1 - u0) * (v1 - v0) / 2, gok))
    if gunes:
        l = bpy.data.lights.new("g", "SUN"); l.energy = gunes_guc; l.angle = math.radians(1.2); l.color = hexrenk(gunes_renk)
        o = bpy.data.objects.new("g", l); o.rotation_euler = Vector([-c for c in gunes]).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.collection.objects.link(o); out.append(o)
    return out
