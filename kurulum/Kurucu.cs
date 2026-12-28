// Joune_GPS dosyalarını kurar ve kaldırır; Vodka klasörünü bulur.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text.RegularExpressions;

public static class Kurucu
{
    const string Onek = "scripts/";

    // Uygulamanın içinde taşınan dosyalar: "scripts/..." -> aynı göreli yol
    public static List<string> Dosyalar()
    {
        var liste = new List<string>();
        foreach (var ad in Assembly.GetExecutingAssembly().GetManifestResourceNames())
            if (ad.StartsWith(Onek, StringComparison.Ordinal)) liste.Add(ad);
        liste.Sort(StringComparer.Ordinal);
        return liste;
    }

    static byte[] Oku(string ad)
    {
        using (var kaynak = Assembly.GetExecutingAssembly().GetManifestResourceStream(ad))
        using (var bellek = new MemoryStream())
        {
            kaynak.CopyTo(bellek);
            return bellek.ToArray();
        }
    }

    static string Yol(string vodka, string ad)
    {
        return Path.Combine(vodka, ad.Replace('/', Path.DirectorySeparatorChar));
    }

    public static string YedekAdi(string yol)
    {
        var yedek = yol + ".yedek";
        for (int i = 2; File.Exists(yedek); i++) yedek = yol + ".yedek" + i;
        return yedek;
    }

    static bool Ayni(string yol, byte[] veri)
    {
        var eski = File.ReadAllBytes(yol);
        if (eski.Length != veri.Length) return false;
        for (int i = 0; i < veri.Length; i++) if (eski[i] != veri[i]) return false;
        return true;
    }

    public static bool VodkaMi(string klasor)
    {
        try
        {
            return !string.IsNullOrWhiteSpace(klasor) && Path.IsPathRooted(klasor) &&
                (File.Exists(Path.Combine(klasor, "vodka.exe")) || File.Exists(Path.Combine(klasor, "vodka-launcher.exe")));
        }
        catch (ArgumentException) { return false; }
    }

    public static bool ViseVarMi(string klasor)
    {
        return File.Exists(Path.Combine(klasor, "vise_core.dll")) &&
            File.Exists(Path.Combine(klasor, "plugins", "vise-luau.asi"));
    }

    // Kurulu VISE'ın sürümü. Okunamazsa null döner.
    public static Version ViseSurumu(string klasor)
    {
        try
        {
            var e = Regex.Match(File.ReadAllText(Path.Combine(klasor, "vise-bundle.json")), "\"version\"\\s*:\\s*\"([^\"]+)\"");
            return e.Success ? Vise.SurumOku(e.Groups[1].Value) : null;
        }
        catch (IOException) { return null; }
        catch (UnauthorizedAccessException) { return null; }
    }

    public static bool OyunAcikMi(string klasor)
    {
        foreach (var p in Process.GetProcessesByName("vodka"))
            using (p)
            {
                try { if (string.Equals(Path.GetDirectoryName(p.MainModule.FileName), klasor.TrimEnd('\\'), StringComparison.OrdinalIgnoreCase)) return true; }
                catch (Exception) { return true; /* yolu okunamıyorsa açık say */ }
            }
        return false;
    }

    public static bool KuruluMu(string klasor)
    {
        return File.Exists(Path.Combine(klasor, "scripts", "Joune_GPS.luau"));
    }

    // Önce Vodka'nın kendi ayarına, sonra alışılmış yere bakar. Bulamazsa boş döner.
    public static string VodkaBul(string ayarDosyasi, string yerelKlasor)
    {
        try
        {
            if (File.Exists(ayarDosyasi))
            {
                var e = Regex.Match(File.ReadAllText(ayarDosyasi), "\"larpExe\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"");
                if (e.Success)
                {
                    var klasor = Path.GetDirectoryName(Regex.Unescape(e.Groups[1].Value));
                    if (VodkaMi(klasor)) return klasor;
                }
            }
        }
        catch (Exception) { /* ayar okunamazsa alışılmış yer denenir */ }
        var olagan = Path.Combine(yerelKlasor, "VODKA");
        return VodkaMi(olagan) ? olagan : "";
    }

    // Dosyaları yazar. Değiştirilmiş eski betik varsa yedeğini alır ve yedeğin adını döndürür (yoksa null).
    public static string Kur(string vodka)
    {
        if (!VodkaMi(vodka)) throw new InvalidOperationException("Bu klasörde Vodka bulunamadı.");
        string yedek = null;
        foreach (var ad in Dosyalar())
        {
            var hedef = Yol(vodka, ad);
            var veri = Oku(ad);
            Directory.CreateDirectory(Path.GetDirectoryName(hedef));
            if (File.Exists(hedef))
            {
                if (Ayni(hedef, veri)) continue;
                if (hedef.EndsWith(".luau", StringComparison.OrdinalIgnoreCase))
                {
                    yedek = YedekAdi(hedef);
                    File.Copy(hedef, yedek);
                }
            }
            File.WriteAllBytes(hedef, veri);
        }
        foreach (var ad in Dosyalar())
            if (!Ayni(Yol(vodka, ad), Oku(ad))) throw new IOException("Dosya doğru yazılamadı: " + ad);
        return yedek;
    }

    // Yalnızca bu modun dosyalarını siler. Ses klasörü başka dosya içeriyorsa yerinde kalır.
    public static int Kaldir(string vodka)
    {
        if (!VodkaMi(vodka)) throw new InvalidOperationException("Bu klasörde Vodka bulunamadı.");
        int silinen = 0;
        foreach (var ad in Dosyalar())
        {
            var hedef = Yol(vodka, ad);
            if (File.Exists(hedef)) { File.Delete(hedef); silinen++; }
        }
        var sesler = Path.Combine(vodka, "scripts", "Joune_GPS");
        if (Directory.Exists(sesler) && Directory.GetFileSystemEntries(sesler).Length == 0) Directory.Delete(sesler);
        return silinen;
    }
}
