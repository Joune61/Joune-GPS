# Joune GPS

GTA VI'da haritada işaretlediğin rotayı **Türkçe sesle** tarif eden VISE modu. Rotanı ve hedefini değiştirmez, yalnızca okur ve söyler.

![Joune GPS kurulum uygulaması](resimler/kurulum.png)

[English below](#english)

## Özellikler

- 19 Türkçe cümle: "Sağa dönün", "300 metre sonra sola dönün", "Dönel kavşakta ikinci çıkıştan çıkın", "Hedefinize ulaştınız" ve diğerleri
- Hızına göre konuşur: hızlıysan dönüşü daha erken söyler
- Peş peşe dönüşleri birlikte söyler: "Sağa dönün. Ardından sola dönün."
- Dönel kavşakta çıkışı sayar
- Yol ayrımlarında hangi taraftan devam edeceğini söyler
- Tekne, jet ski, uçak ve helikopterde susar
- Ses oyun içinden açılıp kapanır, yükseltilip kısılır; ayar kaydedilir

## Kurulum

**Gereken:** [VISE](https://github.com/letilav0/VISE) (1.1.0 sürümüne göre hazırlandı)

### Otomatik

1. [Releases](../../releases/latest) bölümünden `Joune_GPS-1.2.2.zip` dosyasını indir ve bir klasöre çıkar.
2. Oyunu kapat ve `Joune_GPS-Kurulum.exe` dosyasını aç. Portunu kendisi bulur; bulamazsa **Seç** ile portun `.exe` dosyasını göster.
3. VISE yoksa ya da eskiyse program sorar. Onaylarsan son sürümünü indirip kurar.
4. **KUR** düğmesine bas.

Tanıdığı portlar: VODKA, Vodka Continued, Larp More Better, Tequila, LarpCity / CNF-Larp, Leila, Clancy, Darner, VIctory, VIctory-Bogdy, ReVIctory, Suspect Classic, JustCity, yotikz, Project ReVIve, DarlingLucia, VCRR, Kestrel-Next, VODKA-RDNA, Anachronic, Larp-AMD, GIMZZY, LarpSandwich, Hustler / CoinTosser, jaxe, FoxHound, MiniXS, Palmline ve Kelvaroq / Coroq. Kelvaroq'ta VISE'ı önce Kelvaroq'un kendi **Mods** sayfasından ekle.

Uygulama yönetici izni istemez. İnternete yalnızca VISE sürümüne bakmak ve sen istersen VISE'ı indirmek için bağlanır. İndirdiği VISE'ı kurmadan önce yapımcısının minisign imzasıyla ve SHA-256 özetiyle doğrular. İmzalı olmadığı için Windows uyarı gösterebilir; istemezsen elle kurabilirsin.

### Elle

`scripts` klasörünü VISE'ın kurulu olduğu klasöre kopyala:

```
scripts/Joune_GPS.luau
scripts/Joune_GPS/   (19 ses dosyası)
```

### Kurduktan sonra

1. Başka bir sesli GPS modu kuruluysa kaldır, yoksa ikisi aynı anda konuşur.
2. Oyunda **Ayarlar > Ses** bölümünden GPS sesini **Tonlar** yap, yoksa oyunun kendi sesi de konuşur.
3. Haritada bir hedef işaretle ve sür.

## Tuşlar

| Tuş | İş |
|---|---|
| `F9` | Sesi açar / kapatır |
| `.` | Sesi yükseltir (araçtayken) |
| `,` | Sesi kısar (araçtayken) |

Tuşlar ve diğer ayarlar `Joune_GPS.luau` dosyasının başındaki `AYAR` bölümünde. Custom Radio modu `End`, `Home`, `=` ve `-` tuşlarını kullanır; onları seçme.

## Kaldırma

Kurulum uygulamasında **Kaldır** düğmesine bas ya da `scripts/Joune_GPS.luau` dosyasını ve `scripts/Joune_GPS` klasörünü sil.

## Bilinenler

- Karışık kavşaklarda ve yol ayrımlarında yanlış ya da eksik yönlendirme olabilir. Yerini [Issues](../../issues) bölümüne yazarsan bakarım.
- Çok hafif yol ayrımları bazen söylenmez.
- Çok geniş virajların (yarıçapı 45 metreden büyük) içindeki ayrımlar söylenmeyebilir.

## Kurulum uygulamasını derleme

Windows'un içindeki C# derleyicisi yeterli, ek program gerekmez:

```powershell
powershell -ExecutionPolicy Bypass -File kurulum\derle.ps1
powershell -ExecutionPolicy Bypass -File kurulum\derle.ps1 -Deneme   # testleri çalıştırır
```

## Testler

Betiği oyunsuz, sahte bir VISE ile dener. Python gerekir:

```powershell
pip install lupa
python testler\calistir.py
```

Hayran yapımıdır. Rockstar Games ile bağlantısı yoktur.

---

## English

Joune GPS is a VISE mod that speaks turn-by-turn directions in Turkish for the route you set on the GTA VI map.

**Install:** download the zip from [Releases](../../releases/latest), extract it, open `Joune_GPS-Kurulum.exe` and click **KUR** (Install). It finds your port by itself. If VISE is missing or outdated, it offers to download the latest version and checks the publisher's signature before installing. The installer is in Turkish.

**Install manually:** copy the `scripts` folder into your VISE folder.

**Then:** set the GPS voice to "Tones" in the game's audio settings and remove any other voice GPS mod.

**Keys:** `F9` turns the voice on or off, `.` and `,` raise and lower the volume while driving.

Fan-made. Not affiliated with Rockstar Games.
