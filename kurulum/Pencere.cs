// Joune_GPS kurulum penceresi. Yönetici izni istemez; internete yalnızca VISE sürümünü denetlemek ve VISE'ı indirmek için bağlanır.
using System;
using System.IO;
using System.Net.Http;
using System.Reflection;
using System.Runtime.Versioning;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using Path = System.IO.Path;

[assembly: AssemblyTitle("Joune_GPS Kurulum")]
[assembly: AssemblyProduct("Joune_GPS")]
[assembly: AssemblyVersion("1.1.0.0")]
[assembly: AssemblyFileVersion("1.1.0.0")]
[assembly: TargetFramework(".NETFramework,Version=v4.7.2")]

public class Pencere
{
    enum Is { Bos, Indiriyor, Kuruyor }

    public readonly Window W;
    readonly Func<CancellationToken, Task<ViseSurum>> surumSor;
    readonly CancellationTokenSource kapaninca = new CancellationTokenSource();
    string klasor;
    ViseSurum sonSurum;     // GitHub'daki son sürüm; henüz bilinmiyorsa null
    bool denetleniyor;      // GitHub yanıtı bekleniyor
    string soruldu = "";    // VISE sorusu aynı klasör için kendiliğinden yalnızca bir kez çıkar
    Is durum = Is.Bos;
    TaskCompletionSource<bool> yanit;
    IInputElement oncekiOdak;

    static readonly Brush Yesil = Renk("#FF4BE3A0"), Sari = Renk("#FFFFC35A"), Kirmizi = Renk("#FFFF5C7A"), Gri = Renk("#66FFFFFF");
    static Brush Renk(string k) { var b = (Brush)new BrushConverter().ConvertFromString(k); b.Freeze(); return b; }

    T Bul<T>(string ad) where T : class { return (T)W.FindName(ad); }
    TextBlock Yazi(string ad) { return Bul<TextBlock>(ad); }
    Button Dugme(string ad) { return Bul<Button>(ad); }

    public Pencere(string baslangic, Func<CancellationToken, Task<ViseSurum>> surumKaynagi)
    {
        klasor = baslangic;
        surumSor = surumKaynagi;
        using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("Pencere.xaml"))
            W = (Window)XamlReader.Load(s);
        Manzara.Ciz(Bul<Canvas>("Manzara"));

        foreach (var ad in new[] { "Tutamac", "Tutamac2" })
            Bul<Border>(ad).MouseLeftButtonDown += (s, e) => { if (e.ButtonState == MouseButtonState.Pressed) W.DragMove(); };
        Dugme("Alta").Click += (s, e) => W.WindowState = WindowState.Minimized;
        Dugme("Kapat").Click += (s, e) => W.Close();
        Dugme("VodkaSec").Click += async (s, e) => { if (Sec()) await ViseOner(false); };
        Dugme("ViseDugme").Click += async (s, e) => { if (sonSurum == null) await Denetle(); else await ViseOner(true); };
        Dugme("Kur").Click += async (s, e) => await ModKur();
        Dugme("Kaldir").Click += async (s, e) => await ModKaldir();
        Dugme("Evet").Click += (s, e) => Yanitla(true);
        Dugme("Hayir").Click += (s, e) => Yanitla(false);
        W.PreviewKeyDown += (s, e) => { if (e.Key == Key.Escape && yanit != null) { Yanitla(false); e.Handled = true; } };
        W.StateChanged += (s, e) => { if (W.WindowState == WindowState.Maximized) W.WindowState = WindowState.Normal; };
        W.Closing += (s, e) =>
        {
            if (durum == Is.Kuruyor) { e.Cancel = true; Mesaj("VISE kuruluyor. Yarım kalmaması için bitmesini bekle."); return; }
            kapaninca.Cancel();
        };
        W.Loaded += async (s, e) =>
        {
            W.BeginAnimation(UIElement.OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromMilliseconds(220)));
            await Denetle();
        };
        Yenile();
        Mesaj("");
    }

    void Mesaj(string metin) { Yazi("Durum").Text = metin; }

    void Isik(string ad, Brush renk) { Bul<Ellipse>(ad).Fill = renk; }

    // Ekranı klasörün gerçek durumuna göre tazeler.
    public void Yenile()
    {
        bool bos = durum == Is.Bos, vodka = Kurucu.VodkaMi(klasor), vise = vodka && Kurucu.ViseVarMi(klasor), mod = vodka && Kurucu.KuruluMu(klasor);
        Isik("VodkaIsik", vodka ? Yesil : Kirmizi);
        Yazi("VodkaBilgi").Text = vodka ? klasor : "Bulunamadı. vodka.exe dosyasını seç.";
        Yazi("VodkaBilgi").ToolTip = vodka ? klasor : null;
        Dugme("VodkaSec").Content = vodka ? "Değiştir" : "Seç";
        Dugme("VodkaSec").IsEnabled = bos;

        var eldeki = vise ? Kurucu.ViseSurumu(klasor) : null;
        bool yeni = vise && sonSurum != null && (eldeki == null || sonSurum.No > eldeki);
        Isik("ViseIsik", !vodka ? Gri : !vise ? Kirmizi : yeni ? Sari : Yesil);
        string bilgi = !vodka ? "Önce Vodka klasörünü seç." : !vise ? "Kurulu değil. Mod için gerekli." : "Kurulu: " + Vise.Yaz(eldeki);
        if (vise && yeni) bilgi = "Yeni sürüm var: " + Vise.Yaz(eldeki) + " → " + Vise.Yaz(sonSurum.No);
        else if (vise && sonSurum != null) bilgi += " (güncel)";
        else if (vodka && denetleniyor) bilgi += vise ? " · sürüm denetleniyor..." : "";
        else if (vise) bilgi += " · yeni sürüm denetlenemedi";
        Yazi("ViseBilgi").Text = bilgi;
        var vd = Dugme("ViseDugme");
        vd.Content = sonSurum == null ? "Yeniden dene" : vise ? "Güncelle" : "Kur";
        vd.IsEnabled = bos;
        vd.Visibility = vodka && !denetleniyor && (sonSurum == null || !vise || yeni) ? Visibility.Visible : Visibility.Collapsed;

        Isik("ModIsik", mod ? Yesil : Gri);
        Yazi("ModBilgi").Text = mod ? "Kurulu" : "Kurulu değil";
        Dugme("Kaldir").Visibility = mod ? Visibility.Visible : Visibility.Collapsed;
        Dugme("Kaldir").IsEnabled = bos;
        Dugme("Kur").Content = mod ? "YENİDEN KUR" : "KUR";
        Dugme("Kur").IsEnabled = vodka && bos;
    }

    bool Sec()
    {
        var p = new Microsoft.Win32.OpenFileDialog { Title = "vodka.exe dosyasını seç", Filter = "Vodka|vodka.exe;vodka-launcher.exe", CheckFileExists = true };
        if (Directory.Exists(klasor)) p.InitialDirectory = klasor;
        if (p.ShowDialog(W) != true) return false;
        klasor = Path.GetDirectoryName(p.FileName);
        Mesaj("");
        Yenile();
        return Kurucu.VodkaMi(klasor);
    }

    // Uygulama içi soru kutusu. hayir boşsa yalnızca tek düğme gösterilir.
    public Task<bool> Sor(string baslik, string metin, string evet, string hayir)
    {
        if (yanit != null) yanit.TrySetResult(false);
        var bu = yanit = new TaskCompletionSource<bool>();
        Yazi("SoruBaslik").Text = baslik;
        Yazi("SoruMetin").Text = metin;
        Dugme("Evet").Content = evet;
        Dugme("Hayir").Content = hayir ?? "";
        Dugme("Hayir").Visibility = hayir == null ? Visibility.Collapsed : Visibility.Visible;
        if (Bul<Grid>("Soru").Visibility != Visibility.Visible) oncekiOdak = Keyboard.FocusedElement;
        Bul<Grid>("Soru").Visibility = Visibility.Visible;
        Dugme("Kur").IsDefault = false;
        Dugme("Evet").IsDefault = true;
        Dugme("Evet").Focus();
        return bu.Task;
    }

    void Yanitla(bool evet)
    {
        var bekleyen = yanit;
        yanit = null;
        Bul<Grid>("Soru").Visibility = Visibility.Collapsed;
        Dugme("Evet").IsDefault = false;
        Dugme("Kur").IsDefault = true;
        if (oncekiOdak != null) oncekiOdak.Focus();
        if (bekleyen != null) bekleyen.TrySetResult(evet);
    }

    // GitHub'daki son sürümü öğrenir; VISE yoksa ya da eskiyse sorar.
    async Task Denetle()
    {
        denetleniyor = true;
        Yenile();
        try { sonSurum = await surumSor(kapaninca.Token); }
        catch (Exception) { sonSurum = null; }
        denetleniyor = false;
        if (kapaninca.IsCancellationRequested) return;
        Yenile();
        if (sonSurum == null) Mesaj("VISE'ın son sürümü öğrenilemedi. İnternet bağlantını kontrol et.");
        else await ViseOner(false);
    }

    // istendi: kullanıcı düğmeye bastı. Değilse aynı klasör için ikinci kez sorulmaz. VISE hazırsa true döner.
    async Task<bool> ViseOner(bool istendi)
    {
        if (durum != Is.Bos || !Kurucu.VodkaMi(klasor)) return false;
        bool var = Kurucu.ViseVarMi(klasor);
        var eldeki = var ? Kurucu.ViseSurumu(klasor) : null;
        if (sonSurum == null || (var && eldeki != null && eldeki >= sonSurum.No)) return var;
        if (!istendi && soruldu == klasor) return var;
        soruldu = klasor;
        string v = Vise.Yaz(sonSurum.No);
        bool kur = var
            ? await Sor("VISE güncellemesi var", "Kurulu sürüm: " + Vise.Yaz(eldeki) + "\nYeni sürüm: " + v + "\n\nResmî GitHub sayfasından indirilip güncellensin mi? Oyun kapalı olmalı.", "Güncelle", "Şimdi değil")
            : await Sor("VISE bulunamadı", "Joune GPS, VISE olmadan çalışmaz.\n\nEn son sürümü (" + v + ") resmî GitHub sayfasından otomatik indirip kurmak ister misin? Oyun kapalı olmalı.", "İndir ve kur", "Şimdi değil");
        return kur ? await ViseKur() : var;
    }

    async Task<bool> ViseKur()
    {
        if (Kurucu.OyunAcikMi(klasor))
        {
            await Sor("Oyun açık", "VISE kurulurken oyun kapalı olmalı. Oyunu kapatıp yeniden dene.", "Tamam", null);
            return false;
        }
        string hata = null, hedef = klasor;
        var surum = sonSurum;
        durum = Is.Indiriyor;
        Yenile();
        Bul<Grid>("Ilerleme").Visibility = Visibility.Visible;
        Dolu(0);
        Mesaj("VISE " + Vise.Yaz(surum.No) + " indiriliyor...");
        int sonYuzde = 0;
        var ilerleme = new Ilerleme(o =>
        {
            int yuzde = (int)(o * 100);
            if (yuzde == sonYuzde) return;
            sonYuzde = yuzde;
            W.Dispatcher.BeginInvoke(new Action(() =>
            {
                if (durum != Is.Indiriyor) return;
                Dolu(o);
                Mesaj("VISE " + Vise.Yaz(surum.No) + " indiriliyor... %" + yuzde);
            }));
        });
        try
        {
            await Task.Run(() => Vise.Kur(surum, hedef, ilerleme, () => W.Dispatcher.Invoke(() =>
            {
                if (kapaninca.IsCancellationRequested) throw new OperationCanceledException();
                durum = Is.Kuruyor;
                Dolu(1);
                Mesaj("İndirme doğrulandı. VISE kuruluyor...");
            }), kapaninca.Token));
        }
        catch (OperationCanceledException) { hata = ""; }
        catch (ViseHatasi h) { hata = h.Message; }
        catch (HttpRequestException) { hata = "VISE indirilemedi. İnternet bağlantını kontrol et."; }
        catch (Exception h) { hata = h.Message; }
        durum = Is.Bos;
        if (kapaninca.IsCancellationRequested) return false;
        Bul<Grid>("Ilerleme").Visibility = Visibility.Hidden;
        Yenile();
        Mesaj(hata == null ? "VISE " + Vise.Yaz(surum.No) + " kuruldu." : "VISE kurulmadı.");
        if (!string.IsNullOrEmpty(hata)) await Sor("VISE kurulamadı", hata, "Tamam", null);
        return hata == null;
    }

    void Dolu(double oran)
    {
        Bul<Border>("IlerlemeDolu").Width = Math.Max(0, Math.Min(1, oran)) * Bul<Grid>("Ilerleme").ActualWidth;
    }

    async Task ModKur()
    {
        if (!Kurucu.ViseVarMi(klasor))
        {
            if (sonSurum != null) { if (!await ViseOner(true)) return; }
            else if (!await Sor("VISE bulunamadı", "VISE'ın son sürümüne şu an ulaşılamıyor. Mod, VISE kurulana kadar çalışmaz.\n\nYine de mod kurulsun mu?", "Yine de kur", "Vazgeç")) return;
        }
        string yedek = null, hata = null;
        try { yedek = Kurucu.Kur(klasor); }
        catch (Exception h) { hata = h.Message; }
        Yenile();
        if (hata != null)
        {
            await Sor("Kurulum tamamlanamadı", hata + "\n\nOyun açıksa kapatıp yeniden dene.", "Tamam", null);
            return;
        }
        Mesaj("Joune GPS kuruldu.");
        await Sor("Joune GPS kuruldu", "1. Oyun açıksa yeniden başlat.\n2. Oyunda Ayarlar > Ses bölümünden GPS sesini \"Tonlar\" yap.\n3. Başka bir sesli GPS modun varsa kaldır." +
            (yedek == null ? "" : "\n\nDeğiştirilmiş eski betiğin yedeği: " + Path.GetFileName(yedek)), "Tamam", null);
    }

    async Task ModKaldir()
    {
        if (!await Sor("Joune GPS kaldırılsın mı?", "Yalnızca bu modun dosyaları silinir. VISE ve diğer modların yerinde kalır.", "Kaldır", "Vazgeç")) return;
        string hata = null;
        try { Kurucu.Kaldir(klasor); }
        catch (Exception h) { hata = h.Message; }
        Yenile();
        Mesaj(hata == null ? "Joune GPS kaldırıldı. Oyun açıksa yeniden başlat." : "Kaldırılamadı.");
        if (hata != null) await Sor("Kaldırılamadı", hata + "\n\nOyun açıksa kapatıp yeniden dene.", "Tamam", null);
    }
}

class Ilerleme : IProgress<double>
{
    readonly Action<double> bildir;
    public Ilerleme(Action<double> bildir) { this.bildir = bildir; }
    public void Report(double oran) { bildir(oran); }
}

static class Program
{
    [STAThread]
    static void Main()
    {
        var ayar = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "app.skuza.vodka", "launcher-config.json");
        var yerel = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        new Application().Run(new Pencere(Kurucu.VodkaBul(ayar, yerel), Vise.SonSurum).W);
    }
}
