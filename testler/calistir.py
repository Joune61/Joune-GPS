"""Bütün testleri, her sınıfı ayrı süreçte aynı anda çalıştırır: python testler/calistir.py"""
import pathlib
import subprocess
import sys
import unittest

KLASOR = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(KLASOR))

if __name__ == "__main__":
    import test_joune_gps
    siniflar = [ad for ad, s in vars(test_joune_gps).items() if isinstance(s, type) and issubclass(s, unittest.TestCase)]
    isler = [(ad, subprocess.Popen([sys.executable, "-X", "utf8", "-m", "unittest", "test_joune_gps." + ad], cwd=KLASOR,
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT)) for ad in siniflar]
    hatali = False
    for ad, surec in isler:
        cikti = surec.communicate()[0].decode("utf-8", "replace").strip()
        hatali |= surec.returncode != 0
        print(ad + ": " + (cikti if surec.returncode else cikti.splitlines()[-3] + ", OK"))
    sys.exit(hatali)
