# DPIblox v2.0

Windows’ta **PC açılır açılmaz otomatik başlayan**, sağ alt görev çubuğunda hafif bir sistem tepsisi simgesiyle çalışan ve **yalnızca Discord, Roblox ve Roblox Studio** trafiğini yerel ByeDPI + şifreli DoT DNS tünelinden (`127.0.0.1:8849`) geçiren birleşik araç.

> **Diğer oyunlara (CS2, Valorant, LoL, Steam vb.) sıfır etki (0 ms ek ping).**  
> **Başka bir DPI aracına (DPIscord, GoodbyeDPI, Zapret vb.) gerek yoktur** — aksine kurulum sırasında çakışan eski araçları ve Discord içindeki `version.dll` enjeksiyonlarını otomatik temizler.

---

## Özellikler

* **Tek Sistem = Discord + Roblox + Roblox Studio:** Normal Discord kısayolundan açılır; `Update.exe`, `app-*` ve yeni `phoenix-*` sürümleri dâhil olduğu için **"Update Failed" hatası vermez**.
* **PC Açılınca Otomatik Başlar:**
  * `ProxiFyreService` (`Automatic`) ve `DPIblox-Tunnel` (`AtStartup`) **oturum açılmadan önce** başlar — Windows’a giriş yaptığınız anda Discord’un kendi otomatik başlatması bile ilk denemede bağlanır.
  * `DPIblox-Tray` oturum açılışında sağ alt saat yanına **yeşil `D` simgesini** getirir (UAC penceresi çıkarmadan aç/kapat kontrolü).
* **Ultra Düşük RAM Kullanımı (~45–60 MB Toplam):**
  * `DPIblox.exe` (yerel C# WinForms tepsi uygulaması, ~21 KB): ~10–15 MB
  * `ciadpi.exe` (ByeDPI): ~3–6 MB
  * `sing-box.exe`: ~20–30 MB
  * `ProxiFyreService`: ~10–15 MB
* **Diğer Oyunlara ve Oyun İçi Ping’e 0 Etki:** Yalnızca izin listesindeki (whitelist) Discord, Roblox, Roblox Studio, Bloxstrap, Fishstrap ve Microsoft Store Roblox süreçlerinin **TCP** trafiği tünellenir; diğer tüm oyunlar ve Roblox/Discord **UDP** (oyun + ses) trafiği doğrudan çıkar.
* **Hyperion (Byfron) Anti-Cheat Güvenli:** Ne Roblox’a ne Discord’a DLL enjekte etmez; ağ katmanında resmi **[ProxiFyre](https://github.com/wiresock/proxifyre)** (Windows Packet Filter) kullanır.
* **Otomatik İyileştirme (Watchdog):** Arka planda `ciadpi.exe` veya `sing-box.exe` kapanırsa tepsi uygulaması otomatik olarak sessizce yeniden başlatır.

---

## Çalışma Mantığı

```text
[Discord (Update.exe / Discord.exe) + RobloxPlayerBeta + RobloxStudioBeta + WebView2]
      │
      ▼  (ProxiFyreService — yalnızca listedeki uygulamaların TCP trafiği)
[sing-box.exe (127.0.0.1:8849 — Şifreli DoT DNS)]
      │
      ▼
[ciadpi.exe / ByeDPI (127.0.0.1:8848 — Hattınıza özel çalışan strateji)]
      │
      ▼
[Discord & Roblox Sunucuları]

Diğer tüm oyunlar + Roblox/Discord UDP trafiği ──► Doğrudan internet (0 ms ek gecikme)
```

---

## Sağ Alt Sistem Tepsisi (`DPIblox.exe`) Menüsü

Sağ alt görev çubuğundaki **`D`** simgesi (Yeşil: Aktif, Sarı: Kısmi, Gri: Durduruldu):
* **Çift Tıkla / Durum ve RAM Bilgisi:** Tüm bileşenlerin durumunu, aktif stratejiyi ve anlık toplam RAM kullanımını gösterir.
* **Korumayı Durdur / Başlat:** Tek tıkla tüm arka planı durdurur veya başlatır.
* **Tüneli Yeniden Başlat:** `ciadpi`, `sing-box` ve `ProxiFyreService` bileşenlerini temizce yeniler.
* **Bağlantı Testi (Discord + Roblox):** `updates.discord.com`, `discord.com`, `www.roblox.com` ve `apis.roblox.com` erişimini test eder.
* **Stratejiyi Yeniden Bul:** ISS değiştirdiğinizde hattınız için yeni çalışan stratejiyi otomatik bulur.
* **Windows Açılışında Başlat:** Otomatik başlatmayı tek tıkla açıp kapatır.
* **Çıkış (Arka Planı Kapat):** Tüm arka plan süreçlerini durdurup tamamen çıkar.

---

## Kurulum

1. **[Releases](https://github.com/aybrk-art/DPIblox/releases/latest)** sayfasından `DPIblox-v2.0.0.zip` dosyasını indirip kalıcı bir klasöre (ör. `C:\DPIblox`) çıkarın *(ZIP içinden direkt çalıştırmayın)*.
2. **`1-Kurulum.bat`** dosyasına çift tıklayın (Yönetici/UAC izni verin):
   * Çakışan eski DPI servislerini (`GoodbyeDPI`, `WinDivert`) ve Discord içindeki eski `version.dll` / `drover.ini` dosyalarını temizler.
   * Kurulu değilse resmi **ProxiFyre v2.11.0** kurulumunu (SHA-256 doğrulamalı) indirip kurar ve birleşik `app-config.json` ayarını uygular.
   * Resmi **ByeDPI v0.17.3** ve **sing-box v1.14.9** dosyalarını (SHA-256 doğrulamalı) indirir ve hattınızda hem Discord hem Roblox’u açan stratejiyi otomatik bulur.
   * Windows açılışında otomatik başlatma (`DPIblox-Tunnel` + `DPIblox-Tray`) ve isteğe bağlı şifreli DNS (**Cloudflare `1.1.1.1`** veya **Google `8.8.8.8` DoH**) kurulumunu tamamlar.
   * Sağ alt simgeyi başlatır — işlem bitince CMD penceresini kapatabilirsiniz.

---

## Tarayıcıdan `roblox.com` Açmak İçin (İsteğe Bağlı)

Tarayıcınızdan da `roblox.com`’a girmek isterseniz **FoxyProxy** veya **SwitchyOmega** eklentisine yalnızca şu kuralı ekleyin:
* **SOCKS5 / HTTP:** `127.0.0.1` | **Port:** `8849`
* **Desenler:** `*.roblox.com`, `*.rbxcdn.com`, `*.robloxlabs.com`

---

## Sorun Giderme

* **Oyuna girerken hata (`Error 279 / 277` — UDP engeli):** `app-config-tcp-udp.json` dosyasını `app-config.json` olarak kopyalayıp `1-Kurulum.bat`’ı tekrar çalıştırın.
* **ISS değiştirdiyseniz:** Sağ alt simgeye sağ tıklayıp **Stratejiyi Yeniden Bul** deyin.
* **Tamamen kaldırmak için:** **`5-Kaldir.bat`** dosyasını çalıştırın (ve isterseniz Windows Ayarlar > Uygulamalar üzerinden ProxiFyre’ı kaldırın).

---

## Kaynaklar ve Teşekkür (Credits)

* **[wiresock/proxifyre](https://github.com/wiresock/proxifyre)** — Uygulama bazlı transparent SOCKS5 yönlendirici
* **[hufrea/byedpi](https://github.com/hufrea/byedpi)** — DPI bypass motoru (`ciadpi`)
* **[sagernet/sing-box](https://github.com/sagernet/sing-box)** — Şifreli DoT DNS ve yerel proxy katmanı
* **[alimali54/DPIscord](https://github.com/alimali54/DPIscord)** — ByeDPI + sing-box mimarisi ve Türkiye ISS strateji listesi ilhamı

## Lisans

Bu proje [MIT Lisansı](LICENSE) ile lisanslanmıştır.
