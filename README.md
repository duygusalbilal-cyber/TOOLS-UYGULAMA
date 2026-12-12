# PUBG Mobile & TikTok LIVE Studio — 115+ FPS Yayın Kilidi

Windows 10/11 için Türkçe, koyu temalı, tek tıkla çalışan yayın optimizasyon aracı (PowerShell + Windows Forms).

> **Kesin kural:** Ekran çözünürlüğü, DPI ölçeklendirme, F11/tam ekran ve pencere konumlarına dokunulmaz.

## İndir
- **EXE:** Releases → `latest` → `PUBG-TikTok-Studio.exe` (GitHub Actions her güncellemede otomatik derler)
- **Betik:** `PUBG-TikTok-Studio.ps1` + `BASLAT.bat` (bat'a çift tıkla)
- **Mobil sayfa:** GitHub Pages adresi — indirme linkleri, adımlar ve yayın öncesi kontrol listesi

## "YAYIN MODUNU BAŞLAT" ne yapar?
1. **Arka plan temizliği** — Edge, Chrome, Firefox, Opera, Brave, OneDrive, Copilot, MEmu vb. kapatılır (GameLoop & TikTok korunur), bellek önbelleği (Standby List) temizlenir.
2. **Sanallaştırma** — `vmcompute` durdurulur/devre dışı, `hypervisorlaunchtype off`, Bellek Bütünlüğü (HVCI) kapalı. *Yeniden başlatma gerekir.*
3. **Güç ve öncelik** — Yüksek Performans planı, işlemci min/maks %100; GameLoop motoru **Yüksek**, TikTok LIVE Studio **Normalin Üstünde**. "Öncelik kilidi" açıksa her 15 sn'de yeniden uygulanır.
4. **GPU** — `HKCU\Software\Microsoft\DirectX\UserGpuPreferences` içine `GpuPreference=2;`, Oyun Modu açık, Game Bar arka plan kaydı kapalı.
5. **Başlatıcı** — GameLoop ve TikTok LIVE Studio kapalıysa açılır, TikTok penceresi simge durumuna küçültülür.

## Geri alma
**"Ayarları Varsayılana Döndür"** ilk çalıştırmada alınan yedeği (`%ProgramData%\PubgTikTokYayinKilidi\yedek.xml`) geri yükler.

## Uyarılar
- Hyper-V kapalıyken WSL2, Docker, Windows Korumalı Alanı çalışmaz; Bellek Bütünlüğü kapalıyken güvenlik azalır. Yayından sonra geri almanız önerilir.
- 115+ FPS garanti değildir; donanıma ve GameLoop ayarlarına bağlıdır.
