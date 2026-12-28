-- Joune_GPS 1.2.2 - GTA VI için Türkçe sesli yol tarifi (VISE betiği)
--
-- Haritada işaretlediğin rotayı okur ve dönüşleri Türkçe söyler. Rotayı ya da hedefi değiştirmez.
-- Oyunda "GPS Sesi" ayarını "Tonlar" yap; yoksa oyunun İngilizce sesi de konuşur.
--
--   F9   sesi açar / kapatır
--   .    sesi yükseltir (araçtayken)
--   ,    sesi kısar     (araçtayken)
--
-- Kaldırmak için bu dosyayı ve yanındaki Joune_GPS klasörünü sil.

-- ───────────────────────── Ayarlar ─────────────────────────

local AYAR = {
    -- END, HOME, = ve - tuşlarını Custom Radio kullanır; onları seçersen radyo da değişir.
    acmaTusu = "F9",
    sesArtir = "PERIOD",
    sesAzalt = "COMMA",
    ilkSes = 7, -- 1 ile 10 arası

    okumaAraligi = 0.4, -- saniye; rota bu sıklıkla okunur
    ileriBak = 400, -- metre; rotanın bu kadarı incelenir
    enCokNokta = 100,

    keskinDonus = 48, -- derece; 24 metrede bu kadar dönen yer her zaman dönüştür
    donSiniri = 42, -- derece; altı "sağdan/soldan devam edin", üstü "dönün"
    uDonusu = 150, -- derece
    enHafif = 15, -- derece; bundan küçük kıvrım hiç söylenmez
    genisViraj = 12, -- metre; dönüş bundan uzun bir yaya yayılıyorsa kavşak mı diye bakılır
}

-- Dosya adı, seste söylenen cümledir.
local CUMLE = {
    basladi = "rota-baslatildi",
    sag = "saga-donun",
    sol = "sola-donun",
    sag300 = "300-metre-sonra-saga-donun",
    sol300 = "300-metre-sonra-sola-donun",
    sag100 = "100-metre-sonra-saga-donun",
    sol100 = "100-metre-sonra-sola-donun",
    ardindanSag = "ardindan-saga-donun",
    ardindanSol = "ardindan-sola-donun",
    donel1 = "donel-kavsakta-birinci-cikis",
    donel2 = "donel-kavsakta-ikinci-cikis",
    donel3 = "donel-kavsakta-ucuncu-cikis",
    donel4 = "donel-kavsakta-dorduncu-cikis",
    sagdan = "sagdan-devam-edin",
    soldan = "soldan-devam-edin",
    duz = "duz-devam-edin",
    geriDon = "mumkun-oldugunda-u-donusu-yapin",
    yeniRota = "rota-yeniden-hesaplaniyor",
    vardin = "hedefinize-ulastiniz",
}
local SES_KLASORU = "Joune_GPS/"

-- ───────────────────────── Yardımcılar ─────────────────────────

local saat = 0 -- betik başladığından beri geçen saniye

local function kaydet(metin)
    vise.log("[Joune_GPS] " .. string.sub(metin, 1, 220))
end

-- Bir işlevi güvenle çağırır. Aynı hata günlüğe yalnızca bir kez yazılır.
local bozukIslev = {}
local function guvenle(ad, islev, ...)
    local sonuc = { pcall(islev, ...) }
    if sonuc[1] then return sonuc[2], sonuc[3], sonuc[4] end
    if not bozukIslev[ad] then
        bozukIslev[ad] = true
        kaydet("çağrı başarısız: " .. ad .. " - " .. tostring(sonuc[2]))
    end
    return nil
end
local function oyun(islev, imza, ...) return guvenle(islev, vise.native.call, islev, imza, ...) end

local function sayiMi(v) return type(v) == "number" and v == v end
local function arada(v, alt, ust) return math.max(alt, math.min(ust, v)) end
local function uzaklik(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end
local EN_UZAK = 20000 -- harita bundan küçüktür; dışındaki konum bozuk veridir
local function haritada(x, y, z)
    return sayiMi(x) and sayiMi(y) and sayiMi(z) and math.abs(x) <= EN_UZAK and math.abs(y) <= EN_UZAK and math.abs(z) <= EN_UZAK
end
-- Açıyı -180 ile 180 arasına getirir. Artı değer sola, eksi değer sağa dönüştür.
local function duzelt(aci) return (aci + 180) % 360 - 180 end
local function yonu(a, b) return math.deg(math.atan2(b.y - a.y, b.x - a.x)) end

-- ───────────────────────── Ses ─────────────────────────

local ses = {
    acik = guvenle("ayar okuma", vise.storage.get, "acik") ~= false,
    duzey = guvenle("ayar okuma", vise.storage.get, "ses"),
    calan = nil,
    oncelik = 0,
}
if not sayiMi(ses.duzey) or ses.duzey < 1 or ses.duzey > 10 then ses.duzey = AYAR.ilkSes end
ses.duzey = math.floor(ses.duzey)

local nerede = "" -- aracın konumu, hızı ve rota yuvası; hatalı yer günlükten bulunabilsin diye yazılır

function ses.sustur()
    if ses.calan then pcall(vise.audio.stop, ses.calan) end
    ses.calan, ses.oncelik = nil, 0
end

-- Cümleyi çalar. Daha önemli ya da eşit önemde bir cümle sürüyorsa false döner, sonra yeniden denenir.
function ses.soyle(ad, oncelik, sebep)
    if not ses.acik then return true end
    if ses.calan and guvenle("vise.audio.playing", vise.audio.playing, ses.calan) then
        if oncelik <= ses.oncelik then return false end
        ses.sustur()
    end
    -- Düzey 10 tam ses; her basamak 2,3 dB kısar.
    local guc = 10 ^ ((ses.duzey - 10) * 2.3 / 20)
    -- Uzaklık sınırları haritadan büyük: başka bir mod dinleyici konumunu değiştirse de ses kısılmaz.
    ses.calan = guvenle("vise.audio.play_at", vise.audio.play_at, SES_KLASORU .. CUMLE[ad] .. ".wav", 0, 0, 0, { volume = guc, near = 50000, far = 100000 })
    ses.oncelik = oncelik
    kaydet(CUMLE[ad] .. (sebep and (" (" .. sebep .. ")") or "") .. (ses.calan and "" or " - SES ÇALINAMADI") .. nerede)
    return true
end

local SIRADAN, ONEMLI = 1, 2

-- ───────────────────────── Rotayı oyundan okuma ─────────────────────────

local siraTamponu, konumTamponu = buffer.create(256), buffer.create(256)

local function rotaNoktasi(yuva, sira)
    buffer.fill(siraTamponu, 0, 0)
    buffer.fill(konumTamponu, 0, 0)
    buffer.writei32(siraTamponu, 0, sira)
    if oyun("PATH::_GET_POINT_OF_ROUTE_IN_GPS_SLOT", "i32,buf,buf->b", yuva, siraTamponu, konumTamponu) ~= true then
        return nil
    end
    local n = {
        x = buffer.readf32(konumTamponu, 0),
        y = buffer.readf32(konumTamponu, 4),
        z = buffer.readf32(konumTamponu, 8),
    }
    return haritada(n.x, n.y, n.z) and n or nil
end

local function yuvadakiRota(yuva)
    if oyun("PATH::_HAS_ROUTE_IN_GPS_SLOT", "i32->b", yuva) ~= true then return nil end
    local adet = oyun("PATH::_GET_POINTS_COUNT_OF_ROUTE_IN_GPS_SLOT", "i32->i32", yuva)
    local kalan = oyun("PATH::_GET_ROUTE_LENGTH_IN_GPS_SLOT", "i32->f32", yuva)
    if not sayiMi(adet) or not sayiMi(kalan) or adet < 2 or adet > 100000 then return nil end

    local son = rotaNoktasi(yuva, adet - 1)
    if not son then return nil end

    local yol, uzunluk = {}, 0
    for sira = 0, math.min(adet, AYAR.enCokNokta) - 1 do
        local n = rotaNoktasi(yuva, sira)
        if not n then break end
        local onceki = yol[#yol]
        local ara = onceki and uzaklik(onceki.x, onceki.y, n.x, n.y) or 0
        local sigan = AYAR.ileriBak + 10 - uzunluk
        if ara > sigan then -- görüşün dışına taşan parça kırpılır
            local t = sigan / ara
            n = { x = onceki.x + (n.x - onceki.x) * t, y = onceki.y + (n.y - onceki.y) * t, z = onceki.z + (n.z - onceki.z) * t }
            ara = sigan
        end
        if not onceki or ara > 0.05 then
            uzunluk = uzunluk + ara
            yol[#yol + 1] = n
        end
        if uzunluk > AYAR.ileriBak then break end
    end
    if #yol < 2 then return nil end
    return { yol = yol, kalan = kalan, son = son, yuva = yuva }
end

-- Yuva 0 oyuncunun haritada işaretlediği yer, yuva 1 oyunun görevidir. Ötekileri başka modlar çizer; onlar okunmaz.
local function rotayiOku()
    for yuva = 0, 1 do
        local rota = yuvadakiRota(yuva)
        if rota then return rota end
    end
    return nil
end

-- ───────────────────────── Yolun şekli ─────────────────────────

-- Aracın son 40 metrede geçtiği yer. Rotanın hemen başındaki dönüş ancak bununla görülür.
local iz = {}

local function izeEkle(x, y, z)
    local son = iz[#iz]
    if son then
        local ara = uzaklik(son.x, son.y, x, y)
        if ara < 2 then return end
        if ara > 80 then iz = {} end -- ışınlanma ya da yeniden doğma
    end
    iz[#iz + 1] = { x = x, y = y, z = z }
    if #iz > 40 then table.remove(iz, 1) end
end

-- İzin son `metre` kadarını eskiden yeniye verir.
local function izinSonu(px, py, metre)
    local ters, toplam, ax, ay = {}, 0, px, py
    for i = #iz, 1, -1 do
        toplam = toplam + uzaklik(ax, ay, iz[i].x, iz[i].y)
        ax, ay = iz[i].x, iz[i].y
        ters[#ters + 1] = iz[i]
        if toplam >= metre then break end
    end
    local duz = {}
    for i = #ters, 1, -1 do duz[#duz + 1] = ters[i] end
    return duz, toplam
end

-- Aracın rota çizgisi üzerindeki karşılığını bulur. Karşı yöne giden parça sayılmaz.
local function rotadakiYer(yol, px, py, gidis)
    local eniyi, gidilen = nil, 0
    for i = 1, #yol - 1 do
        local a, b = yol[i], yol[i + 1]
        local boy = uzaklik(a.x, a.y, b.x, b.y)
        if math.abs(duzelt(yonu(a, b) - gidis)) < 50 then
            local oran = arada(((px - a.x) * (b.x - a.x) + (py - a.y) * (b.y - a.y)) / (boy * boy), 0, 1)
            local x, y = a.x + (b.x - a.x) * oran, a.y + (b.y - a.y) * oran
            local sapma = uzaklik(px, py, x, y)
            if sapma < 12 and (not eniyi or sapma < eniyi.sapma) then
                eniyi = { sapma = sapma, sira = i, x = x, y = y, z = a.z + (b.z - a.z) * oran }
            end
        end
        gidilen = gidilen + boy
        if gidilen > 70 then break end
    end
    return eniyi
end

-- Geçilen yol ile önümüzdeki rotayı tek çizgi yapar.
-- Dönen değerler: çizgi, aracın çizginin kaçıncı metresinde olduğu, rotanın geriyi gösterip göstermediği.
local function tekCizgi(rota, px, py, pz)
    local arka, arkaBoy = izinSonu(px, py, 32)
    local arac = { x = px, y = py, z = pz }
    -- Araç rotaya bağlanmadan yalnızca rota kullanılırsa araç, çizginin başlangıcından bu kadar geridedir.
    local basaUzaklik = uzaklik(px, py, rota.yol[1].x, rota.yol[1].y)
    if arkaBoy < 15 then return rota.yol, -basaUzaklik, false end

    local gidis = yonu(arka[1], arac)
    local yer = rotadakiYer(rota.yol, px, py, gidis)
    local cizgi = {}
    if yer then
        -- Araç şeridinde, rota yolun ortasında olabilir: iz yana kaydırılır ki arada sahte bir kıvrım oluşmasın.
        local kx, ky = yer.x - px, yer.y - py
        for _, n in ipairs(arka) do cizgi[#cizgi + 1] = { x = n.x + kx, y = n.y + ky, z = n.z } end
        cizgi[#cizgi + 1] = { x = yer.x, y = yer.y, z = yer.z }
        for i = yer.sira + 1, #rota.yol do cizgi[#cizgi + 1] = rota.yol[i] end
        return cizgi, arkaBoy, false
    end

    -- Rota arabanın gerisini mi gösteriyor? 20 metre ilerisine bakılır.
    local hedef, gidilen = rota.yol[#rota.yol], 0
    for i = 2, #rota.yol do
        gidilen = gidilen + uzaklik(rota.yol[i - 1].x, rota.yol[i - 1].y, rota.yol[i].x, rota.yol[i].y)
        if gidilen >= 20 then
            hedef = rota.yol[i]
            break
        end
    end
    local sapma = math.abs(duzelt(yonu(arac, hedef) - gidis))
    if sapma > 120 then
        return rota.yol, -basaUzaklik, sapma > 140 and uzaklik(px, py, hedef.x, hedef.y) > 15
    end
    -- Rota hemen yanımızda başlıyorsa oraya çizilecek kısa yan çizgi sahte bir köşe olurdu.
    if basaUzaklik < 12 then return rota.yol, -basaUzaklik, false end
    for _, n in ipairs(arka) do cizgi[#cizgi + 1] = n end
    cizgi[#cizgi + 1] = arac
    for _, n in ipairs(rota.yol) do cizgi[#cizgi + 1] = n end
    return cizgi, arkaBoy, false
end

-- Çizgiyi eşit aralıklı noktalara böler.
local ADIM = 4
local function esitle(cizgi)
    local cikan, gidilen = {}, 0
    for i = 1, #cizgi - 1 do
        local a, b = cizgi[i], cizgi[i + 1]
        local boy = uzaklik(a.x, a.y, b.x, b.y)
        while boy > 0 and #cikan * ADIM <= gidilen + boy do
            local t = (#cikan * ADIM - gidilen) / boy
            cikan[#cikan + 1] = { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t }
        end
        gidilen = gidilen + boy
    end
    return cikan
end

-- Her noktada yolun kaç derece döndüğü.
local function kivrimlar(n)
    local k = {}
    for i = 1, #n do k[i] = 0 end
    for i = 2, #n - 1 do k[i] = duzelt(yonu(n[i], n[i + 1]) - yonu(n[i - 1], n[i])) end
    return k
end

local function topla(k, bas, son)
    local t = 0
    for i = math.max(1, bas), math.min(#k, son) do t = t + k[i] end
    return t
end

-- Dönüşleri bulur: en çok dönülen 24 metrelik parçayı alır, onu çizgiden siler, kalanlarda aramayı sürdürür.
local PENCERE = 3 -- iki yana adım sayısı
local function donusleriBul(n)
    local ham = kivrimlar(n)
    local kalan = {}
    for i = 1, #ham do kalan[i] = ham[i] end

    local bulunan = {}
    for _ = 1, 24 do
        local yer, tepe = nil, AYAR.enHafif
        for i = 1, #kalan do
            local t = math.abs(topla(kalan, i - PENCERE, i + PENCERE))
            if t > tepe then yer, tepe = i, t end
        end
        if not yer then break end

        local bas, son = math.max(1, yer - PENCERE), math.min(#kalan, yer + PENCERE)
        local isaret = topla(kalan, bas, son) > 0 and 1 or -1
        -- Geniş köşenin pencere dışında kalan ucu da aynı dönüştür.
        for _ = 1, 3 do
            if bas > 1 and kalan[bas - 1] * isaret >= 3 then bas = bas - 1 end
            if son < #kalan and kalan[son + 1] * isaret >= 3 then son = son + 1 end
        end

        local aci, agirlik, orta, sik = topla(kalan, bas, son), 0, 0, 0
        for i = bas, son do
            local pay = math.max(0, kalan[i] * isaret)
            agirlik, orta = agirlik + pay, orta + pay * i
            sik = math.max(sik, math.abs(topla(kalan, math.max(bas, i - 2), math.min(son, i + 2))))
        end
        orta = orta / agirlik
        -- Dönüşün ortadaki yüzde 70'i kaç metreye yayılıyor? Köşede birkaç metre, virajda onlarca metre.
        local birikim, yayBas, yaySon = 0, nil, son
        for i = bas, son do
            birikim = birikim + math.max(0, kalan[i] * isaret)
            if not yayBas and birikim >= agirlik * 0.15 then yayBas = i end
            if birikim >= agirlik * 0.85 then
                yaySon = i
                break
            end
        end

        local keskin = tepe >= AYAR.keskinDonus
        local gecerli = keskin
        if not keskin then
            -- Hafif dönüş ancak bir anda yapılıyorsa sayılır. Öncesi ya da sonrası da dönüyorsa yol zaten virajlıdır.
            local cevre = math.max(topla(ham, bas - 10, bas - 1) * isaret, topla(ham, son + 1, son + 10) * isaret)
            gecerli = sik >= math.abs(aci) * 0.8 and cevre <= math.abs(aci) * 0.6
        end
        if gecerli then
            local i = arada(math.floor(orta + 0.5), 1, #n)
            bulunan[#bulunan + 1] = {
                metre = (orta - 1) * ADIM, sira = i, x = n[i].x, y = n[i].y,
                z = n[i].z, aci = aci, keskin = keskin, gecersiz = false, yay = (yaySon - yayBas) * ADIM,
            }
        end
        for i = bas, son do kalan[i] = 0 end
    end
    table.sort(bulunan, function(a, b) return a.metre < b.metre end)

    -- Keskin dönüşün dibindeki hafif kıvrım o dönüşün parçasıdır.
    local sade = {}
    for _, d in ipairs(bulunan) do
        local yanasik = false
        for _, o in ipairs(bulunan) do
            if not d.keskin and o.keskin and math.abs(o.metre - d.metre) <= 40 then yanasik = true end
        end
        if not yanasik then sade[#sade + 1] = d end
    end

    -- Bir sağa bir sola hafifçe kıvrılıp aynı yöne devam eden yol yalnızca şerit kaymasıdır.
    for i = 2, #sade do
        local a, b = sade[i - 1], sade[i]
        if not a.keskin and not b.keskin and a.aci * b.aci < 0 and b.metre - a.metre <= 50
            and math.abs(topla(ham, a.sira - 5, b.sira + 5)) < 10 then
            a.gecersiz, b.gecersiz = true, true
        end
    end
    return sade, ham
end

-- ───────────────────────── Yol ayrımı ─────────────────────────
-- Rotadan ayrılan başka bir yol var mı diye, 10 metrede bir iki yana 30 metre bakılır.

local kesitler = {} -- hesaplanmış kesitler; aynı yer aynı yönde yeniden sorulmaz
local yeniKesit = 0 -- bu okumada oyuna sorulan kesit sayısı; her biri 32 çağrıdır
local refujler = {} -- kapanıp yeniden açılan orta refüjler

local function kesitAl(n, yon, aracZ)
    local anahtar = math.floor(n.x / 5) .. ":" .. math.floor(n.y / 5)
    local eski = kesitler[anahtar]
    -- Ters yönde sağ ile sol yer değiştirir; üst geçitte ise aynı noktada başka bir yol vardır.
    if eski and math.abs(duzelt(eski.yon - yon)) < 30 and math.abs(eski.z - n.z) < 5 then return eski end
    local z = math.abs(n.z - aracZ) <= 60 and n.z or aracZ
    local ux, uy = math.cos(math.rad(yon)), math.sin(math.rad(yon))
    local kesit = { saat = saat, yon = yon, z = n.z }
    for yan = -1, 1, 2 do -- -1 sol, 1 sağ
        local durum, icte, oncekiYol = { genislik = 0, komsu = nil }, true, false
        for m = 0, 30, 2 do
            local yolMu = oyun("PATH::IS_POINT_ON_ROAD", "v3->b", n.x + uy * yan * m, n.y - ux * yan * m, z) == true
            if icte then
                if yolMu then
                    durum.genislik = m + 2
                    oncekiYol = true
                elseif oncekiYol or m >= 4 then
                    icte = false -- kendi yolumuz bitti, arada boşluk var
                end
            elseif yolMu then
                durum.komsu = m -- boşluktan sonraki ilk yol
                break
            end
        end
        kesit[yan] = durum
    end
    kesitler[anahtar] = kesit
    yeniKesit = yeniKesit + 1
    return kesit
end

local function yakinRefuj(x, y)
    for _, r in ipairs(refujler) do
        if saat - r.saat < 60 and uzaklik(r.x, r.y, x, y) < 25 then return r end
    end
    return nil
end

-- Komşu yol giderek uzaklaşıyorsa ayrım vardır.
local function uzaklasiyor(liste, i, yan)
    local ilk, once = liste[i].kesit[yan].komsu, liste[i - 1].kesit[yan].komsu
    if not ilk or ilk > 14 or (once and once <= ilk + 2) then return false end
    local son, adet = ilk, 1
    for j = i + 1, math.min(#liste, i + 5) do
        local m = liste[j].kesit[yan].komsu
        if not m or m < son or m > son + 8 then break end
        son, adet = m, adet + 1
    end
    return adet >= 4 and son - ilk >= 4
end

-- Kendi yolumuz ikiye bölünüyor (öbür yarısı alçalıyor ya da yükseliyor): karşı yönden önce yeni bir boşluk belirir.
local function bolunuyor(liste, i)
    local yeni, once = liste[i].kesit[-1].komsu, liste[i - 1].kesit[-1]
    if not yeni or not once.komsu or yeni > once.komsu - 4 or yeni >= once.genislik then return false end
    for j = i + 1, i + 4 do
        local m = liste[j] and liste[j].kesit[-1].komsu
        if not m or math.abs(m - yeni) > 2 then return false end
    end
    if yakinRefuj(liste[i].x, liste[i].y) then return false end
    for j = math.max(1, i - 9), i - 2 do
        local m = liste[j].kesit[-1].komsu
        if m and math.abs(m - yeni) <= 2 then
            -- Aynı boşluk az önce de vardı: refüj, dönüş yeri için kapanıp açılmış.
            refujler[#refujler + 1] = { x = liste[i].x, y = liste[i].y, saat = saat }
            if #refujler > 20 then table.remove(refujler, 1) end
            return false
        end
    end
    return true
end

-- Aracın önündeki kesitler ve rotanın sonuna kadar varıp varmadıkları. Her okumada en çok 7 yeni kesit hesaplanır.
local function kesitleriAl(n, aracMetre, aracZ)
    local liste = {}
    yeniKesit = 0
    local i = math.floor(aracMetre / ADIM + 0.5) + 3
    while i + 2 <= #n and (i - 1) * ADIM - aracMetre < 220 and yeniKesit < 7 do
        if i > 2 then
            local kesit = kesitAl(n[i], yonu(n[i - 2], n[i + 2]), aracZ)
            liste[#liste + 1] = { x = n[i].x, y = n[i].y, sira = i, metre = (i - 1) * ADIM, kesit = kesit }
        end
        i = i + (#liste % 2 == 0 and 2 or 3) -- ortalama 10 metre
    end
    return liste, i + 2 > #n
end

-- Öbür yol giderek uzaklaşıyor mu? Karşı şerit hep aynı uzaklıkta kalır.
local function acilanYol(sirali, yan)
    local ilk, son, adet = nil, nil, 0
    for _, kesit in ipairs(sirali) do
        local m = kesit[yan].komsu
        if m and son and m >= son and m <= son + 12 then
            son, adet = m, adet + 1
        else
            ilk, son, adet = m, m, m and 1 or 0
        end
        if adet >= 2 and son - ilk >= 4 then return true end
    end
    return false
end

-- Hafif kıvrımda öbür tarafa giden bir yol var mı? Yoksa yol yalnızca kıvrılıyordur ve bir şey söylenmez.
-- Kıvrımın ötesi henüz görülmediyse nil döner.
local function oburYolVar(n, liste, sonaVardi, d, aracMetre, aracZ)
    if d.metre - aracMetre > 180 then return nil end
    local yan = d.aci < 0 and -1 or 1 -- sağa kıvrılırken solda, sola kıvrılırken sağda aranır
    local uzak, yakin, yolGoruldu, yarim = {}, {}, false, false
    for _, yer in ipairs(liste) do
        if yer.metre >= d.metre - 10 and yer.metre <= d.metre + 100 then
            uzak[#uzak + 1] = yer.kesit
            yolGoruldu = yolGoruldu or yer.kesit[-1].genislik > 0 or yer.kesit[1].genislik > 0
        end
    end
    if acilanYol(uzak, yan) then return true end
    -- Geniş çatalda öbür yol 30 metrelik görüşten hemen çıkar; kıvrımın dibine 4 metrede bir bakılır.
    for i = math.max(3, d.sira + 1), math.min(#n - 2, d.sira + 8) do
        if yeniKesit >= 9 then
            yarim = true -- kalanına sonraki okumada bakılır
            break
        end
        yakin[#yakin + 1] = kesitAl(n[i], yonu(n[i - 2], n[i + 2]), aracZ)
    end
    if acilanYol(yakin, yan) then return true end
    -- Öbür yol dike yakın ayrılıyorsa arada boşluk görünmez, yolumuz bir anda genişler.
    if math.abs(d.aci) >= 24 and #uzak > 0 then
        local dar, genis = math.huge, 0
        for _, kesit in ipairs(uzak) do dar = math.min(dar, kesit[yan].genislik) end
        for _, kesit in ipairs(yakin) do genis = math.max(genis, kesit[yan].genislik) end
        if genis - dar >= 10 then return true end
    end
    if yarim or not sonaVardi and (#liste == 0 or liste[#liste].metre < d.metre + 60) then return nil end
    return not yolGoruldu -- oyun burada yol bilgisi vermiyorsa susmak yerine söylenir
end

local function ayrimBul(liste, ham)
    for j = 2, #liste do
        local yer = liste[j]
        local taraf = nil
        if uzaklasiyor(liste, j, 1) then
            taraf = "soldan"
        elseif uzaklasiyor(liste, j, -1) then
            -- Soldaki yol karşı yön olabilir; rotanın gerçekten sağa ayrılıyor olması gerekir.
            if topla(ham, yer.sira - 6, yer.sira + 11) <= -4 then taraf = "sagdan" end
        elseif bolunuyor(liste, j) then
            taraf = "sagdan"
        end
        if taraf then return { x = yer.x, y = yer.y, metre = yer.metre, taraf = taraf } end
    end
    return nil
end

-- ───────────────────────── Kavşak ve dönel kavşak ─────────────────────────

local function yolMu(x, y, z) return oyun("PATH::IS_POINT_ON_ROAD", "v3->b", x, y, z) == true end

-- Bir çemberin `bas` derecesinden başlayıp saat yönünün tersine `aci` derece boyunca kestiği yollar.
-- Aralarında `bosluk` dereceden az olan parçalar aynı yolun iki şerididir. Değerler başlangıca göre derecedir.
local function kesilenYollar(cx, cy, z, r, bas, aci, adim, bosluk)
    local yollar, son = {}, nil
    for d = 0, aci + adim * 0.5, adim do
        local t = math.rad(bas + d)
        if yolMu(cx + r * math.cos(t), cy + r * math.sin(t), z) then
            if son and d - son.son <= bosluk then
                son.son = d
            else
                son = { bas = d, son = d }
                yollar[#yollar + 1] = son
            end
        end
    end
    return yollar
end

-- Geniş bir dönüşte başka yol da var mı, yoksa yol yalnızca kıvrılıyor mu? Emin olunamazsa true döner.
local function kavsakMi(n, d)
    for _, r in ipairs({ 24, 34 }) do
        -- Rotanın çemberi kestiği iki yer: geldiğimiz ve gideceğimiz yol
        local once, sonra = d.sira, d.sira
        while once > 1 and uzaklik(d.x, d.y, n[once].x, n[once].y) < r do once = once - 1 end
        while sonra < #n and uzaklik(d.x, d.y, n[sonra].x, n[sonra].y) < r do sonra = sonra + 1 end
        local gelis = math.deg(math.atan2(n[once].y - d.y, n[once].x - d.x))
        local gidis = (math.deg(math.atan2(n[sonra].y - d.y, n[sonra].x - d.x)) - gelis) % 360
        local yollar = kesilenYollar(d.x, d.y, d.z, r, gelis, 350, 10, 20)
        local gelisVar, gidisVar, baska = false, false, false
        for _, yol in ipairs(yollar) do
            local gelisMi = yol.bas <= 10 or yol.son >= 340
            local gidisMi = gidis >= yol.bas - 12 and gidis <= yol.son + 12
            gelisVar, gidisVar = gelisVar or gelisMi, gidisVar or gidisMi
            if not gelisMi and not gidisMi then baska = true end
        end
        if baska or not (gelisVar and gidisVar) then return true end
    end
    return false
end

-- Üç nokta kümesinden değil, bütün yaydan geçen en uygun çember (Kåsa yöntemi).
local function cemberBul(n, bas, son)
    local adet = son - bas + 1
    local mx, my = 0, 0
    for i = bas, son do mx, my = mx + n[i].x / adet, my + n[i].y / adet end
    local xx, xy, yy, xk, yk = 0, 0, 0, 0, 0
    for i = bas, son do
        local x, y = n[i].x - mx, n[i].y - my
        local k = x * x + y * y
        xx, xy, yy, xk, yk = xx + x * x, xy + x * y, yy + y * y, xk + x * k, yk + y * k
    end
    local payda = 2 * (xx * yy - xy * xy)
    if math.abs(payda) < 1e-6 then return nil end
    local cx, cy = mx + (xk * yy - yk * xy) / payda, my + (yk * xx - xk * xy) / payda
    local r, sapma = 0, 0
    for i = bas, son do r = r + uzaklik(cx, cy, n[i].x, n[i].y) / adet end
    for i = bas, son do sapma = math.max(sapma, math.abs(uzaklik(cx, cy, n[i].x, n[i].y) - r)) end
    if sapma > math.max(2.5, r * 0.12) then return nil end
    return cx, cy, r
end

-- Rota dönel kavşağa sağa kırılarak girer, sola dönen bir yay çizer ve yine sağa kırılarak çıkar.
-- İkinci değer: ucu henüz görünmeyen, dönel olabilecek yayın başladığı metre (yoksa nil).
local function donelAdaylari(n, ham)
    local adaylar, yarim, i = {}, nil, 3
    while i <= #n - 3 do
        local son = i
        if ham[i] >= 1.5 then
            local toplam, bosluk, k = 0, 0, i
            while k <= #n - 2 and bosluk <= 4 and ham[k] > -6 do
                if ham[k] >= 1.5 then
                    toplam, son, bosluk = toplam + ham[k], k, 0
                else
                    bosluk = bosluk + 1
                end
                k = k + 1
            end
            local girisVar = topla(ham, i - 5, i - 1) <= -20
            if girisVar and son > #n - 10 then yarim = (i - 1) * ADIM end
            if toplam >= 40 and son - i >= 2 and girisVar and topla(ham, son + 1, son + 5) <= -20 then
                local cx, cy, r = cemberBul(n, i, son)
                if cx and r >= 8 and r <= 50 then
                    adaylar[#adaylar + 1] = { x = cx, y = cy, z = n[i].z, r = r, bas = i, son = son, aci = toplam }
                end
            end
        end
        i = son + 1
    end
    return adaylar, yarim
end

-- Aday gerçekten dönel kavşak mı ve kaçıncı çıkıştan çıkılıyor? Değilse ya da sayılamıyorsa nil.
local function cikisSay(n, a)
    local halka, orta = 0, 0
    for d = 0, 345, 15 do
        local t = math.rad(d)
        if yolMu(a.x + a.r * math.cos(t), a.y + a.r * math.sin(t), a.z) then halka = halka + 1 end
        if d % 90 == 0 and yolMu(a.x + a.r * 0.3 * math.cos(t), a.y + a.r * 0.3 * math.sin(t), a.z) then orta = orta + 1 end
    end
    if halka < 19 or orta > 1 then return nil end -- 24 noktanın en az beşte dördü yol, ortası ada olmalı

    local dis = a.r + 14
    local once, sonra = a.bas, a.son
    while once > 1 and uzaklik(a.x, a.y, n[once].x, n[once].y) < dis do once = once - 1 end
    while sonra < #n and uzaklik(a.x, a.y, n[sonra].x, n[sonra].y) < dis do sonra = sonra + 1 end
    local giris = math.deg(math.atan2(n[once].y - a.y, n[once].x - a.x))
    local cikis = (math.deg(math.atan2(n[sonra].y - a.y, n[sonra].x - a.x)) - giris) % 360
    if cikis < 20 or (a.aci > 230 and cikis < 90) then cikis = cikis + 360 end -- geldiğimiz yoldan geri çıkış

    local sayi, sonYol = 0, nil
    for _, yol in ipairs(kesilenYollar(a.x, a.y, a.z, dis, giris, cikis, 5, math.deg(12 / dis))) do
        if yol.bas > 10 then sayi = sayi + 1 end -- ilk parça geldiğimiz yoldur
        sonYol = yol
    end
    if sayi < 1 or sayi > 4 or not sonYol or cikis - sonYol.son > 12 then return nil end
    return sayi
end

-- ───────────────────────── Yolculuk: ne zaman ne söylenecek ─────────────────────────

local gezi = nil
local function yeniGezi(son)
    return {
        hedefX = son.x, hedefY = son.y,
        basladi = false, vardi = false,
        kalan = nil, -- bir önceki okumadaki kalan yol
        rotaYok = nil, -- rotanın kaybolduğu an
        yeniRota = -100, geriDon = -100, geriSayi = 0,
        sicrama = 0, -- kalan yolun üst üste kaç okumadır eskisinden uzun olduğu
        doneller = {}, -- görülen dönel kavşaklar ve dönel sanılıp öyle çıkmayan yerler
        donusler = {}, -- izlenen dönüşler
        ayrimlar = {}, -- söylenmiş yol ayrımları
        sonTaraf = nil, sonTarafSaat = -100,
        duzBekle = nil, -- son dönüşün geçildiği an
    }
end

-- Bulunan dönüşü önceki okumalardakiyle eşleştirir; böylece her dönüş bir kez söylenir.
local function izle(d, ileride)
    local eski, enYakin = nil, 18
    for _, k in ipairs(gezi.donusler) do
        local ara = uzaklik(k.x, k.y, d.x, d.y)
        if k.saat < saat and ara < enYakin and (k.aci * d.aci > 0) then eski, enYakin = k, ara end
    end
    if eski then
        eski.saat = saat
        if eski.soylendi then return eski end
        -- Uzaktan önemsiz görünen kıvrım yaklaşınca keskin çıkabilir; o zaman yeniden geçerli olur.
        if d.keskin then
            eski.bos = false
        elseif d.gecersiz then
            eski.bos = true
        end
        -- Yalnızca yerinde duran dönüş gerçektir; sahte olan arabayla birlikte ilerler.
        if enYakin <= 6 then eski.sayi = eski.sayi + 1 end
        eski.x, eski.y, eski.aci = d.x, d.y, d.aci
        return eski
    end
    local yeni = { x = d.x, y = d.y, aci = d.aci, saat = saat, sayi = 1, bos = d.gecersiz }
    -- İlk kez burnumuzun dibinde görülen hafif kıvrım güvenilir değildir.
    if ileride < 25 and not d.keskin then yeni.bos = true end
    for _, k in ipairs(gezi.donusler) do
        if k.soylendi and k.aci * d.aci > 0 and uzaklik(k.x, k.y, d.x, d.y) < 28 then yeni.soylendi = true end
    end
    gezi.donusler[#gezi.donusler + 1] = yeni
    return yeni
end

local function unut(px, py)
    for i = #gezi.donusler, 1, -1 do
        local k = gezi.donusler[i]
        if saat - k.saat > 90 or uzaklik(px, py, k.x, k.y) > 450 then table.remove(gezi.donusler, i) end
    end
    for i = #gezi.doneller, 1, -1 do
        local k = gezi.doneller[i]
        if saat - k.saat > 90 or uzaklik(px, py, k.x, k.y) > 450 then table.remove(gezi.doneller, i) end
    end
    for i = #gezi.ayrimlar, 1, -1 do
        if saat - gezi.ayrimlar[i].saat > 90 then table.remove(gezi.ayrimlar, i) end
    end
end

local function azOnceSoylendi(taraf) return gezi.sonTaraf == taraf and saat - gezi.sonTarafSaat < 6 end
local function tarafiYaz(taraf) gezi.sonTaraf, gezi.sonTarafSaat = taraf, saat end

-- Dönüşten ne kadar önce konuşulacağı hıza bağlıdır.
-- Cümle bittikten sonra fren yapacak yol da kalmalıdır; o yol hızın karesiyle uzar.
local function donMesafesi(hiz) return arada(math.max(hiz * 3 + 10, hiz * 2 + hiz * hiz / 16), 38, 330) end
local function hafifMesafesi(hiz) return arada(hiz * 4 + 20, 45, 140) end
-- Dönel kavşak cümlesi 2,5 saniye sürer; daha erken başlar.
local function donelMesafesi(hiz) return arada(math.max(hiz * 4 + 20, hiz * 3.4 + hiz * hiz / 16), 55, 330) end

-- Önümüzdeki dönel kavşakları bulur ve sıradaki manevralar arasına ekler. Her kavşak bir kez incelenir.
local function donelleriIzle(n, ham, aracMetre, manevralar)
    local adaylar, yarim = donelAdaylari(n, ham)
    for _, a in ipairs(adaylar) do
        local ileride = (a.bas - 1) * ADIM - aracMetre
        local kayit = nil
        for _, k in ipairs(gezi.doneller) do
            if uzaklik(k.x, k.y, a.x, a.y) < 15 then kayit = k end
        end
        -- Uzaktaki yolun bilgisi eksik gelebilir; olumsuz sonuç yaklaşınca bir kez daha denenir.
        if not kayit then
            kayit = { x = a.x, y = a.y, kesin = false, bakildi = false }
            gezi.doneller[#gezi.doneller + 1] = kayit
        end
        if not kayit.cikis and not kayit.kesin and (ileride < 150 or ileride <= 220 and not kayit.bakildi) then
            kayit.cikis, kayit.bakildi, kayit.kesin = cikisSay(n, a), true, ileride < 150
        end
        kayit.saat = saat
        if not kayit.soylendi then
            kayit.r, kayit.giris, kayit.cikisYeri = a.r, n[a.bas], n[a.son]
        end
    end
    for _, k in ipairs(gezi.doneller) do
        if k.cikis or not k.kesin then
            -- Kavşağın içindeyken yay artık görünmez; giriş ve çıkış rotadaki yerinden bulunur.
            local giris, cikis = nil, nil
            for i = 1, #n do
                if uzaklik(n[i].x, n[i].y, k.giris.x, k.giris.y) < 4 then giris = giris or i end
                if uzaklik(n[i].x, n[i].y, k.cikisYeri.x, k.cikisYeri.y) < 4 then cikis = i end
            end
            local gecis = cikis and (cikis - 1) * ADIM - aracMetre or -100
            if gecis > 0 then
                k.saat = saat
                manevralar[#manevralar + 1] = {
                    x = k.giris.x, y = k.giris.y, aci = -90, kayit = k, donel = true, gecis = gecis,
                    ileride = giris and (giris - 1) * ADIM - aracMetre or 0,
                }
            end
        end
    end
    return yarim
end

-- Dönel kavşağın içindeki ya da ağzındaki kıvrımlar ayrıca söylenmez.
-- Henüz incelenmemiş adayınkiler de bekletilir; yoksa uzaktan "sağa dönün" denirdi.
local function donelIcinde(x, y, hafif)
    for _, k in ipairs(gezi.doneller) do
        if (k.cikis or not k.kesin) and uzaklik(k.x, k.y, x, y) < k.r + (hafif and 32 or 14) then return true end
    end
    return false
end

local function ayrimiSoyle(ayrim, donusler, aracMetre, hiz)
    if not ayrim or hiz <= 3 then return false end
    local ileride = ayrim.metre - aracMetre
    if ileride > hafifMesafesi(hiz) or azOnceSoylendi(ayrim.taraf) then return false end
    if ileride < hiz * 1.6 + 8 then return false end -- cümle bitmeden ayrım geçilir; geç söylenen yön yanıltır
    for _, d in ipairs(donusler) do
        -- Ayrımdan hemen sonra ters yöne dönülecekse ayrım çoğunlukla dönüş şerididir; "sağdan devam edin" yanıltır.
        local ara = d.ileride - ileride
        if not d.donel and math.abs(d.aci) >= AYAR.donSiniri and ara > 0 and ara < 200 and (d.aci < 0) ~= (ayrim.taraf == "sagdan") then
            return false
        end
    end
    for _, a in ipairs(gezi.ayrimlar) do
        if uzaklik(a.x, a.y, ayrim.x, ayrim.y) < 45 then return false end
    end
    if donelIcinde(ayrim.x, ayrim.y, true) then return false end
    for _, d in ipairs(donusler) do -- kavşağın dibindeki ek şerit ayrım değildir
        if uzaklik(d.x, d.y, ayrim.x, ayrim.y) < 60 then return false end
    end
    for _, k in ipairs(gezi.donusler) do -- hafif dönüşte iki yolun arası ancak ileride açılır; bu, söylenen ayrımın kendisidir
        if k.soylendi and k.ayrim and uzaklik(k.x, k.y, ayrim.x, ayrim.y) < 100 then return false end
    end
    if ses.soyle(ayrim.taraf, ONEMLI, string.format("yol ayrımı, %.0f m", ileride)) then
        gezi.ayrimlar[#gezi.ayrimlar + 1] = { x = ayrim.x, y = ayrim.y, saat = saat }
        tarafiYaz(ayrim.taraf)
        gezi.duzBekle = saat
    end
    return true
end

-- Sıradaki dönüşü söyler. Söylenmemiş ilk dönüşün uzaklığını döndürür (yoksa nil).
local function donusuSoyle(donusler, hiz)
    local onceki, bekleyen = nil, 0 -- söylenmiş ama henüz yapılmamış son manevra ve böylelerinin sayısı
    for _, d in ipairs(donusler) do
        local gecis = d.gecis or d.ileride
        if d.kayit.soylendi then
            -- "Ardından" ile haber verilen dönüş, sırası gelince bir kez daha söylenir.
            if d.kayit.ardindan and bekleyen == 0 and d.ileride > math.max(8, hiz * 0.9) then
                if ses.soyle(d.aci < 0 and "sag" or "sol", ONEMLI, string.format("%.0f m, sırası geldi, dönüş %.0f, %.0f", d.ileride, d.x, d.y)) then
                    d.kayit.ardindan = false
                end
                return d.ileride
            end
            if gecis > -3 then -- köşe gerçekten geçilene kadar sıra onundur
                gezi.duzBekle = saat
                onceki = { gecis = gecis, donel = d.donel, hafif = math.abs(d.aci) < AYAR.donSiniri, zincir = d.kayit.zincir }
                bekleyen = bekleyen + 1
            end
        elseif d.ileride > 4 then
            local onuBekle = bekleyen > 0
            local buyukluk = math.abs(d.aci)
            local sagMi = d.aci < 0
            local hafif = buyukluk < AYAR.donSiniri
            local uMu = buyukluk >= AYAR.uDonusu
            local taraf = sagMi and "sagdan" or "soldan"
            local sebep = string.format("%.0f m, %.0f derece, dönüş %.0f, %.0f", d.ileride, buyukluk, d.x, d.y)

            -- Peş peşe iki dönüş: ikincisi, ilkinin hemen ardından söylenir. Üçüncüsü asla: sıradaki dönüş yapılmadan
            -- daha sonrakinin yönü duyulursa oyuncu yanlış yöne döner. İlk dönüşe çok az kaldıysa da söylenmez.
            if onuBekle and d.ileride - onceki.gecis < 45 then
                if bekleyen == 1 and onceki.gecis > hiz * 1.5 + 4 and not onceki.zincir
                    and not (d.donel or onceki.donel or hafif or onceki.hafif or uMu)
                    and ses.soyle(sagMi and "ardindanSag" or "ardindanSol", ONEMLI, sebep) then
                    d.kayit.soylendi, d.kayit.ardindan, d.kayit.zincir = true, true, true
                    tarafiYaz(taraf)
                    gezi.duzBekle = saat
                end
                return d.ileride
            end
            -- Sıradaki dönüş yapılmadan sonraki söylenmez.
            if onuBekle and not (hafif and onceki.hafif) then return d.ileride end

            if d.donel then
                -- Henüz incelenmediyse ardındaki dönüşler de bekler.
                if d.kayit.cikis and d.ileride <= donelMesafesi(hiz)
                    and ses.soyle("donel" .. d.kayit.cikis, ONEMLI, string.format("%.0f m, dönel kavşak %.0f, %.0f", d.ileride, d.x, d.y)) then
                    d.kayit.soylendi = true
                    gezi.duzBekle = saat
                end
                return d.ileride
            end
            if d.ileride <= (hafif and hafifMesafesi(hiz) or donMesafesi(hiz)) then
                if hafif and (azOnceSoylendi(taraf) or d.ileride < hiz * 1.2) then
                    d.kayit.soylendi = true
                    return d.ileride
                end
                local ad = taraf
                if uMu then
                    ad = "geriDon"
                elseif not hafif then
                    ad = sagMi and "sag" or "sol"
                end
                if ses.soyle(ad, ONEMLI, sebep) then
                    d.kayit.soylendi = true
                    tarafiYaz(taraf)
                    gezi.duzBekle = saat
                end
            elseif not hafif and not uMu and not d.kayit.onceden and not onuBekle then
                if d.ileride >= 270 and d.ileride <= 320 and hiz >= 10 and not d.belirsiz
                    -- Çok hızlıyken bu cümle bitmeden "dönün" demek gerekir; o zaman hiç başlanmaz.
                    and d.ileride - hiz * 2.6 > donMesafesi(hiz) then
                    d.kayit.onceden = ses.soyle(sagMi and "sag300" or "sol300", SIRADAN, sebep)
                elseif d.ileride >= 90 and d.ileride <= 120 and hiz >= 6 and d.ileride - hiz * 2 > donMesafesi(hiz) then
                    -- 300 metrede haber verilemeyen dönüş (önündeki dönüşe çok yakındı)
                    d.kayit.onceden = ses.soyle(sagMi and "sag100" or "sol100", SIRADAN, sebep)
                end
            end
            return d.ileride
        end
    end
    return nil
end

local function rotaYokken(px, py, hiz)
    if not gezi then return end
    -- Oyun, hedefe sürerken rotayı biraz erken kaldırabilir. Araç duruyorsa işareti oyuncu silmiştir.
    if hiz > 1 and not gezi.vardi and gezi.kalan and gezi.kalan < 60 and uzaklik(px, py, gezi.hedefX, gezi.hedefY) < 60 then
        gezi.vardi = ses.soyle("vardin", ONEMLI)
    end
    -- Oyun yeniden hesaplarken rota bir an kaybolur; 4 saniye beklenir.
    gezi.rotaYok = gezi.rotaYok or saat
    if saat - gezi.rotaYok > 4 then gezi = nil end
end

local function yonlendir(rota, px, py, pz, hiz)
    if not rota then return rotaYokken(px, py, hiz) end
    if not gezi or uzaklik(gezi.hedefX, gezi.hedefY, rota.son.x, rota.son.y) > 40 then gezi = yeniGezi(rota.son) end
    gezi.rotaYok = nil
    if gezi.vardi then return end

    if rota.kalan < 30 then
        -- Hedef yeni değiştiyse uzunluk bir an sıfır gelir; gerçekten yakın mıyız?
        if uzaklik(px, py, rota.son.x, rota.son.y) <= 60 then
            gezi.vardi = ses.soyle("vardin", ONEMLI)
        else
            gezi.kalan = nil
        end
        return
    end
    if not gezi.basladi then
        if rota.kalan > 60 then gezi.basladi = ses.soyle("basladi", ONEMLI) end
        gezi.kalan = rota.kalan
        return
    end
    if gezi.kalan and rota.kalan - gezi.kalan > 80 then
        -- Uzunluk tek okumalığına yanlış gelebilir; rota ancak iki okuma üst üste uzunsa değişmiştir.
        gezi.sicrama = gezi.sicrama + 1
        if gezi.sicrama >= 2 then
            gezi.sicrama, gezi.kalan = 0, rota.kalan
            gezi.donusler, gezi.doneller, gezi.duzBekle = {}, {}, nil
            if saat - gezi.yeniRota > 15 and ses.soyle("yeniRota", ONEMLI) then gezi.yeniRota = saat end
        end
    else
        gezi.sicrama, gezi.kalan = 0, rota.kalan
    end
    unut(px, py)

    local cizgi, aracMetre, geride = tekCizgi(rota, px, py, pz)
    gezi.geriSayi = (geride and hiz > 3) and gezi.geriSayi + 1 or 0
    if gezi.geriSayi >= 2 and saat - gezi.geriDon > 20 and not donelIcinde(px, py, true) then
        if ses.soyle("geriDon", SIRADAN, "rota geride kaldı") then gezi.geriDon = saat end
        return
    end

    local n = esitle(cizgi)
    if #n < 5 then return end
    local bulunan, ham = donusleriBul(n)
    local donusler = {}
    local yarimDonel = donelleriIzle(n, ham, aracMetre, donusler)
    -- Görüş sınırına denk gelen köşenin yalnızca yarısı okunmuştur; tamamı görünene kadar beklenir.
    local sinir = (#n - 1) * ADIM - 24
    local liste, sonaVardi = kesitleriAl(n, aracMetre, pz)
    local bakildi = false -- bir okumada en çok bir kavşak denetlenir
    for _, d in ipairs(bulunan) do
        local ileride = d.metre - aracMetre
        local hafif = math.abs(d.aci) < AYAR.donSiniri
        if ileride > -15 and not donelIcinde(d.x, d.y, hafif) and (d.metre < sinir or rota.kalan < AYAR.ileriBak - 50) then
            local kayit = izle(d, ileride)
            local gercek = true
            if hafif then
                if not kayit.ayrim then kayit.ayrim = oburYolVar(n, liste, sonaVardi, d, aracMetre, pz) end
                gercek = kayit.ayrim
            elseif d.yay >= AYAR.genisViraj and math.abs(d.aci) < AYAR.uDonusu then
                -- Geniş dönüş kavşaksız bir viraj olabilir. Uzaktan verilen karar yaklaşınca bir kez daha sınanır.
                if not kayit.kavsak and not bakildi and (not kayit.bakis or kayit.bakis - ileride > 100) then
                    kayit.kavsak, kayit.bakis, bakildi = kavsakMi(n, d), ileride, true
                end
                gercek = kayit.kavsak
            end
            if kayit.soylendi or (gercek and not kayit.bos and kayit.sayi >= 2) then
                donusler[#donusler + 1] = { x = d.x, y = d.y, aci = d.aci, ileride = ileride, kayit = kayit,
                    belirsiz = yarimDonel and math.abs(d.metre - yarimDonel) < 24 }
            end
        end
    end

    table.sort(donusler, function(a, b) return a.ileride < b.ileride end)
    if ayrimiSoyle(ayrimBul(liste, ham), donusler, aracMetre, hiz) then return end
    local siradaki = donusuSoyle(donusler, hiz)

    -- Dönüş geride kaldı ve önümüz uzun süre düz.
    if gezi.duzBekle and saat - gezi.duzBekle > 4 then
        if siradaki and siradaki < 350 then
            gezi.duzBekle = nil
        elseif rota.kalan > 400 and ses.soyle("duz", SIRADAN) then
            gezi.duzBekle = nil
        end
    end
end

-- ───────────────────────── Araç ─────────────────────────

-- Bu araçlar yol izlemez; içlerindeyken GPS susar.
local YOLSUZ = {
    "VEHICLE::IS_THIS_MODEL_A_BOAT",
    "VEHICLE::_IS_THIS_MODEL_A_JETSKI",
    "VEHICLE::IS_THIS_MODEL_A_PLANE",
    "VEHICLE::IS_THIS_MODEL_A_HELI",
}
local sonModel, sonModelYolda = nil, true
local function yoldaGiderMi(karakter)
    local arac = oyun("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", karakter, false)
    if not arac or not vise.native.handle_valid(arac) then return sonModelYolda end
    local model = oyun("ENTITY::GET_ENTITY_MODEL", "h->u64", arac)
    if model and model ~= sonModel then
        sonModel, sonModelYolda = model, true
        for _, soru in ipairs(YOLSUZ) do
            if oyun(soru, "u64->b", model) == true then sonModelYolda = false end
        end
        kaydet(sonModelYolda and "araç: yolda gider" or "araç: yolda gitmez, GPS susuyor")
    end
    return sonModelYolda
end

-- ───────────────────────── Ekran ve tuşlar ─────────────────────────

local bildirim = { metin = "", bitis = 0 }
-- Oyundaki yazı tipinde ğ, ş, ı ve İ yok ("?" çıkar); ekrana yazılan metinlerde bu harfler kullanılmaz.
local function goster(metin)
    bildirim.metin, bildirim.bitis = metin, vise.perf.now_ms() + 2500
    kaydet(metin)
end

local function sesiDegistir(fark)
    ses.duzey = arada(ses.duzey + fark, 1, 10)
    pcall(vise.storage.set, "ses", ses.duzey)
    goster("Joune GPS ses: " .. ses.duzey .. " / 10")
    ses.soyle("duz", SIRADAN, "ses örneği")
end

local function acKapat()
    ses.acik = not ses.acik
    if not ses.acik then ses.sustur() end
    pcall(vise.storage.set, "acik", ses.acik)
    goster(ses.acik and "Joune GPS: sesli" or "Joune GPS: sessiz")
end

local surucu = false -- yolda giden bir araçta mıyız
local bekle = 8 -- oyun yüklenirken biraz beklenir
local sonKare = vise.perf.now_ms()

-- Araçtan inince ya da oyun duraklatılınca kalan yol bilgisi eskir. Bu sırada rota silinirse
-- "ulaştınız", değişirse "yeniden hesaplanıyor" denmemelidir.
local function kalaniUnut()
    if gezi then gezi.kalan = nil end
end

local function oku()
    local karakter = oyun("PLAYER::PLAYER_PED_ID", "->h")
    if not karakter or not vise.native.handle_valid(karakter) then return end
    surucu = oyun("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", karakter, false, false, false) == true
    if not surucu then return kalaniUnut() end
    if not yoldaGiderMi(karakter) then
        surucu = false
        ses.sustur()
        iz = {}
        if gezi then gezi.donusler, gezi.duzBekle, gezi.kalan = {}, nil, nil end
        return
    end

    local px, py, pz = oyun("ENTITY::GET_ENTITY_COORDS", "h,b->v3", karakter, true)
    if not haritada(px, py, pz) then return end
    local hiz = oyun("ENTITY::GET_ENTITY_SPEED", "h->f32", karakter)
    hiz = sayiMi(hiz) and arada(hiz, 0, 150) or 0
    for anahtar, kesit in pairs(kesitler) do
        if saat - kesit.saat > 60 then kesitler[anahtar] = nil end
    end
    izeEkle(px, py, pz)
    local rota = rotayiOku()
    nerede = string.format(" | araç %.0f, %.0f, %.0f; %.0f km/sa; yuva %s", px, py, pz, hiz * 3.6, rota and rota.yuva or "yok")
    yonlendir(rota, px, py, pz, hiz)
end

vise.on_tick(function(gecen)
    gecen = gecen or 0
    saat = saat + gecen
    -- Harita ya da menü açıkken bu işlev çağrılmaz; gerçek saatteki boşluktan anlaşılır.
    local simdi = vise.perf.now_ms()
    if simdi - sonKare > 700 then kalaniUnut() end
    sonKare = simdi
    if vise.input.just_pressed(AYAR.acmaTusu) then acKapat() end
    if surucu and vise.input.just_pressed(AYAR.sesArtir) then sesiDegistir(1) end
    if surucu and vise.input.just_pressed(AYAR.sesAzalt) then sesiDegistir(-1) end

    bekle = bekle - gecen
    if bekle > 0 or not vise.native.available() then return end
    bekle = AYAR.okumaAraligi
    oku()
end)

vise.ui.on_hud(function()
    if vise.perf.now_ms() >= bildirim.bitis then return end
    vise.ui.draw_rect(24, 200, 230, 38, 0.04, 0.05, 0.08, 0.88, 8.0)
    vise.ui.draw_rect(24, 200, 5, 38, 0.16, 0.72, 0.95, 1.0, 2.0)
    vise.ui.draw_text(42, 210, bildirim.metin, 1.0, 1.0, 1.0, 1.0)
end)

vise.on_unload(ses.sustur)

kaydet("yüklendi; " .. AYAR.acmaTusu .. " sesi açar / kapatır")
