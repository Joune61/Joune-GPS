# Değişiklikler

## [1.2.2] - 2026-12-28

### Düzeltildi
- Arka arkaya kısa aralıklı dönüşlerde sıra karışıyor, sola dönülecek yerde "sağa dönün" denebiliyordu. Artık sıradaki dönüş yapılmadan daha sonrakinin yönü söylenmez.
- "Ardından" ile haber verilen dönüş, sırası gelince bir kez daha söylenir.
- Yol ayrımı cümleleri çok geç ya da hemen ardından ters yöne dönülecekken söyleniyordu.

## [1.2.1] - 2026-12-28

Yalnızca kurulum programı değişti, mod aynı.

### Düzeltildi
- GIMZZY, LarpSandwich ve yotikz'te mod başlatıcının klasörüne kuruluyordu; artık oyunu çalıştıran `bin` klasörüne kurulur.

### Eklendi
- Yeni portlar adıyla tanınır: Leila, Clancy, Suspect Classic, JustCity, yotikz, Project ReVIve, DarlingLucia, VCRR, Kestrel-Next, Anachronic, Palmline, jaxe, Hustler / CoinTosser.

## [1.2.0] - 2026-12-28

### Eklendi
- Dönel kavşaklar tek cümleyle söylenir: "Dönel kavşakta ikinci çıkıştan çıkın".
- Peş peşe dönüşler birlikte söylenir: "Sağa dönün. Ardından sola dönün."
- 300 metrede haber verilemeyen dönüşler için "100 metre sonra sağa / sola dönün".
- Günlüğe aracın konumu ve hızı ile dönüşün yeri yazılır; hatalı yer bulunabilir.
- Betik için ve kurulum programı için testler.

### Değişti
- Kurulum programı yenilendi: koyu ve sade görünüm, 16 port desteği, portu kendisi bulma, VISE'ın yapımcı imzasını doğrulama.
- Tuşlar: `F9` sesi açar / kapatır, `.` yükseltir, `,` kısar. Eski tuşlar (`End`, `=`, `-`) Custom Radio modunun şarkı ve ses tuşlarıyla çakışıyordu.
- Yalnızca oyuncunun işaretlediği rota ve görev rotası seslendirilir; başka modların çizdiği rotalar okunmaz.

### Düzeltildi
- Yüksek hızda dönüşler geç söyleniyordu; artık cümle bittiğinde fren yapacak yol kalıyor.
- Yol yalnızca kıvrıldığında "sağdan / soldan devam edin" ya da "sağa / sola dönün" deniyordu.
- Aynı yoldan kısa süre sonra ters yönde ya da üst geçitten geçince yol ayrımları karışıyordu.
- Hedefe yakınken işaret silinince ya da yürüyerek bitirilip araca dönülünce "Hedefinize ulaştınız" deniyordu.
- Kalan yol bir an yanlış okununca "Rota yeniden hesaplanıyor" deniyordu.
- Oyun bozuk bir konum verirse betik oyunu dondurabiliyordu.
- Ses ya da ayar okunamazsa betik çalışmayı bırakıyordu.

## [1.0.0] - 2026-12-28

### Eklendi
- Haritadaki rota için Türkçe sesli yol tarifi: dönüşler, 300 metre uyarısı, yol ayrımları, U dönüşü, rota yenileme ve varış
- Sesi açıp kapatma ve ses düzeyi tuşları
- Vodka için kurulum uygulaması: modu kurar ve kaldırır, VISE'ı GitHub'dan kurmayı ya da güncellemeyi önerir
