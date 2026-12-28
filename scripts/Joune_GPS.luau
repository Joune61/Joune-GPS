-- Joune_GPS 1.0 - GTA VI için Türkçe sesli yol tarifi (VISE betiği)
--
-- Haritada işaretlediğin rotayı okur ve dönüşleri Türkçe söyler. Rotayı ya da hedefi değiştirmez.
-- Oyunda "GPS Sesi" ayarını "Tonlar" yap; yoksa oyunun İngilizce sesi de konuşur.
--
--   END  sesi açar / kapatır
--   =    sesi yükseltir (araçtayken)
--   -    sesi kısar     (araçtayken)
--
-- Kaldırmak için bu dosyayı ve yanındaki Joune_GPS klasörünü sil.

-- ───────────────────────── Ayarlar ─────────────────────────

local AYAR = {
    acmaTusu = "END",
    sesArtir = "EQUALS",
    sesAzalt = "MINUS",
    ilkSes = 7, -- 1 ile 10 arası

    okumaAraligi = 0.4, -- saniye; rota bu sıklıkla okunur
    ileriBak = 400, -- metre; rotanın bu kadarı incelenir
    enCokNokta = 100,

    keskinDonus = 48, -- derece; 24 metrede bu kadar dönen yer her zaman dönüştür
    donSiniri = 42, -- derece; altı "sağdan/soldan devam edin", üstü "dönün"
    uDonusu = 150, -- derece
    enHafif = 15, -- derece; bundan küçük kıvrım hiç söylenmez
}

-- Dosya adı, seste söylenen cümledir.
local CUMLE = {
    basladi = "rota-baslatildi",
    sag = "saga-donun",
    sol = "sola-donun",
    sag300 = "300-metre-sonra-saga-donun",
    sol300 = "300-metre-sonra-sola-donun",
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

-- Oyun işlevini güvenle çağırır. Aynı hata günlüğe yalnızca bir kez yazılır.
local bozukIslev = {}
local function oyun(islev, imza, ...)
    local sonuc = { pcall(vise.native.call, islev, imza, ...) }
    if sonuc[1] then return sonuc[2], sonuc[3], sonuc[4] end
    if not bozukIslev[islev] then
        bozukIslev[islev] = true
        kaydet("çağrı başarısız: " .. islev .. " - " .. tostring(sonuc[2]))
    end
    return nil
end

local function sayiMi(v) return type(v) == "number" and v == v end
local function arada(v, alt, ust) return math.max(alt, math.min(ust, v)) end
local function uzaklik(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end
-- Açıyı -180 ile 180 arasına getirir. Artı değer sola, eksi değer sağa dönüştür.
local function duzelt(aci) return (aci + 180) % 360 - 180 end
local function yonu(a, b) return math.deg(math.atan2(b.y - a.y, b.x - a.x)) end

-- ───────────────────────── Ses ─────────────────────────

local ses = {
    acik = vise.storage.get("acik") ~= false,
    duzey = vise.storage.get("ses"),
    calan = nil,
    oncelik = 0,
}
if not sayiMi(ses.duzey) or ses.duzey < 1 or ses.duzey > 10 then ses.duzey = AYAR.ilkSes end

function ses.sustur()
    if ses.calan then pcall(vise.audio.stop, ses.calan) end
    ses.calan, ses.oncelik = nil, 0
end

-- Cümleyi çalar. Daha önemli ya da eşit önemde bir cümle sürüyorsa false döner, sonra yeniden denenir.
function ses.soyle(ad, oncelik, sebep)
    if not ses.acik then return true end
    if ses.calan and vise.audio.playing(ses.calan) then
        if oncelik <= ses.oncelik then return false end
        ses.sustur()
    end
    -- Düzey 10 tam ses; her basamak 2,3 dB kısar.
    local guc = 10 ^ ((ses.duzey - 10) * 2.3 / 20)
    -- Uzaklık sınırları haritadan büyük: başka bir mod dinleyici konumunu değiştirse de ses kısılmaz.
    ses.calan = vise.audio.play_at(SES_KLASORU .. CUMLE[ad] .. ".wav", 0, 0, 0, { volume = guc, near = 50000, far = 100000 })
    ses.oncelik = oncelik
    kaydet(CUMLE[ad] .. (sebep and (" (" .. sebep .. ")") or "") .. (ses.calan and "" or " - SES ÇALINAMADI"))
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
    if not (sayiMi(n.x) and sayiMi(n.y) and sayiMi(n.z)) then return nil end
    if math.abs(n.x) > 20000 or math.abs(n.y) > 20000 then return nil end
    return n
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
        if not onceki or ara > 0.05 then
            uzunluk = uzunluk + ara
            yol[#yol + 1] = n
        end
        if uzunluk > AYAR.ileriBak then break end
    end
    if #yol < 2 then return nil end
    return { yol = yol, kalan = kalan, son = son }
end

local function rotayiOku()
    for yuva = 0, 7 do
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
                aci = aci, keskin = keskin, gecersiz = false,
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

local kesitler = {} -- hesaplanmış kesitler; aynı yer yeniden sorulmaz
local refujler = {} -- kapanıp yeniden açılan orta refüjler

local function kesitAl(n, yon, aracZ)
    local anahtar = math.floor(n.x / 5) .. ":" .. math.floor(n.y / 5)
    local eski = kesitler[anahtar]
    if eski then return eski, false end
    local z = math.abs(n.z - aracZ) <= 60 and n.z or aracZ
    local ux, uy = math.cos(math.rad(yon)), math.sin(math.rad(yon))
    local kesit = { saat = saat }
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
    return kesit, true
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

local function ayrimBul(n, ham, aracMetre, aracZ)
    local liste, yeniler = {}, 0
    local i = math.floor(aracMetre / ADIM + 0.5) + 3
    while i + 2 <= #n and (i - 1) * ADIM - aracMetre < 220 and yeniler < 8 do
        if i > 2 then
            local kesit, yeni = kesitAl(n[i], yonu(n[i - 2], n[i + 2]), aracZ)
            if yeni then yeniler = yeniler + 1 end
            liste[#liste + 1] = { x = n[i].x, y = n[i].y, sira = i, metre = (i - 1) * ADIM, kesit = kesit }
        end
        i = i + (#liste % 2 == 0 and 2 or 3) -- ortalama 10 metre
    end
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

-- ───────────────────────── Yolculuk: ne zaman ne söylenecek ─────────────────────────

local gezi = nil
local function yeniGezi(son)
    return {
        hedefX = son.x, hedefY = son.y,
        basladi = false, vardi = false,
        kalan = nil, -- bir önceki okumadaki kalan yol
        rotaYok = nil, -- rotanın kaybolduğu an
        yeniRota = -100, geriDon = -100, geriSayi = 0,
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
    for i = #gezi.ayrimlar, 1, -1 do
        if saat - gezi.ayrimlar[i].saat > 90 then table.remove(gezi.ayrimlar, i) end
    end
end

local function azOnceSoylendi(taraf) return gezi.sonTaraf == taraf and saat - gezi.sonTarafSaat < 6 end
local function tarafiYaz(taraf) gezi.sonTaraf, gezi.sonTarafSaat = taraf, saat end

-- Dönüşten ne kadar önce konuşulacağı hıza bağlıdır.
local function donMesafesi(hiz) return arada(hiz * 3 + 10, 38, 80) end
local function hafifMesafesi(hiz) return arada(hiz * 4 + 20, 45, 140) end

local function ayrimiSoyle(ayrim, donusler, aracMetre, hiz)
    if not ayrim or hiz <= 3 then return false end
    local ileride = ayrim.metre - aracMetre
    if ileride > hafifMesafesi(hiz) or azOnceSoylendi(ayrim.taraf) then return false end
    for _, a in ipairs(gezi.ayrimlar) do
        if uzaklik(a.x, a.y, ayrim.x, ayrim.y) < 45 then return false end
    end
    for _, d in ipairs(donusler) do -- kavşağın dibindeki ek şerit ayrım değildir
        if uzaklik(d.x, d.y, ayrim.x, ayrim.y) < 60 then return false end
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
    local onceki = nil
    for _, d in ipairs(donusler) do
        if d.kayit.soylendi then
            if d.ileride > 5 then
                gezi.duzBekle = saat
                onceki = d
            end
        elseif d.ileride > 4 then
            local onuBekle = onceki and onceki.ileride > 8
            -- Peş peşe iki dönüş: ikincisi, ilki yapılırken söylenir.
            if onuBekle and d.ileride - onceki.ileride < 45 then return d.ileride end

            local buyukluk = math.abs(d.aci)
            local sagMi = d.aci < 0
            local hafif = buyukluk < AYAR.donSiniri
            local taraf = sagMi and "sagdan" or "soldan"
            local sebep = string.format("%.0f m, %.0f derece", d.ileride, buyukluk)
            if d.ileride <= (hafif and hafifMesafesi(hiz) or donMesafesi(hiz)) then
                if hafif and azOnceSoylendi(taraf) then
                    d.kayit.soylendi = true
                    return d.ileride
                end
                local ad = taraf
                if buyukluk >= AYAR.uDonusu then
                    ad = "geriDon"
                elseif not hafif then
                    ad = sagMi and "sag" or "sol"
                end
                if ses.soyle(ad, ONEMLI, sebep) then
                    d.kayit.soylendi = true
                    tarafiYaz(taraf)
                    gezi.duzBekle = saat
                end
            elseif not hafif and buyukluk < AYAR.uDonusu and not d.kayit.onceden and not onuBekle
                and d.ileride >= 270 and d.ileride <= 320 and hiz >= 10 then
                d.kayit.onceden = ses.soyle(sagMi and "sag300" or "sol300", SIRADAN, sebep)
            end
            return d.ileride
        end
    end
    return nil
end

local function rotaYokken(px, py)
    if not gezi then return end
    if not gezi.vardi and gezi.kalan and gezi.kalan < 60 and uzaklik(px, py, gezi.hedefX, gezi.hedefY) < 60 then
        gezi.vardi = ses.soyle("vardin", ONEMLI)
    end
    -- Oyun yeniden hesaplarken rota bir an kaybolur; 4 saniye beklenir.
    gezi.rotaYok = gezi.rotaYok or saat
    if saat - gezi.rotaYok > 4 then gezi = nil end
end

local function yonlendir(rota, px, py, pz, hiz)
    if not rota then return rotaYokken(px, py) end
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
        gezi.donusler, gezi.duzBekle = {}, nil
        if saat - gezi.yeniRota > 15 and ses.soyle("yeniRota", ONEMLI) then gezi.yeniRota = saat end
    end
    gezi.kalan = rota.kalan
    unut(px, py)

    local cizgi, aracMetre, geride = tekCizgi(rota, px, py, pz)
    gezi.geriSayi = (geride and hiz > 3) and gezi.geriSayi + 1 or 0
    if gezi.geriSayi >= 2 and saat - gezi.geriDon > 20 then
        if ses.soyle("geriDon", SIRADAN, "rota geride kaldı") then gezi.geriDon = saat end
        return
    end

    local n = esitle(cizgi)
    if #n < 5 then return end
    local bulunan, ham = donusleriBul(n)
    local donusler = {}
    -- Görüş sınırına denk gelen köşenin yalnızca yarısı okunmuştur; tamamı görünene kadar beklenir.
    local sinir = (#n - 1) * ADIM - 24
    for _, d in ipairs(bulunan) do
        local ileride = d.metre - aracMetre
        if ileride > -15 and (d.metre < sinir or rota.kalan < AYAR.ileriBak - 50) then
            local kayit = izle(d, ileride)
            if kayit.soylendi or (not kayit.bos and kayit.sayi >= 2) then
                donusler[#donusler + 1] = { x = d.x, y = d.y, aci = d.aci, ileride = ileride, kayit = kayit }
            end
        end
    end

    if ayrimiSoyle(ayrimBul(n, ham, aracMetre, pz), donusler, aracMetre, hiz) then return end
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

local function oku()
    local karakter = oyun("PLAYER::PLAYER_PED_ID", "->h")
    if not karakter or not vise.native.handle_valid(karakter) then return end
    surucu = oyun("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", karakter, false, false, false) == true
    if not surucu then return end
    if not yoldaGiderMi(karakter) then
        surucu = false
        ses.sustur()
        iz = {}
        if gezi then gezi.donusler, gezi.duzBekle, gezi.kalan = {}, nil, nil end
        return
    end

    local px, py, pz = oyun("ENTITY::GET_ENTITY_COORDS", "h,b->v3", karakter, true)
    if not (sayiMi(px) and sayiMi(py) and sayiMi(pz)) then return end
    local hiz = oyun("ENTITY::GET_ENTITY_SPEED", "h->f32", karakter)
    for anahtar, kesit in pairs(kesitler) do
        if saat - kesit.saat > 60 then kesitler[anahtar] = nil end
    end
    izeEkle(px, py, pz)
    yonlendir(rotayiOku(), px, py, pz, sayiMi(hiz) and hiz or 0)
end

vise.on_tick(function(gecen)
    gecen = gecen or 0
    saat = saat + gecen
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
