// Pencerenin sol yanındaki gün batımı: güneş, şehir, deniz ve palmiyeler. Hepsi kodla çizilir.
using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;

public static class Manzara
{
    static Brush Renk(string kod) { var b = (Brush)new BrushConverter().ConvertFromString(kod); b.Freeze(); return b; }

    static void Koy(Canvas c, UIElement e, double x, double y) { Canvas.SetLeft(e, x); Canvas.SetTop(e, y); c.Children.Add(e); }

    public static void Ciz(Canvas c)
    {
        const double ufuk = 420;
        var gunes = new LinearGradientBrush(Color.FromRgb(255, 240, 190), Color.FromRgb(255, 110, 120), 90);
        var hale = new RadialGradientBrush(Color.FromArgb(150, 255, 200, 150), Color.FromArgb(0, 255, 150, 150));
        Koy(c, new Ellipse { Width = 360, Height = 360, Fill = hale }, 5, 180);
        Koy(c, new Ellipse { Width = 170, Height = 170, Fill = gunes }, 100, 275);

        var r = new Random(6);
        foreach (var uzak in new[] { true, false })
            for (double x = -10; x < 350; )
            {
                double en = r.Next(16, 34), boy = uzak ? r.Next(26, 88) : r.Next(12, 46);
                Koy(c, new Rectangle { Width = en, Height = boy, Fill = Renk(uzak ? "#A0702A78" : "#FF43195C") }, x, ufuk - boy);
                if (!uzak)
                    for (double p = x + 4; p < x + en - 4; p += 6)
                        for (double q = ufuk - boy + 5; q < ufuk - 5; q += 7)
                            if (r.NextDouble() < 0.3) Koy(c, new Rectangle { Width = 2, Height = 3, Fill = Renk("#FFFFC98F") }, p, q);
                x += en + (uzak ? 1 : r.Next(0, 9));
            }

        Koy(c, new Rectangle { Width = 820, Height = 100, Fill = new LinearGradientBrush(Color.FromRgb(201, 66, 122), Color.FromRgb(42, 14, 78), 90) }, 0, ufuk);
        for (int i = 0; i < 13; i++)
        {
            double en = 150 - i * 7 + r.Next(-22, 22);
            Koy(c, new Rectangle { Width = en, Height = 2.4, RadiusX = 1.2, RadiusY = 1.2, Fill = Renk("#FFFFC08A"), Opacity = 0.75 - i * 0.05 }, 185 - en / 2 + r.Next(-10, 10), ufuk + 5 + i * 7);
        }
        Palmiye(c, 46, 540, 262, 20, 104);
        Palmiye(c, 292, 540, 196, -16, 78);
        Palmiye(c, 100, 545, 140, 12, 62);
    }

    static void Palmiye(Canvas c, double x, double y, double boy, double egim, double yaprak)
    {
        var koyu = Renk("#FF1B0A2F");
        double tx = x + egim, ty = y - boy, kalin = boy / 34;
        var govde = new StreamGeometry();
        using (var g = govde.Open())
        {
            g.BeginFigure(new Point(x - kalin, y), true, true);
            g.QuadraticBezierTo(new Point(x - kalin * 0.6, y - boy * 0.55), new Point(tx - kalin * 0.45, ty), true, false);
            g.LineTo(new Point(tx + kalin * 0.45, ty), true, false);
            g.QuadraticBezierTo(new Point(x + kalin * 0.9, y - boy * 0.5), new Point(x + kalin, y), true, false);
        }
        c.Children.Add(new Path { Data = govde, Fill = koyu });

        var tac = new StreamGeometry();
        using (var g = tac.Open())
            foreach (var aci in new double[] { -172, -148, -120, -92, -64, -36, -10, 14, 166 })
            {
                double a = aci * Math.PI / 180, ux = Math.Cos(a) * yaprak, uy = Math.Sin(a) * yaprak;
                Func<double, Point> dal = t => new Point(tx + ux * t, ty + uy * t + yaprak * 0.62 * t * t);
                for (int i = 1; i <= 26; i++)
                {
                    double t = i / 26.0, uzun = yaprak * 0.30 * Math.Pow(Math.Sin(Math.PI * Math.Min(1, t * 0.86 + 0.1)), 0.7);
                    Point p = dal(t), q = dal(t - 0.045), s = dal(Math.Min(1.05, t + 0.02));
                    double dx = s.X - q.X, dy = s.Y - q.Y, l = Math.Sqrt(dx * dx + dy * dy);
                    dx /= l; dy /= l;
                    foreach (var yan in new[] { -1, 1 })
                    {
                        g.BeginFigure(q, true, true);
                        g.LineTo(p, true, false);
                        g.LineTo(new Point(p.X + (dx * 0.75 - dy * yan * 0.7) * uzun, p.Y + (dy * 0.75 + dx * yan * 0.7) * uzun + uzun * 0.35), true, false);
                    }
                }
            }
        tac.FillRule = FillRule.Nonzero;
        c.Children.Add(new Path { Data = tac, Fill = koyu });
    }
}
