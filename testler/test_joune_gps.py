"""Çalıştırma: python testler/calistir.py"""
import math
import random
import time
import unittest

from sahte_vise import Oyun, ciz, kalan_yol, nokta, sure, uzunluk, yay, yol_uzerinde


def yon(aci, boy, bas=(0, 600)):
    """`bas` noktasından, kuzeyden sağa `aci` derece dönük giden yolun ucu."""
    r = math.radians(aci)
    return (bas[0] + boy * math.sin(r), bas[1] + boy * math.cos(r))


class HizliyaErkenUyari(unittest.TestCase):
    ROTA = ciz((0, 0), (0, 1200), (900, 1200))

    def sur(self, hiz):
        o = Oyun()
        o.sur(self.ROTA, hiz, 1300)
        return o, [(c, 1200 - k[1]) for c, k in o.soylenen if "saga-donun" in c]

    def test_cumle_bitince_fren_mesafesi_kalir(self):
        for hiz in (8, 14, 22, 28, 33, 42, 55):
            with self.subTest(kmsa=round(hiz * 3.6)):
                _, soylenen = self.sur(hiz)
                cumle, metre = soylenen[-1]
                self.assertEqual(cumle, "saga-donun")
                self.assertGreaterEqual(metre - hiz * sure("Joune_GPS/saga-donun.wav"), hiz * hiz / 16)

    def test_yavasken_uyari_yeri_eskisi_gibi(self):
        for hiz, enaz, encok in ((8, 30, 38), (14, 44, 52), (22, 62, 86)):
            with self.subTest(kmsa=round(hiz * 3.6)):
                self.assertTrue(enaz <= self.sur(hiz)[1][-1][1] <= encok, self.sur(hiz)[1])

    def test_300_metre_uyarisi_yarida_kesilmez(self):
        for hiz in (14, 28, 33, 38, 42, 48, 55):
            with self.subTest(kmsa=round(hiz * 3.6)):
                s = self.sur(hiz)[1]
                if len(s) == 2:
                    self.assertGreaterEqual((s[0][1] - s[1][1]) / hiz, sure("Joune_GPS/300-metre-sonra-saga-donun.wav"))

    def test_uzaktaki_ikinci_donus_ilkinden_cok_once_soylenmez(self):
        o = Oyun()
        o.sur(ciz((0, 0), (0, 1200), (100, 1200), (100, 2200)), 42, 1290)
        ikinci = next(k for c, k in o.soylenen if c == "sola-donun")
        self.assertLess(1200 - ikinci[1], 45)


class HafifKivrim(unittest.TestCase):
    def sur(self, aci, *obur_yollar, yari=5):
        rota = ciz((0, 0), (0, 600), yon(aci, 900))
        o = Oyun()
        o.yol_mu = yol_uzerinde(rota, *obur_yollar, yari=yari)
        o.sur(rota, 20, 750)
        return [c for c in o.cumleler() if "devam-edin" in c and c != "duz-devam-edin"]

    def test_ayrim_yoksa_susar(self):
        for aci in (16, 20, 30, 40, -16, -20, -30, -40):
            with self.subTest(aci=aci): self.assertEqual(self.sur(aci), [])

    def test_duz_giden_yoldan_ayrilirken_soyler(self):
        for aci in (16, 20, 30, 40):
            duz = ciz((0, 600), (0, 1500))
            with self.subTest(aci=aci):
                self.assertEqual(self.sur(aci, duz), ["sagdan-devam-edin"])
                self.assertEqual(self.sur(-aci, duz), ["soldan-devam-edin"])

    def test_catalda_soyler(self):
        self.assertEqual(self.sur(18, ciz((0, 600), yon(-18, 900))), ["sagdan-devam-edin"])
        self.assertEqual(self.sur(-18, ciz((0, 600), yon(18, 900))), ["soldan-devam-edin"])

    def test_genis_catalda_soyler(self):
        for aci, obur in ((40, -20), (32, -20), (18, -40), (25, -35)):
            with self.subTest(aci=aci, obur=obur):
                self.assertEqual(self.sur(aci, ciz((0, 600), yon(obur, 900))), ["sagdan-devam-edin"])
                self.assertEqual(self.sur(-aci, ciz((0, 600), yon(-obur, 900))), ["soldan-devam-edin"])

    def test_bolunmus_yolun_karsi_seridi_ayrim_sayilmaz(self):
        for aci in (16, 25, 35):
            karsi = ciz((-16, 0), (-16, 600), yon(aci, 900, (-16, 600)))
            with self.subTest(aci=aci): self.assertEqual(self.sur(aci, karsi, yari=4), [])

    def test_yol_bilgisi_hic_yoksa_yine_soyler(self):
        rota = ciz((0, 0), (0, 600), yon(20, 900))
        o = Oyun()
        o.yol_mu = lambda x, y, z: None
        o.sur(rota, 20, 750)
        self.assertIn("sagdan-devam-edin", o.cumleler())


class AyniYoldanDonus(unittest.TestCase):
    KUZEY, GUNEY = ciz((0, 200), (0, 1400), aralik=4), ciz((0, 900), (0, -600), aralik=4)

    @staticmethod
    def yan_yol(taraf):
        def mi(x, y, _z):
            ic = 8 + (y - 400) * 0.12
            return abs(x) <= 5 or (400 <= y <= 650 and ic <= x * taraf <= ic + 6)
        return mi

    def donuste(self, taraf):
        o = Oyun()
        o.yol_mu = self.yan_yol(taraf)
        o.sur(self.GUNEY, 25, 700)
        o.soylenen.clear()
        o.sur(self.KUZEY, 20, 500)
        return [c for c in o.cumleler() if c in ("sagdan-devam-edin", "soldan-devam-edin")]

    def test_gercek_ayrimi_kacirmaz(self): self.assertEqual(self.donuste(1), ["soldan-devam-edin"])

    def test_olmayan_ayrimi_soylemez(self): self.assertEqual(self.donuste(-1), [])

    def test_ust_gecitteki_yol_alttakiyle_karismaz(self):
        # Üstteki yolda sağa ayrılan bir yol var, tam altındaki yolda yok.
        ayrimli = self.yan_yol(1)
        o = Oyun()
        o.yol_mu = lambda x, y, z: ayrimli(x, y, z) if z > 5 else abs(x) <= 5
        o.sur(ciz((0, 200), (0, 1400), aralik=4), 25, 500)
        o.soylenen.clear()
        o.sur(ciz((0, 200), (0, 1400), aralik=4, z=10), 25, 500)
        self.assertIn("soldan-devam-edin", o.cumleler())


class Varis(unittest.TestCase):
    ROTA = ciz((0, 0), (0, 600))

    def yaklas(self, metre):
        o = Oyun()
        o.sur(self.ROTA, 10, metre)
        o.soylenen.clear()
        return o

    def test_hedefe_surunce_soyler(self): self.assertEqual(self.yaklas(560) and self.varis_cumleleri(), ["hedefinize-ulastiniz"])

    def varis_cumleleri(self):
        o = self.yaklas(500)
        o.sur(ciz((0, 500), (0, 600)), 10)
        return o.cumleler()

    def test_oyun_rotayi_hedefe_45_metre_kala_kaldirirsa_soyler(self):
        o = self.yaklas(555)
        o.rota = None
        o.bekle(3)
        self.assertEqual(o.cumleler(), ["hedefinize-ulastiniz"])

    def test_haritadan_isaret_silinince_susar(self):
        o = self.yaklas(552)
        o.duraklat(5)
        o.rota = None
        o.bekle(6)
        self.assertEqual(o.cumleler(), [])

    def test_dururken_isaret_silinince_susar(self):
        o = self.yaklas(552)
        o.hiz = 0.0
        o.bekle(3)
        o.rota = None
        o.bekle(6)
        self.assertEqual(o.cumleler(), [])

    def test_yuruyerek_bitirip_araca_donunce_susar(self):
        o = self.yaklas(555)
        o.aracta, o.rota = False, None
        o.bekle(60)
        o.aracta, o.hiz = True, 0.0
        o.bekle(6)
        o.hiz = 10.0
        o.bekle(6)
        self.assertEqual(o.cumleler(), [])


class Tuslar(unittest.TestCase):
    def gunluk(self, tus):
        o = Oyun()
        o.sur(ciz((0, 0), (0, 600)), 10, 50)
        o.gunluk.clear()
        o.bas(tus)
        return " ".join(o.gunluk)

    def test_custom_radio_tuslarina_dokunmaz(self):
        for tus in ("EQUALS", "MINUS", "END", "HOME", "PAUSE"):
            with self.subTest(tus=tus): self.assertEqual(self.gunluk(tus), "")

    def test_yeni_tuslar(self):
        self.assertIn("8 / 10", self.gunluk("PERIOD"))
        self.assertIn("6 / 10", self.gunluk("COMMA"))
        self.assertIn("sessiz", self.gunluk("F9"))


class TemelDonusler(unittest.TestCase):
    def test_pes_pese_donusler_sirayla_soylenir(self):
        o = Oyun()
        o.sur(ciz((0, 0), (0, 600), (25, 600), (25, 1500)), 10, 700)
        self.assertEqual([c for c in o.cumleler() if "donun" in c], ["300-metre-sonra-saga-donun", "saga-donun", "ardindan-sola-donun", "sola-donun"])

    def test_ardindan_cumlesi_ilk_donusten_once_biter(self):
        for ara in (15, 25, 40):
            for hiz in (8, 12, 16):
                with self.subTest(ara=ara, hiz=hiz):
                    o = Oyun()
                    o.sur(ciz((0, 0), (0, 600), (ara, 600), (ara, 1500)), hiz, 700)
                    yer = next(k[1] for c, k in o.soylenen if c == "ardindan-sola-donun")
                    self.assertLessEqual(yer + hiz * sure("Joune_GPS/ardindan-sola-donun.wav"), 600)

    def test_uc_pes_pese_donusun_ucuncusu_erken_soylenmez(self):
        o = Oyun()
        o.sur(ciz((0, 0), (0, 600), (30, 600), (30, 630), (900, 630)), 10, 800)
        self.assertEqual([c for c in o.cumleler() if "donun" in c][1:3], ["saga-donun", "ardindan-sola-donun"])
        ucuncu = [k for c, k in o.soylenen if "saga-donun" in c][-1]
        self.assertGreater(ucuncu[0] + ucuncu[1], 594)  # ilk dönüşe varılmış olmalı

    def test_300_metre_denemeyen_donus_100_metrede_haber_verilir(self):
        o = Oyun()
        o.sur(ciz((0, 0), (0, 600), (200, 600), (200, 1500)), 13, 900)
        self.assertEqual([c for c in o.cumleler() if "donun" in c], ["300-metre-sonra-saga-donun", "saga-donun", "100-metre-sonra-sola-donun", "sola-donun"])
        yer = next(k for c, k in o.soylenen if c == "100-metre-sonra-sola-donun")
        self.assertTrue(85 <= 200 - yer[0] <= 125, yer)


YON = {"saga-donun": "sag", "sola-donun": "sol", "mumkun-oldugunda-u-donusu-yapin": "u"}


def yanlis_yonler(koseler, hiz, aralik=12):
    """Rotayı sürer. Her köşeye gelindiğinde duyulan son yön o köşeninki olmalıdır; olmayanları döndürür.

    Tek istisna: "Sağa dönün. Ardından sola dönün." Bu ikili birlikte söylenir ve ilk yön sıradaki köşenindir.
    """
    yol = ciz(*koseler, aralik=aralik)
    o = Oyun()
    o.yol_mu = yol_uzerinde(yol)
    yerler, yonler = [], []
    for i in range(1, len(koseler) - 1):
        (ax, ay), (bx, by), (cx, cy) = koseler[i - 1:i + 2]
        yerler.append(uzunluk(ciz(*koseler[:i + 1], aralik=aralik)))
        yonler.append("sol" if (bx - ax) * (cy - by) - (by - ay) * (cx - bx) > 0 else "sag")
    hatalar, sira, d, duyulan = [], 0, 0.0, []
    toplam = uzunluk(yol)
    while sira < len(yerler):
        if d >= yerler[sira] - 4:  # dönmeye başlanan yer
            son = duyulan[-1] if duyulan else None
            if son and son[0] == "ardindan": son = duyulan[-2]
            if not son or son[1] != yonler[sira]: hatalar.append((sira + 1, yonler[sira], [c for c, _ in o.soylenen][-4:]))
            sira += 1
        o.konum, o.hiz, o.rota, o.kalan = nokta(yol, d), hiz, kalan_yol(yol, d), toplam - d
        adet = len(o.soylenen)
        o.adim()
        for c, _ in o.soylenen[adet:]:
            for ek, yon in YON.items():
                if c.endswith(ek): duyulan.append((c[:-len(ek)].rstrip("-"), yon))
        d += hiz * 0.1
    return hatalar


class SiradakiYon(unittest.TestCase):
    # 28 Aralık 2026'da oyunda yanlış söylenen yer (günlükteki dönüş noktaları)
    OYUNDAKI = [(-2873, 797), (-2841, 794), (-2781, 810), (-2774, 795), (-2740, 800), (-2732, 765), (-2693, 788), (-2413, 515), (-2150, 715)]

    def test_oyunda_yanlis_soylenen_yer(self):
        for hiz in (8, 12, 14):
            with self.subTest(hiz=hiz): self.assertEqual([h for h in yanlis_yonler(self.OYUNDAKI, hiz) if h[0] > 1], [])

    def test_arka_arkaya_kisa_aralikli_donusler(self):
        self.rastgele(random.Random(7), 40)

    def rastgele(self, r, adet):
        for deneme in range(adet):
            x, y, yon, koseler = 0.0, 0.0, 90.0, [(0, 0), (0, 350)]
            y = 350.0
            isaret = 0
            for _ in range(5):
                yeni = r.choice([-1, 1])
                # Aynı yöne 45 metreden yakın iki dönüş U dönüşüdür, ayrı ayrı söylenmez.
                if yeni == isaret and math.dist(koseler[-1], koseler[-2]) < 45: yeni = -yeni
                isaret = yeni
                yon += yeni * r.uniform(65, 110)
                boy = r.uniform(18, 90)
                x, y = x + boy * math.cos(math.radians(yon)), y + boy * math.sin(math.radians(yon))
                koseler.append((x, y))
            koseler.append((x + 500 * math.cos(math.radians(yon)), y + 500 * math.sin(math.radians(yon))))
            if any(math.dist(a, b) < 15 for i, a in enumerate(koseler) for b in koseler[i + 2:]): continue  # kendini kesen rota
            hiz = r.choice([6, 9, 12])
            with self.subTest(deneme=deneme, hiz=hiz): self.assertEqual(yanlis_yonler(koseler[:-1], hiz), [])


class GecVeCelisenAyrim(unittest.TestCase):
    """Sağa ayrılan yol 400. metrede başlar; doğru cümle "soldan devam edin"."""

    def cumleler(self, hiz, bas=200, donus=None):
        o = Oyun()
        yan = AyniYoldanDonus.yan_yol(1)
        o.yol_mu = lambda x, y, z: yan(x, y, z) or (donus is not None and abs(y - donus) <= 5)
        yol = ciz((0, bas), (0, donus), (900, donus), aralik=4) if donus else ciz((0, bas), (0, 1400), aralik=4)
        o.sur(yol, hiz, 420 - bas)
        return [c for c in o.cumleler() if c == "soldan-devam-edin"]

    def test_zamaninda_soylenir(self):
        self.assertEqual(self.cumleler(20), ["soldan-devam-edin"])

    def test_dibine_gelince_soylenmez(self):
        self.assertEqual(self.cumleler(37, bas=300), [])

    def test_hemen_ardindan_ters_yone_donulecekse_soylenmez(self):
        self.assertEqual(self.cumleler(20, donus=560), [])


SIRA = ("birinci", "ikinci", "ucuncu", "dorduncu")


def donel(cikis, r=20, kollar=(90, 180, 270), sonra=()):
    """Güneyden girilen dönel kavşak: rota, bütün yollar ve kavşağın merkezi. kollar: girişe göre çıkış açıları."""
    mx, my = 0, 400
    def dis(a, uzak):  # girişten `a` derece sonraki kolun noktası (saat yönünün tersi)
        t = math.radians(-90 + a)
        return (mx + uzak * math.cos(t), my + uzak * math.sin(t))
    kol = (kollar + (360,))[cikis - 1]
    rota = ciz((0, 0), (0, my - r), *yay((mx, my), r, -90, kol)[1:], dis(kol, 500), *sonra)
    yollar = [rota, ciz(*yay((mx, my), r, 0, 360)), ciz((0, 0), (0, my - r))] + [ciz(dis(a, r), dis(a, 500)) for a in kollar]
    return rota, yollar, (mx, my)


class DonelKavsak(unittest.TestCase):
    def sur(self, rota, yollar, hiz=10, bitis=None, yari=5):
        o = Oyun()
        o.yol_mu = yol_uzerinde(*yollar, yari=yari)
        o.sur(rota, hiz, bitis or 700)
        return o

    def yon(self, o): return [c for c in o.cumleler() if c not in ("rota-baslatildi", "duz-devam-edin")]

    def test_her_cikis_tek_cumleyle_soylenir(self):
        for r in (14, 20, 30):
            for cikis in (1, 2, 3, 4):
                with self.subTest(yaricap=r, cikis=cikis):
                    o = self.sur(*donel(cikis, r)[:2])
                    self.assertEqual(self.yon(o), ["donel-kavsakta-%s-cikis" % SIRA[cikis - 1]])

    def test_farkli_hizlarda(self):
        for hiz in (6, 16, 22):
            with self.subTest(hiz=hiz): self.assertEqual(self.yon(self.sur(*donel(2)[:2], hiz=hiz)), ["donel-kavsakta-ikinci-cikis"])

    def test_uc_ve_bes_kollu(self):
        self.assertEqual(self.yon(self.sur(*donel(2, 22, (120, 240))[:2])), ["donel-kavsakta-ikinci-cikis"])
        self.assertEqual(self.yon(self.sur(*donel(3, 30, (72, 144, 216, 288))[:2])), ["donel-kavsakta-ucuncu-cikis"])

    def test_cumle_kavsaga_girmeden_biter(self):
        for hiz in (8, 14, 20):
            with self.subTest(hiz=hiz):
                o = self.sur(*donel(3)[:2], hiz=hiz)
                yer = next(k[1] for c, k in o.soylenen if "donel" in c)
                self.assertLess(yer + hiz * sure("Joune_GPS/donel-kavsakta-ucuncu-cikis.wav"), 380 - hiz * hiz / 16)

    def test_kavsaktan_sonraki_donus_kavsaktan_once_soylenmez(self):
        rota, yollar, _ = donel(2, sonra=())
        rota = ciz((0, 0), (0, 380), *yay((0, 400), 20, -90, 180)[1:], (0, 500), (400, 500))
        o = self.sur(rota, yollar + [rota], bitis=560)
        self.assertEqual(self.yon(o)[0], "donel-kavsakta-ikinci-cikis")
        sonraki = [(c, k) for c, k in o.soylenen if "saga-donun" in c]
        self.assertTrue(sonraki and all(k[1] > 385 for _, k in sonraki), sonraki)

    def test_kavsak_olmayan_s_viraj_donel_sayilmaz(self):
        rota = donel(2)[0]
        self.assertFalse([c for c in self.yon(self.sur(rota, [rota])) if "donel" in c])


class KavsaksizViraj(unittest.TestCase):
    def rota(self, r, aci=90):
        s = 1 if aci > 0 else -1
        y = yay((s * r, 300), r, 180 if s > 0 else 0, -aci)
        a, b = y[-2], y[-1]
        boy = math.dist(a, b)
        return ciz((0, 0), (0, 300), *y[1:], (b[0] + (b[0] - a[0]) / boy * 600, b[1] + (b[1] - a[1]) / boy * 600))

    def yon(self, rota, *obur, hiz=15):
        o = Oyun()
        o.yol_mu = yol_uzerinde(rota, *obur)
        o.sur(rota, hiz, 430)
        return [c for c in o.cumleler() if c not in ("rota-baslatildi", "duz-devam-edin")]

    def test_susar(self):
        for r in (22, 30, 45):
            for aci in (90, -90, 70):
                with self.subTest(yaricap=r, aci=aci): self.assertEqual(self.yon(self.rota(r, aci)), [])

    def test_virajda_kavsak_varsa_soyler(self):
        for r in (22, 30):
            with self.subTest(yaricap=r): self.assertIn("saga-donun", self.yon(self.rota(r), ciz((0, 300), (0, 900))))

    def test_keskin_kose_her_zaman_soylenir(self):
        self.assertIn("saga-donun", self.yon(ciz((0, 0), (0, 300), (600, 300))))


class RotaSecimi(unittest.TestCase):
    ROTA = ciz((0, 0), (0, 600), (600, 600))

    def test_isaret_ve_gorev_rotasi_okunur_modlarinki_okunmaz(self):
        for yuva, konusur in ((0, True), (1, True), (2, False), (7, False)):
            with self.subTest(yuva=yuva):
                o = Oyun()
                o.yuva = yuva
                o.sur(self.ROTA, 15, 650)
                self.assertEqual(bool(o.soylenen), konusur)

    def test_uzunluk_bir_an_sicrarsa_susar(self):
        o = Oyun()
        for i in range(330):
            d = i * 1.5
            o.konum, o.hiz, o.rota = nokta(self.ROTA, d), 15, kalan_yol(self.ROTA, d)
            o.kalan = uzunluk(self.ROTA) - d + (100 if i % 40 in (20, 21, 22, 23) else 0)
            o.adim()
        self.assertNotIn("rota-yeniden-hesaplaniyor", o.cumleler())

    def test_gercekten_degisince_soyler(self):
        o = Oyun()
        o.sur(ciz((0, 0), (0, 600)), 15, 200)
        o.sur(ciz((0, 200), (500, 200), (500, 600), (0, 600)), 15, 100)
        self.assertEqual(o.cumleler().count("rota-yeniden-hesaplaniyor"), 1)


class Saglamlik(unittest.TestCase):
    ROTA = ciz((0, 0), (0, 600), (600, 600))

    def test_harita_disi_konum_oyunu_dondurmaz(self):
        for deger in (1e30, -1e30, 1e9, float("inf"), float("nan")):
            for eksen in (0, 1, 2):
                with self.subTest(deger=deger, eksen=eksen):
                    o = Oyun()
                    o.sur(self.ROTA, 15, 200)
                    k = list(o.konum)
                    k[eksen] = deger
                    o.konum = tuple(k)
                    o.bekle(2)

    def test_cok_uzun_tek_parca_kisa_surer(self):
        o = Oyun()
        o.rota, o.kalan, o.hiz = [(0, 0, 0), (0, 300, 0), (19000, 19000, 0), (0, 19000, 0)], 50000, 20
        o.bekle(3)
        bas = time.perf_counter()
        o.bekle(4)
        self.assertLess(time.perf_counter() - bas, 0.1)  # 10 okuma

    def test_ses_calinamazsa_hatasiz_surer_ve_bir_kez_yazar(self):
        for bozuk in ("play_at", "playing"):
            with self.subTest(bozuk=bozuk):
                o = Oyun("vise.audio.%s = function() error('bozuk ses') end" % bozuk)
                o.sur(self.ROTA, 15, 700)
                self.assertEqual(sum("bozuk ses" in g for g in o.gunluk), 1)

    def test_ayar_okunamazsa_varsayilanla_calisir(self):
        for deger in ("error('bozuk')", "return 'evet'", "return 0/0", "return {}", "return 3.7"):
            with self.subTest(deger=deger):
                o = Oyun("vise.storage.get = function() %s end" % deger)
                o.sur(self.ROTA, 15, 60)
                o.gunluk.clear()
                o.bas("PERIOD")
                self.assertRegex(o.gunluk[0], r"ses: \d+ / 10$")

    def test_gunlukte_konum_hiz_ve_yuva_yazar(self):
        o = Oyun()
        o.sur(self.ROTA, 15, 650)
        satir = next(g for g in o.gunluk if " saga-donun" in g)
        self.assertRegex(satir, r"araç 0, 5\d\d, 0; 54 km/sa; yuva 0")
        self.assertRegex(satir, r"dönüş -?\d, 60\d|dönüş -?\d, 59\d")

    def test_rastgele_bozuk_veri(self):
        nan, inf = float("nan"), float("inf")
        kotu = [nan, inf, -inf, 1e30, -1e30, 20000.0, 0.0]
        for tohum in range(8):
            r = random.Random(tohum)
            koseler = [(0, 0)]
            for _ in range(r.randint(3, 7)): koseler.append((koseler[-1][0] + r.uniform(-250, 250), koseler[-1][1] + r.uniform(-250, 250)))
            yol, p, hiz = ciz(*koseler, aralik=r.choice([8, 20, 200])), r.choice([0.02, 0.2]), r.choice([3, 15, 40])
            toplam, gercek, d = uzunluk(yol), yol_uzerinde(yol), 0.0
            o = Oyun()
            o.yol_mu = lambda *a: r.choice([None, True, False]) if r.random() < p else gercek(*a)
            for _ in range(150):
                d = min(toplam - 1, d + hiz * 0.1)
                rota = kalan_yol(yol, d)
                if r.random() < p: rota = [tuple(r.choice(kotu) if r.random() < 0.2 else c for c in n) for n in rota[:-1]] + [yol[-1]]
                o.rota = None if r.random() < p / 2 else rota
                o.kalan = r.choice(kotu + [-5]) if r.random() < p else toplam - d
                o.konum = tuple(r.choice(kotu) for _ in range(3)) if r.random() < p / 3 else nokta(yol, d)
                o.hiz = r.choice([nan, -3, 1e9]) if r.random() < p else hiz
                o.aracta = r.random() > p / 4
                o.adim(r.choice([0.1, 0.4]))
            self.assertLess(len(o.soylenen), 25, tohum)


if __name__ == "__main__":
    unittest.main()
