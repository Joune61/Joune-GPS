"""Joune_GPS.luau dosyasını değiştirmeden, oyunsuz çalıştıran sahte VISE.

Betiğin kullandığı oyun işlevlerini taklit eder; araç verilen rota üzerinde sabit hızla sürülür.
Gereken: pip install lupa
"""
import math
import pathlib
import struct

from lupa import luajit21 as lua

BETIK = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "Joune_GPS.luau"
KOPRU = """
buffer = { create = PY.create, fill = PY.fill, writei32 = PY.yaz, readf32 = PY.oku }
vise = {
    log = PY.log,
    native = { call = PY.call, available = function() return true end, handle_valid = function(h) return h ~= nil end },
    storage = { get = function() return nil end, set = function() end },
    audio = { play_at = PY.cal, playing = PY.caliyor, stop = PY.dur },
    input = { just_pressed = PY.tus },
    perf = { now_ms = PY.simdi },
    ui = { on_hud = function() end },
    on_unload = function() end,
    on_tick = function(f) TICK = f end,
}
"""


class Oyun:
    def __init__(self, ek_lua=""):
        """ek_lua: betikten önce çalışır; bir VISE işlevini bozuk davrandırmak için."""
        self.konum, self.hiz, self.aracta = (0.0, 0.0, 0.0), 0.0, True
        self.rota, self.kalan = None, 0.0
        self.yuva = 0  # rotanın bulunduğu GPS yuvası: 0 oyuncunun işareti, 1 görev, 2 ve üstü modlar
        self.yol_mu = lambda x, y, z: abs(x) <= 5
        self.saat = 0.0  # oyun içinde geçen süre
        self.duvar = 0.0  # gerçek saat; oyun duraklatılınca yalnızca bu ilerler
        self.soylenen = []  # (cümle, o andaki konum)
        self.gunluk, self.tuslar, self.ses_sonu = [], set(), -1.0
        tamponlar = []

        def olustur(n):
            tamponlar.append(bytearray(n))
            return len(tamponlar) - 1

        def doldur(t, _bas, deger):
            tamponlar[int(t)][:] = bytes([int(deger)]) * len(tamponlar[int(t)])

        def call(ad, _imza, *a):
            ad = ad.split("::")[1]
            if ad == "PLAYER_PED_ID": return "oyuncu"
            if ad == "IS_PED_IN_ANY_VEHICLE": return self.aracta
            if ad == "GET_VEHICLE_PED_IS_USING": return "araç"
            if ad == "GET_ENTITY_MODEL": return 7
            if "IS_THIS_MODEL" in ad: return False
            if ad == "GET_ENTITY_COORDS": return self.konum
            if ad == "GET_ENTITY_SPEED": return self.hiz
            if ad == "_HAS_ROUTE_IN_GPS_SLOT": return self.rota is not None and a[0] == self.yuva
            if ad == "_GET_POINTS_COUNT_OF_ROUTE_IN_GPS_SLOT": return len(self.rota)
            if ad == "_GET_ROUTE_LENGTH_IN_GPS_SLOT": return self.kalan
            if ad == "_GET_POINT_OF_ROUTE_IN_GPS_SLOT":
                sira = struct.unpack_from("<i", tamponlar[int(a[1])])[0]
                if sira >= len(self.rota): return False
                struct.pack_into("<fff", tamponlar[int(a[2])], 0, *self.rota[sira])
                return True
            if ad == "IS_POINT_ON_ROAD": return bool(self.yol_mu(*a))
            raise RuntimeError("bilinmeyen işlev: " + ad)

        def cal(dosya, *_):
            self.ses_sonu = self.saat + sure(dosya)
            self.soylenen.append((dosya.split("/")[-1][:-4], self.konum))
            return 1

        L = lua.LuaRuntime(unpack_returned_tuples=True)
        L.globals().PY = L.table_from({
            "create": olustur, "fill": doldur, "call": call, "cal": cal, "log": self.gunluk.append,
            "yaz": lambda t, k, v: struct.pack_into("<i", tamponlar[int(t)], int(k), int(v)),
            "oku": lambda t, k: struct.unpack_from("<f", tamponlar[int(t)], int(k))[0],
            "caliyor": lambda _: self.saat < self.ses_sonu,
            "dur": lambda _: setattr(self, "ses_sonu", -1.0),
            "tus": lambda t: t in self.tuslar,
            "simdi": lambda: self.duvar * 1000,
        })
        L.execute(KOPRU + ek_lua)
        L.execute(BETIK.read_text(encoding="utf-8"))
        self.tick = L.globals().TICK
        self.bekle(9)  # betik ilk 8 saniye bekler

    def adim(self, sure=0.1):
        self.tick(sure)
        self.saat += sure
        self.duvar += sure

    def bekle(self, saniye):
        for _ in range(round(saniye * 10)): self.adim()

    def duraklat(self, saniye): self.duvar += saniye

    def bas(self, tus):
        self.tuslar = {tus}
        self.adim()
        self.tuslar = set()

    def sur(self, yol, hiz, bitis=None):
        gidilen, toplam = 0.0, uzunluk(yol)
        while gidilen < (bitis or toplam):
            self.konum, self.hiz = nokta(yol, gidilen), hiz
            self.rota, self.kalan = kalan_yol(yol, gidilen), toplam - gidilen
            self.adim()
            gidilen += hiz * 0.1

    def cumleler(self): return [c for c, _ in self.soylenen]


def sure(dosya):
    """Ses dosyasının gerçek süresi (16 bit, tek kanal, 44100 Hz)."""
    return (BETIK.parent / dosya).stat().st_size / 88200


def uzunluk(yol): return sum(math.dist(a, b) for a, b in zip(yol, yol[1:]))


def nokta(yol, metre):
    for a, b in zip(yol, yol[1:]):
        boy = math.dist(a, b)
        if metre <= boy: return tuple(p + (q - p) * metre / boy for p, q in zip(a, b))
        metre -= boy
    return yol[-1]


def kalan_yol(yol, metre):
    cikan, gidilen = [nokta(yol, metre)], 0.0
    for a, b in zip(yol, yol[1:]):
        gidilen += math.dist(a, b)
        if gidilen > metre + 0.1: cikan.append(b)
    return cikan


def ciz(*koseler, aralik=20, z=0.0):
    """Köşeleri verilen yolu, oyundaki gibi sık noktalı rotaya çevirir."""
    yol = [(*map(float, koseler[0]), z)]
    for a, b in zip(koseler, koseler[1:]):
        adet = max(1, round(math.dist(a, b) / aralik))
        yol += [(a[0] + (b[0] - a[0]) * i / adet, a[1] + (b[1] - a[1]) * i / adet, z) for i in range(1, adet + 1)]
    return yol


def yol_uzerinde(*yollar, yari=5):
    """Verilen yollardan herhangi birine `yari` metreden yakın noktaları yol sayar."""
    def koseler(yol):  # düz giden ara noktalar atılır, hesap hızlanır
        return [yol[0]] + [m for a, m, b in zip(yol, yol[1:], yol[2:])
                           if abs((m[0] - a[0]) * (b[1] - m[1]) - (m[1] - a[1]) * (b[0] - m[0])) > 1e-6] + [yol[-1]]

    parcalar = [(a, b) for yol in map(koseler, yollar) for a, b in zip(yol, yol[1:])]

    def mi(x, y, _z):
        for a, b in parcalar:
            dx, dy = b[0] - a[0], b[1] - a[1]
            t = max(0, min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy)))
            if math.hypot(x - a[0] - dx * t, y - a[1] - dy * t) <= yari: return True
        return False
    return mi


def yay(merkez, yaricap, bas, aci):
    """Çemberin `bas` derecesinden başlayıp `aci` derece süren parçası (artı: saat yönünün tersi)."""
    adet = max(2, round(abs(aci) / 12))
    return [(merkez[0] + yaricap * math.cos(math.radians(bas + aci * i / adet)), merkez[1] + yaricap * math.sin(math.radians(bas + aci * i / adet)))
            for i in range(adet + 1)]
