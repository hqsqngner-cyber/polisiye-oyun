"""Kişilerin tarifi: yaş, beden, yüz ayrıntısı, saç, kıyafet, renk (tools/kisi_uret.py okur).

"yuz" anahtarları MakeHuman hedef adlarıdır; "*" iki yanı (l ve r), "ifade/...@..." yüz ifadesini anlatır.
"kiyafet": ad = MakeHuman kıyafeti; "ust", "alt" ve "ozel" yamaları boyar (yazılmayan yama asıl dokusunda kalır).
Renk yazısı kumaşın gri dokusunu (dye) boyar; ("solid", renk) deseni de siler.
"""

# Akdeniz yüzü için ortak küçük eğilimler; her kişi üstüne kendi ayrıntısını ekler
_E = {"nose/nose-hump-incr": 0.30, "nose/nose-scale-vert-incr": 0.15, "ifade/mouth-corner-puller": 0.10, "ifade/eyebrows-@-up": 0.25, "eyes/*-eye-scale-incr": 0.18}
_K = {"nose/nose-hump-incr": 0.12, "ifade/mouth-corner-puller": 0.22, "ifade/eyebrows-@-up": 0.18, "eyes/*-eye-scale-incr": 0.30,
      "ifade/eye-@-opened-up": 0.12, "mouth/mouth-scale-horiz-incr": 0.05}



KISILER = {
    # Oyuncu: Başkomiser. Kırklarında, şakakları kırlaşmış, haki ceket, kot pantolon.
    "baskomiser": dict(
        cins="male", yas=46, kas=0.60, kilo=0.56, boy=0.58, ten="#C08E6C", sac="short04", sac_renk="#3A322C", kas_bicim="eyebrow010",
        sakal=0.50, biyik=0.55, sakal_renk="#3A332E", goz="darkbrown", ayakkabi="shoes02",
        kiyafet=dict(ad="male_casualsuit05", ust="#54493C", alt=None, ic=("solid", "#AEB9C6")),
        yuz={**_E, "chin/chin-width-incr": 0.30, "head/head-rectangular": 0.40, "cheek/*-cheek-bones-incr": 0.25,
             "eyebrows/eyebrows-trans-down": 0.25, "head/head-age-incr": 0.20}),
    "murat": dict(  # sert, iri, siyah saçlı; bordo gömlek
        cins="male", yas=36, kas=0.80, kilo=0.60, boy=0.66, ten="#B98663", sac="short01", sac_renk="#17120F", kas_bicim="eyebrow012",
        sakal=0.62, biyik=0.6, sakal_renk="#1A1512", goz="blackbrown", ayakkabi="shoes04",
        kiyafet=dict(ad="male_casualsuit01", ust="#6E2A2A", alt=None),
        yuz={**_E, "nose/nose-hump-incr": 0.55, "nose/nose-scale-horiz-incr": 0.3, "head/head-square": 0.5, "chin/chin-prominent-incr": 0.4,
             "eyebrows/eyebrows-trans-down": 0.4, "ifade/mouth-corner-puller": 0.0}),
    "leyla": dict(  # dikkatli; lacivert ceketli takım, topuz
        cins="female", yas=34, kas=0.52, kilo=0.44, boy=0.55, ten="#D2A184", sac="rehmanpolanski_hair_bun_brown", sac_renk="#33221A",
        kas_bicim="eyebrow006", goz="brown", ayakkabi="shoes03",
        kiyafet=dict(ad="toigo_female_double-breasted_suit", ust="#2B3A55", alt="#2B3A55", dokuma=0.10),
        yuz={**_K, "head/head-oval": 0.5, "cheek/*-cheek-bones-incr": 0.35, "chin/chin-width-decr": 0.25}),
    "baris": dict(  # yumuşak, gözlemci; yeşil kot gömlek
        cins="male", yas=31, kas=0.50, kilo=0.50, boy=0.54, ten="#C99572", sac="short02", sac_renk="#3A271B", kas_bicim="eyebrow001",
        sakal=0.34, biyik=0.36, goz="brownlight", ayakkabi="shoes01",
        kiyafet=dict(ad="male_casualsuit01", ust="#3E6B5C", alt="#7C7566"),
        yuz={**_E, "head/head-oval": 0.4, "ifade/mouth-corner-puller": 0.30, "nose/nose-hump-incr": 0.2}),
    "selin": dict(  # adli tıp; açık renk gömlek, at kuyruğu
        cins="female", yas=30, kas=0.50, kilo=0.42, boy=0.52, ten="#DDB093", sac="ponytail01", sac_renk="#6A4529", kas_bicim="eyebrow006",
        goz="brownlight", ayakkabi="shoes03",
        kiyafet=dict(ad="male_casualsuit05", ust="#E2E5E6", alt="#3C4654", ic=("solid", "#7FA3B8")),
        yuz={**_K, "head/head-round": 0.3, "nose/nose-point-up": 0.25}),
    "emre": dict(  # çırak, 19 yaşında, ince; unlu sarı tişört
        cins="male", yas=20, kas=0.42, kilo=0.34, boy=0.50, ten="#CF9C7A", sac="culturalibre_hair_02", sac_renk="#241A15", kas_bicim="eyebrow001",
        sakal=0.0, biyik=0.10, goz="brown", ayakkabi="shoes06",
        kiyafet=dict(ad="male_casualsuit04", ust=("solid", "#C9A447"), alt=None),
        yuz={**_E, "head/head-oval": 0.5, "nose/nose-hump-incr": 0.15, "ifade/eyebrows-@-inner-up": 0.35, "ifade/mouth-corner-puller": 0.0}),
    "selim": dict(  # ortak, kayınbirader; gri takım, kravat
        cins="male", yas=44, kas=0.50, kilo=0.66, boy=0.52, ten="#C48F6E", sac="short04", sac_renk="#3B332E", kas_bicim="eyebrow010",
        sakal=0.20, biyik=0.24, goz="brown", ayakkabi="shoes04",
        kiyafet=dict(ad="toigo_male_double-breasted_suit", ust="#5B6068", alt="#5B6068"),
        yuz={**_E, "head/head-fat-incr": 0.45, "neck/neck-double-incr": 0.35, "nose/nose-volume-incr": 0.35, "eyes/*-eye-bag-incr": 0.5}),
    "hulya": dict(  # yan dükkân sahibi, 50'lerinde; mor gömlek, koyu etek
        cins="female", yas=52, kas=0.45, kilo=0.64, boy=0.44, ten="#CC9A7C", sac="toigo_inverted_bob", sac_renk="#6B3F26", kas_bicim="eyebrow006",
        goz="brown", ayakkabi="shoes03",
        corap="#2A2322", kiyafet=dict(ad="female_elegantsuit01", ust=("solid", "#7E5488"), alt="#2E3138"),
        yuz={**_K, "head/head-round": 0.4, "head/head-fat-incr": 0.3, "eyebrows/eyebrows-angle-down": 0.2}),
    "riza": dict(  # temizlik işçisi, 58; turuncu tulum, kır saç, bıyık
        cins="male", yas=59, kas=0.46, kilo=0.46, boy=0.44, ten="#A87754", sac="short02", sac_renk="#5C5752", kas_bicim="eyebrow012",
        sakal=0.36, biyik=1.0, sakal_renk="#625C56", goz="brown", ayakkabi="shoes02",
        kiyafet=dict(ad="male_worksuit01", ust="#D9711E", alt="#D9711E", ana="#5C8AD8", ic=("solid", "#4E5357")),
        yuz={**_E, "head/head-age-incr": 0.4, "nose/nose-hump-incr": 0.6, "cheek/*-cheek-volume-decr": 0.5, "eyes/*-eye-bag-incr": 0.6}),
    "burak": dict(  # spor salonu; kaslı, mavi tişört, açık kumral
        cins="male", yas=22, kas=0.88, kilo=0.52, boy=0.62, ten="#D3A282", sac="short01", sac_renk="#6E4C2E", kas_bicim="eyebrow001",
        sakal=0.16, biyik=0.14, goz="green", ayakkabi="shoes05",
        kiyafet=dict(ad="male_casualsuit04", ust=("solid", "#2B6CA3"), alt="#3A3D44"),
        yuz={**_E, "head/head-square": 0.35, "nose/nose-hump-incr": 0.1, "chin/chin-width-incr": 0.35}),
    "sevgi": dict(  # Nuri'nin eşi; yasta, siyahlar içinde
        cins="female", yas=43, kas=0.46, kilo=0.52, boy=0.48, ten="#CFA083", sac="long01", sac_renk="#1D1614", kas_bicim="eyebrow006",
        goz="darkbrown", ayakkabi="shoes03",
        corap="#2A2322", kiyafet=dict(ad="female_elegantsuit01", ust=("solid", "#26262A"), alt="#202024"),
        yuz={**_K, "ifade/eyebrows-@-inner-up": 0.6, "ifade/mouth-corner-puller": -0.10, "ifade/eyebrows-@-up": 0.0, "ifade/eye-@-opened-up": 0.0,
             "eyes/*-eye-bag-incr": 0.7}),
    "cengiz": dict(  # tefeci; siyah takım, arkaya taranmış saç, bıyık
        cins="male", yas=50, kas=0.60, kilo=0.68, boy=0.56, ten="#B17E5C", sac="short04", sac_renk="#17120F", kas_bicim="eyebrow012",
        sakal=0.18, biyik=1.0, sakal_renk="#1A1512", goz="blackbrown", ayakkabi="shoes04",
        kiyafet=dict(ad="male_elegantsuit01", ust="#3A2224", alt="#26262A"),
        yuz={**_E, "head/head-square": 0.4, "head/head-fat-incr": 0.35, "neck/neck-double-incr": 0.4, "nose/nose-hump-incr": 0.7,
             "ifade/eyebrows-@-down": 0.35, "ifade/mouth-corner-puller": 0.1}),
    "kemal": dict(  # eczacı, 60'larında; beyaz ceket, ak saç
        cins="male", yas=63, kas=0.42, kilo=0.50, boy=0.48, ten="#CF9F80", sac="short02", sac_renk="#827D76", kas_bicim="eyebrow010",
        sakal=0.10, biyik=0.95, sakal_renk="#9A958D", goz="grey", ayakkabi="shoes01",
        kiyafet=dict(ad="male_casualsuit05", ust="#E9EAE8", alt="#5A5C62", ic=("solid", "#8FA9C4")),
        yuz={**_E, "head/head-oval": 0.4, "head/head-age-incr": 0.3, "ifade/mouth-corner-puller": 0.25}),
    "savci": dict(  # Savcı Nermin Aksoy; siyah etekli takım, toplu saç
        cins="female", yas=48, kas=0.48, kilo=0.48, boy=0.56, ten="#D6A88B", sac="toigo_blunt_bob", sac_renk="#241A17", kas_bicim="eyebrow006",
        goz="brown", ayakkabi="shoes03",
        corap="#2A2322", kiyafet=dict(ad="toigo_female_suit", ust="#2A323E", alt="#2A323E"),
        yuz={**_K, "head/head-oval": 0.3, "cheek/*-cheek-bones-incr": 0.4, "ifade/mouth-corner-puller": 0.05, "chin/chin-prominent-incr": 0.2}),
    # Üniformalı polis: büro önü, olay yeri
    "polis": dict(
        cins="male", yas=29, kas=0.64, kilo=0.48, boy=0.60, ten="#C8956F", sac="short01", sac_renk="#1E1714", kas_bicim="eyebrow010",
        sakal=0.18, biyik=0.18, goz="darkbrown", ayakkabi="shoes02",
        kiyafet=dict(ad="male_casualsuit01", ust="#24324C", alt=("solid", "#1B2538")), yuz={**_E}),
}

# Şehir halkı: sade beden, küçük doku. Ayrıntı azdır ama uzaktan aynı gerçekçiliktedir.
_H = [
    # ad, cins, yaş, kas, kilo, boy, ten, saç, saç rengi, kıyafet, üst, alt, iç, ayakkabı, sakal, bıyık
    ("h_e1", "male", 27, .55, .45, .60, "#C99673", "short02", "#1E1714", "male_casualsuit03", ("solid", "#56687E"), None, None, "shoes06", .3, .3),
    ("h_e2", "male", 41, .55, .62, .50, "#BD8A67", "short02", "#2B1F18", "male_casualsuit03", ("solid", "#8C9499"), "#3B4048", None, "shoes01", .5, .5),
    ("h_e3", "male", 66, .40, .56, .42, "#C39272", "short02", "#837E77", "male_casualsuit05", "#6B6F5E", "#56524B", ("solid", "#B9B4A6"), "shoes04", .15, 1.0),
    ("h_e4", "male", 23, .52, .38, .56, "#D2A07F", "culturalibre_hair_02", "#3A281C", "male_casualsuit04", ("solid", "#33373D"), None, None, "shoes05", .1, .1),
    ("h_e5", "male", 38, .50, .55, .55, "#C4906C", "short04", "#221914", "toigo_male_double-breasted_suit", "#4B5668", "#4B5668", None, "shoes04", .2, .2),
    ("h_e6", "male", 55, .48, .72, .46, "#B78561", "short04", "#5B544D", "male_casualsuit03", ("solid", "#C9C4B4"), "#4E5560", None, "shoes01", .3, .9),
    ("h_e7", "male", 33, .62, .50, .62, "#C08C69", "short04", "#14100E", "male_casualsuit04", ("solid", "#6D3B34"), "#5F6B7C", None, "shoes06", .6, .6),
    ("h_e8", "male", 48, .55, .60, .50, "#B27F5C", "short02", "#3B322C", "male_worksuit01", "#3E5C86", "#3E5C86", ("solid", "#8A8D90"), "shoes02", .4, .7),
    ("h_e9", "male", 35, .55, .50, .54, "#C89570", "short02", "#2A1E17", "male_casualsuit05", "#2F3B4C", None, ("solid", "#C7C2B8"), "shoes01", .4, .4),
    ("h_k1", "female", 26, .50, .42, .52, "#D9AB8E", "long01", "#3A2519", "female_casualsuit01", ("solid", "#A8503C"), None, None, "shoes06", 0, 0),
    ("h_k2", "female", 39, .46, .55, .48, "#CFA083", "toigo_inverted_bob", "#5A3622", "female_elegantsuit01", ("solid", "#D9D3C4"), "#5B4A3F", None, "shoes03", 0, 0),
    ("h_k3", "female", 61, .42, .66, .38, "#C89877", "rehmanpolanski_hair_bun_brown", "#7E766E", "toigo_female_double-breasted_suit", "#5E5366", "#3C3840", None, "shoes03", 0, 0),
    ("h_k4", "female", 22, .50, .38, .56, "#DDB396", "ponytail01", "#5B3A22", "female_casualsuit01", ("solid", "#4C7A72"), "#2F3238", None, "shoes05", 0, 0),
    ("h_k5", "female", 33, .48, .46, .54, "#D3A486", "toigo_blunt_bob", "#1F1613", "toigo_female_double-breasted_suit", "#7A3F3F", "#2C2C31", None, "shoes03", 0, 0),
    ("h_k6", "female", 47, .44, .60, .44, "#CB9B7C", "toigo_inverted_bob", "#6A4128", "male_casualsuit05", "#7C6A55", "#4A4E57", ("solid", "#D8CFC0"), "shoes01", 0, 0),
]
for (_ad, _c, _y, _ks, _kl, _b, _t, _s, _sr, _ky, _u, _a, _i, _ay, _sk, _by) in _H:
    KISILER[_ad] = dict(
        kalabalik=True, cins=_c, yas=_y, kas=_ks, kilo=_kl, boy=_b, ten=_t, sac=_s, sac_renk=_sr, sakal=_sk, biyik=_by, ayakkabi=_ay,
        kas_bicim="eyebrow010" if _c == "male" else "eyebrow006", corap="#2A2322" if _ky == "female_elegantsuit01" else None, kiyafet=dict(ad=_ky, ust=_u, alt=_a, ic=_i, **({"ana": "#5C8AD8"} if _ky == "male_worksuit01" else {})), yuz=dict(_E if _c == "male" else _K))
