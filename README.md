# DPIblox v2.1

Windows’ta **PC açılır açılmaz otomatik başlayan**, sağ alt görev çubuğunda hafif bir sistem tepsisi simgesiyle çalışan; **Discord, Roblox, Roblox Studio** uygulamalarını ve **tarayıcıda (Opera GX, Chrome, Edge, Brave) Gofile + Roblox Web + Discord Web** sitelerini yerel ByeDPI + şifreli DoT DNS tünelinden (`127.0.0.1:8849`) geçiren birleşik araç.

> **Diğer oyunlara (CS2, Valorant, LoL, Steam vb.) ve diğer tüm web sitelerine sıfır etki (0 ms ek ping).**  
> **Eklenti (FoxyProxy/SwitchyOmega) gerektirmez** ve başka bir DPI aracına (DPIscord, GoodbyeDPI, Zapret) ihtiyaç duymaz.

---

## Özellikler

* **Tek Sistem = Discord + Roblox + Studio + Tarayıcı (`gofile.io`, `roblox.com`, `discord.com`):**
  * Uygulamalar (`Discord`, `Update.exe`, `RobloxPlayerBeta`, `RobloxStudioBeta`, `Bloxstrap`, `Fishstrap`, Microsoft Store Roblox) **ProxiFyre** üzerinden yönlendirilir — ilk açılışta **"Update Failed"** hatası vermez.
  * Tarayıcılar (**Opera GX, Chrome, Edge, Brave, Vivaldi**) için yerleşik yerel **PAC sunucusu (`127.0.0.1:8850/proxy.pac`)** yalnızca [sites.txt](sites.txt) içindeki alan adlarını (`gofile.io`, `roblox.com`, `rbxcdn.com`, `discord.com` vb.) tünele sokar; diğer tüm siteler doğrudan açılır.
* **Kendi Sitelerinizi Ekleyin (`sites.txt`):** Sağ alt simgeye sağ tıklayıp **Tarayıcı Site Listesini Düzenle (`sites.txt`)** diyerek istediğiniz başka bir engelli siteyi tek satırda ekleyebilirsiniz; kaydettiğiniz anda otomatik aktif olur.
* **PC Açılınca Otomatik Başlar:**
  * `ProxiFyreService` (`Automatic`) ve `DPIblox-Tunnel` (`AtStartup`) **oturum açılmadan önce** başlar.
  * `DPIblox-Tray` oturum açılışında sağ alt saat yanına **yeşil `D` simgesini** getirir (UAC penceresi çıkarmadan kontrol).
* **Ultra Düşük RAM Kullanımı (~30–55 MB Toplam):**
  * `ciadpi.exe`: ~2–5 MB | `sing-box.exe`: ~12–25 MB | `ProxiFyreService`: ~10–15 MB | `DPIblox.exe`: ~14–20 MB.
* **Diğer Oyunlara ve Oyun İçi Ping’e 0 Etki:** Yalnızca listedeki uygulamaların **TCP** trafiği tünellenir; diğer tüm oyunlar ve Roblox/Discord **UDP** (oyun + ses) trafiği doğrudan çıkar.
* **Hyperion (Byfron) Anti-Cheat Güvenli:** Ne Roblox’a ne Discord’a DLL enjekte etmez.

---

## Çalışma Mantığı

```text
[Discord / Roblox / Roblox Studio] ──► (ProxiFyreService — yalnızca TCP whitelist) ──┐
                                                                                     ▼
[Opera / Chrome / Edge: gofile.io, roblox.com] ──► (Yerel PAC :8850 — sites.txt) ──► [sing-box :8849 (DoT DNS)]
                                                                                     │
                                                                                     ▼
                                                                             [ciadpi :8848 (ByeDPI)]
                                                                                     │
                                                                                     ▼
                                                                          [Discord / Roblox / Gofile]

Diğer tüm oyunlar + diğer tüm siteler + UDP trafiği ──► Doğrudan internet (0 ms ek gecikme)
```

---

## Sağ Alt Sistem Tepsisi (`DPIblox.exe`) Menüsü

Sağ alt görev çubuğundaki **`D`** simgesi (Yeşil: Aktif, Sarı: Kısmi, Gri: Durduruldu):
* **Çift Tıkla / Durum ve RAM Bilgisi:** Tüm bileşenlerin durumunu, PAC site sayısını, aktif stratejiyi ve anlık toplam RAM kullanımını gösterir.
* **Korumayı Durdur / Başlat:** Tek tıkla tüm arka planı ve tarayıcı PAC ayarını durdurur/başlatır.
* **Tarayıcı Desteği (Gofile + Roblox Web):** Tarayıcı PAC yönlendirmesini bağımsız açıp kapatır.
* **Tarayıcı Site Listesini Düzenle (`sites.txt`):** Listeyi Not Defteri’nde açar; kaydedince otomatik yeniler.
* **Bağlantı Testi (Discord + Roblox + Gofile):** Tüm hedefleri canlı test eder.
* **Tüneli Yeniden Başlat / Stratejiyi Yeniden Bul / Windows Açılışında Başlat / Çıkış**

---

## Kurulum

1. **[Releases](https://github.com/aybrk-art/DPIblox/releases/latest)** sayfasından en güncel `DPIblox-v*.zip` dosyasını indirip kalıcı bir klasöre (ör. `C:\DPIblox`) çıkarın *(ZIP içinden direkt çalıştırmayın)*.
2. **`1-Kurulum.bat`** dosyasına çift tıklayın (Yönetici/UAC izni verin).
3. Kurulum tamamlandığında sağ alt saat yanında yeşil **`D`** simgesi görünür; Opera GX / Chrome / Edge’de **`gofile.io`** ve **`roblox.com`** doğrudan açılır.

> **Opera GX Notu:** Opera’nın dahili VPN’i açıksa Windows proxy/PAC ayarını ezer. `gofile.io` ve `roblox.com`’un DPIblox üzerinden sıfır yavaşlamayla açılması için **Opera’nın kendi VPN’ini kapalı** tutun.

---

## Sorun Giderme

* **Oyuna girerken hata (`Error 279 / 277` — UDP engeli):** `app-config-tcp-udp.json` dosyasını `app-config.json` olarak kopyalayıp `1-Kurulum.bat`’ı tekrar çalıştırın.
* **ISS değiştirdiyseniz:** Sağ alt simgeye sağ tıklayıp **Stratejiyi Yeniden Bul** deyin.
* **Tamamen kaldırmak için:** **`5-Kaldir.bat`** dosyasını çalıştırın (otomatik başlatmayı, PAC ayarını ve arka plan süreçlerini temizler).

---

## Kaynaklar ve Teşekkür (Credits)

* **[wiresock/proxifyre](https://github.com/wiresock/proxifyre)** — Uygulama bazlı transparent SOCKS5 yönlendirici
* **[hufrea/byedpi](https://github.com/hufrea/byedpi)** — DPI bypass motoru (`ciadpi`)
* **[sagernet/sing-box](https://github.com/sagernet/sing-box)** — Şifreli DoT DNS ve yerel proxy katmanı
* **[alimali54/DPIscord](https://github.com/alimali54/DPIscord)** — ByeDPI + sing-box mimarisi ve Türkiye ISS strateji listesi ilhamı

## Lisans

Bu proje [MIT Lisansı](LICENSE) ile lisanslanmıştır.
