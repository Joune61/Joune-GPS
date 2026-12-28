# Joune GPS

GTA VI'da haritada işaretlediğin rotayı **Türkçe sesle** tarif eden VISE modu. Rotanı ve hedefini değiştirmez, yalnızca okur ve söyler.

![Joune GPS kurulum uygulaması](resimler/kurulum.png)

[English below](#english)

## Özellikler

- 11 Türkçe cümle: "Sağa dönün", "300 metre sonra sola dönün", "Mümkün olduğunda U dönüşü yapın", "Hedefinize ulaştınız" ve diğerleri
- Hızına göre konuşur: hızlıysan dönüşü daha erken söyler
- Yol ayrımlarında hangi taraftan devam edeceğini söyler
- Tekne, jet ski, uçak ve helikopterde susar
- Ses oyun içinden açılıp kapanır, yükseltilip kısılır; ayar kaydedilir

## Kurulum

**Gereken:** [VISE](https://github.com/letilav0/VISE) (1.1.0 sürümüne göre hazırlandı)

### Otomatik (Vodka)

1. [Releases](../../releases/latest) bölümünden `Joune_GPS-1.0.zip` dosyasını indir ve bir klasöre çıkar.
2. `Joune_GPS-Kurulum.exe` dosyasını aç. Vodka klasörünü kendisi bulur; bulamazsa **Seç** ile `vodka.exe` dosyasını göster.
3. VISE kurulu değilse ya da eskiyse uygulama sorar. Onaylarsan son sürümünü resmî GitHub sayfasından indirip kurar. Bu sırada oyun kapalı olmalı.
4. **Kur** düğmesine bas. Oyun açıksa yeniden başlat.

Uygulama yönetici izni istemez. İnternete yalnızca VISE sürümüne bakmak ve onay verirsen VISE'ı indirmek için bağlanır. İndirdiği dosyayı SHA-256 özetiyle doğrular. İmzalı olmadığı için Windows uyarı gösterebilir; istemezsen elle kurabilirsin.

### Elle

`scripts` klasörünü VISE'ın kurulu olduğu klasöre kopyala:

```
scripts/Joune_GPS.luau
scripts/Joune_GPS/   (11 ses dosyası)
```

### Kurduktan sonra

1. Başka bir sesli GPS modu kuruluysa kaldır, yoksa ikisi aynı anda konuşur.
2. Oyunda **Ayarlar > Ses** bölümünden GPS sesini **Tonlar** yap, yoksa oyunun kendi sesi de konuşur.
3. Haritada bir hedef işaretle ve sür.

## Tuşlar

| Tuş | İş |
|---|---|
| `End` | Sesi açar / kapatır |
| `=` | Sesi yükseltir (araçtayken) |
| `-` | Sesi kısar (araçtayken) |

Tuşlar ve diğer ayarlar `Joune_GPS.luau` dosyasının başındaki `AYAR` bölümünde.

## Kaldırma

Kurulum uygulamasında **Kaldır** düğmesine bas ya da `scripts/Joune_GPS.luau` dosyasını ve `scripts/Joune_GPS` klasörünü sil.

## Bilinenler

- Karışık kavşaklarda ve yol ayrımlarında yanlış ya da eksik yönlendirme olabilir. Yerini [Issues](../../issues) bölümüne yazarsan bakarım.
- Çok hafif yol ayrımları bazen söylenmez.

## Kurulum uygulamasını derleme

Windows'un içindeki C# derleyicisi yeterli, ek program gerekmez:

```powershell
powershell -ExecutionPolicy Bypass -File kurulum\derle.ps1
```

## Credits

- **GpsPT-BR (0.9 beta):** Joune GPS, Portekizce sesli GPS modu GpsPT-BR'den yola çıkılarak yapıldı. Türkçe sesler o modun seslerinin dublajıdır, betik yeniden yazıldı. Yapımcısının adı indirilen pakette yazmıyordu; yapımcısı sensen ya da tanıyorsan Issues'a yaz, adını ve bağlantını ekleyelim.
- **Dublaj:** [ElevenLabs](https://elevenlabs.io), yapay zekâ sesi
- **VISE:** [letilav0/VISE](https://github.com/letilav0/VISE)

Hayran yapımıdır. Rockstar Games ile bağlantısı yoktur.

---

## English

Joune GPS is a VISE mod that speaks turn-by-turn directions in Turkish for the route you set on the GTA VI map.

**Install on Vodka:** download the zip from [Releases](../../releases/latest), extract it, open `Joune_GPS-Kurulum.exe` and click **Kur** (Install). If VISE is missing or outdated, the installer offers to download the latest version from its GitHub page.

**Install manually:** copy the `scripts` folder into your VISE folder.

**Then:** set the GPS voice to "Tones" in the game's audio settings and remove any other voice GPS mod.

**Keys:** `End` turns the voice on or off, `=` and `-` change the volume while driving.

**Credits:** based on GpsPT-BR 0.9 beta, a Portuguese voice GPS mod. The Turkish lines are an ElevenLabs dub of its audio; the script was rewritten. The package did not name its author. If that is you, please open an issue and we will add your name and link.

Fan-made. Not affiliated with Rockstar Games.
