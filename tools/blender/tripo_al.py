"""Tripo 3D'den inen modelleri oyuna hazırlar.

  bpy'li python tools/blender/tripo_al.py tools/tripo/sorgu.json GİRDİ_KLASÖRÜ [ad ...]

GİRDİ_KLASÖRÜ/<ad>.glb (ya da .fbx) okunur. Model gerçek ölçüsüne getirilir, tabanı yere oturur, üçgen sayısı
telefonun kaldıracağı kadar azaltılır; ayrıntılı halinin kabartısı normal haritasına pişirilir. Sonuç
$MOBILYA/tripo.<ad>/ altına, odalib.mobilya("tripo.<ad>", ...) ile konacak biçimde yazılır.
Tripo'nun GLB'si meshopt ile sıkışık gelir; Blender bunu açamadığı için önce npm'deki gltfpack ile açılır (npx gerekir).
"""
import bpy, bmesh, json, math, os, struct, subprocess, sys, tempfile
import numpy as np
from mathutils import Matrix, Vector

MOB = os.environ.get("MOBILYA", "/tmp/mob")


def acik_glb(yol):
    """Sıkışık (EXT_meshopt_compression) GLB'yi açar; sıkışık değilse dosyanın kendisini verir."""
    with open(yol, "rb") as f:
        bas = f.read(20)
        tanim = json.loads(f.read(struct.unpack("<I", bas[12:16])[0]))
    if "EXT_meshopt_compression" not in tanim.get("extensionsUsed", []):
        return yol
    cikti = os.path.join(tempfile.mkdtemp(), os.path.basename(yol))
    subprocess.run(["npx", "-y", "gltfpack@1.3.0", "-i", os.path.abspath(yol), "-o", cikti, "-noq"], check=True)
    return cikti


def oku(yol):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if yol.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=yol)
    else:
        bpy.ops.import_scene.gltf(filepath=acik_glb(yol))
    ag = [o for o in bpy.data.objects if o.type == "MESH"]
    if not ag:
        raise SystemExit("%s: içinde ağ yok" % yol)
    bpy.ops.object.select_all(action="DESELECT")
    for o in ag:
        m = o.matrix_world.copy()
        o.parent = None
        o.data = o.data.copy()
        o.data.transform(m)
        o.matrix_world = Matrix()
        o.select_set(True)
    bpy.context.view_layer.objects.active = ag[0]
    if len(ag) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    for x in list(bpy.data.objects):
        if x != o:
            bpy.data.objects.remove(x)
    return o


def sinir(me):
    k = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", k)
    k = k.reshape(-1, 3)
    return k, Vector(map(float, k.min(0))), Vector(map(float, k.max(0)))


def kirp(me, kutular):
    """Modelin fazlalıklarını siler. Kutu: modelin sınır kutusuna oranla [x0, x1, y0, y1, z0, z1]."""
    k, mn, mx = sinir(me)
    k = (k - np.array(mn)) / np.array(mx - mn)
    b = bmesh.new()
    b.from_mesh(me)
    b.verts.ensure_lookup_table()
    icinde = np.zeros(len(k), bool)
    for t in kutular:
        t = np.array(t).reshape(3, 2)
        icinde |= ((k >= t[:, 0]) & (k <= t[:, 1])).all(1)
    bmesh.ops.delete(b, geom=[b.verts[i] for i in np.flatnonzero(icinde)], context="VERTS")
    b.to_mesh(me)
    b.free()


def olcekle(o, t):
    """Gerçek ölçü, önü +y, tabanı z=0'da ve ortası sıfırda. Alanların anlamı tools/tripo/*.json başında yazar."""
    me, boy = o.data, t["boy"]
    if t.get("yatir"):
        me.transform(Matrix.Rotation(-math.pi / 2, 4, "Y"))
    me.transform(Matrix.Rotation(math.radians(t["don"]), 4, "Z"))
    if t.get("sil"):
        kirp(me, t["sil"])
    _, mn, mx = sinir(me)
    en = mx - mn
    s = Vector([boy[i] / en[i] for i in range(3)]) if len(boy) == 3 else Vector([boy[1] / en["xyz".index(boy[0])]] * 3)
    me.transform(Matrix.Diagonal(s).to_4x4() @ Matrix.Translation(-Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))))
    return Vector([en[i] * s[i] for i in range(3)])


def ucgen(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def doku_bul(mt, giris):
    """Malzemenin bir girişine bağlı resmi bulur (araya giren düğümlerin arkasına bakar)."""
    b = next((n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if b is None or not b.inputs[giris].is_linked:
        return None
    sira = [b.inputs[giris].links[0].from_node]
    while sira:
        n = sira.pop()
        if n.type == "TEX_IMAGE":
            return n.image
        sira += [l.from_node for i in n.inputs for l in i.links]
    return None


def hazirla(ad, t, girdi):
    yol = next((os.path.join(girdi, ad + u) for u in (".glb", ".fbx") if os.path.exists(os.path.join(girdi, ad + u))), None)
    if yol is None:
        print("TRIPO %s: dosya yok, atlandı" % ad)
        return
    yuksek = oku(yol)
    olcu = olcekle(yuksek, t)
    once = ucgen(yuksek)
    mt = [m for m in yuksek.data.materials if m]
    if len(mt) != 1:
        raise SystemExit("%s: tek malzeme bekleniyordu, %d var" % (ad, len(mt)))
    mt = mt[0]
    resimler = {a: doku_bul(mt, g) for a, g in (("renk", "Base Color"), ("orm", "Roughness"), ("normal", "Normal"))}

    alcak = yuksek.copy()
    alcak.data = yuksek.data.copy()
    bpy.context.scene.collection.objects.link(alcak)
    bpy.ops.object.select_all(action="DESELECT")
    alcak.select_set(True)
    bpy.context.view_layer.objects.active = alcak
    # Dikiş yerlerinde ayrı duran noktalar birleşsin ki sadeleştirme delik açmasın (doku koordinatı köşelerde durur)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=max(olcu) * 1e-5)
    bpy.ops.object.mode_set(mode="OBJECT")
    if once > t["ucgen"]:
        d = alcak.modifiers.new("d", "DECIMATE")
        d.ratio = t["ucgen"] / ucgen(alcak)
        bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))

    klasor = os.path.join(MOB, "tripo." + ad)
    os.makedirs(klasor, exist_ok=True)
    bilgi = {"n": "tripo_" + ad, "c": [1, 1, 1, 1], "r": 0.7, "m": 0, "a": "OPAQUE"}
    for a in ("renk", "orm"):
        if resimler[a]:
            bilgi[a] = "0_%s.png" % a
            kaydet(resimler[a], os.path.join(klasor, bilgi[a]), t["doku"])
    if resimler["orm"]:
        px = resimler["orm"].pixels[2::4]
        bilgi["m"] = t.get("metal", 1 if sum(px) / len(px) > 0.5 else 0)
    bilgi["normal"] = "0_normal.png"
    kabarti(yuksek, alcak, mt, os.path.join(klasor, bilgi["normal"]), t["doku"], max(olcu))

    bpy.data.objects.remove(yuksek)
    sade = bpy.data.materials.new(bilgi["n"])
    alcak.data.materials.clear()
    alcak.data.materials.append(sade)
    alcak.name = ad
    bpy.ops.export_scene.gltf(filepath=os.path.join(klasor, "m.glb"), export_materials="EXPORT", export_animations=False)
    json.dump([bilgi], open(os.path.join(klasor, "bilgi.json"), "w"))
    print("TRIPO %s: %d -> %d üçgen, %.2f x %.2f x %.2f m, metal %d" % (ad, once, ucgen(alcak), *olcu, bilgi["m"]))


def kaydet(im, yol, boy):
    k = im.copy()
    k.scale(boy, boy)
    k.filepath_raw, k.file_format = yol, "PNG"
    k.save()


def kabarti(yuksek, alcak, mt, yol, boy, en):
    """Ayrıntılı modelin kabartısını sade modelin normal haritasına pişirir."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 4
    im = bpy.data.images.new("kabarti", boy, boy, is_data=True)
    hedef = bpy.data.materials.new("hedef")
    hedef.use_nodes = True
    n = hedef.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = im
    hedef.node_tree.nodes.active = n
    alcak.data.materials.clear()
    alcak.data.materials.append(hedef)
    bpy.ops.object.select_all(action="DESELECT")
    yuksek.select_set(True)
    alcak.select_set(True)
    bpy.context.view_layer.objects.active = alcak
    b = sc.render.bake
    b.use_selected_to_active, b.cage_extrusion, b.max_ray_distance, b.margin = True, en * 0.02, en * 0.05, 8
    bpy.ops.object.bake(type="NORMAL")
    im.filepath_raw, im.file_format = yol, "PNG"
    im.save()


if __name__ == "__main__":
    tanim = json.load(open(sys.argv[1], encoding="utf-8"))["esyalar"]
    for ad in sys.argv[3:] or tanim:
        hazirla(ad, tanim[ad], sys.argv[2])
