# DPIblox

Windows’ta mevcut **[DPIscord](https://github.com/alimali54/DPIscord)** kurulumunuza dokunmadan, **sadece Roblox ve Roblox Studio** trafiğini DPIscord’un yerel tüneli (`127.0.0.1:8849`) üzerinden geçiren hafif yardımcı araç.

> Diğer oyunlara (CS2, Valorant, LoL, Steam vb.) veya sistem geneline dokunmaz; **izin listesi (whitelist)** ile yalnızca Roblox & Roblox Studio süreçlerini yönlendirir.

---

## Özellikler

* **DPIscord ile %100 Uyumlu:** Mevcut DPIscord dosyalarına dokunmaz, `WinDivert` kullanmaz ve `ciadpi.exe` / `sing-box.exe` çakışması yaratmaz.
* **Diğer Oyunlara Sıfır Etki:** Sadece `app-config.json` içindeki Roblox & Roblox Studio uygulamaları tünele girer; diğer tüm oyunlar ve uygulamalar normal internetinizden çıkar (**0 ms ek ping**).
* **Roblox Oyun İçi Pingi Artmaz:** Varsayılan ayar (`TCP` modu) giriş, API, asset indirme, Roblox Studio ve WebView2 trafiğini tünelden geçirir; **oyun içi UDP (RakNet) trafiği doğrudan çıkar**.
* **Hyperion (Byfron) Anti-Cheat Güvenli:** Roblox klasörüne DLL bırakmaz veya sürece DLL enjekte etmez; ağ katmanında resmi **[ProxiFyre](https://github.com/wiresock/proxifyre)** (Windows Packet Filter) kullanır.
* **Discord Kapalıyken de Çalışır:** `2-Tunel-Baslat-Discordsuz.bat` ile Discord’u açmadan yalnızca DPIscord arka plan tünelini başlatabilirsiniz.
* **Tek Tıkla Aç / Kapat:** `3-Roblox-DPI-Ac-Kapat.bat` ile `ProxiFyreService` servisini istediğiniz an durdurup başlatabilirsiniz.

---

## Çalışma Mantığı

```text
[RobloxPlayerBeta / RobloxStudioBeta + Alt Süreçler (WebView2)]
      │
      ▼  (ProxiFyre — yalnızca listedeki Roblox süreçlerinin TCP trafiği)
[DPIscord sing-box (127.0.0.1:8849 — Şifreli DoT DNS)]
      │
      ▼
[DPIscord ByeDPI / ciadpi (127.0.0.1:8848 — Mevcut stratejiniz)]
      │
      ▼
[Roblox Sunucuları]

Diğer tüm oyunlar ve Roblox oyun içi UDP (RakNet) ──► Doğrudan internet (0 ms ek gecikme)
```

---

## Gereksinimler

* Windows 10 / 11 (x64)
* Kurulu ve çalışan **[alimali54/DPIscord](https://github.com/alimali54/DPIscord)**
* Kurulum için Yönetici (UAC) izni (ProxiFyre kurulumu ve servis yönetimi için)

---

## Kurulum

1. **[Releases](https://github.com/aybrk-art/DPIblox/releases/latest)** sayfasından `DPIblox-v1.0.0.zip` dosyasını indirip bir klasöre çıkarın.
2. **`1-Kurulum.bat`** dosyasına çift tıklayın (Yönetici/UAC izni verin):
   * Sistemde kurulu değilse resmi **ProxiFyre v2.11.0** kurulumunu GitHub üzerinden indirir, **SHA-256** ile doğrular ve kurulum ekranını açar. Kurulumu tamamlayın.
   * Script otomatik olarak `app-config.json` dosyasını ProxiFyre klasörüne kopyalar ve `ProxiFyreService` servisini başlatır.
   * Son adımda sorulan **Cloudflare DoH (`1.1.1.1`)** seçeneğine **E** demeniz önerilir (GoodbyeDPI kapalıyken ISS DNS engeline takılmamak için; oyun pingini artırmaz).
3. Bilgisayarınızda açık bir **`goodbyedpi.exe`** varsa artık kapatabilirsiniz.
4. Roblox veya Roblox Studio’yu açıp kullanabilirsiniz.

---

## Tarayıcıdan `roblox.com` Açmak İçin (1 Dakikalık Ayar)

Web üzerinden giriş yapmak veya tarayıcıdan oyun/Studio başlatmak için tarayıcınıza **FoxyProxy** (veya **SwitchyOmega**) eklentisini kurup yalnızca Roblox alan adlarını mevcut DPIscord proxy’sine yönlendirebilirsiniz:

* **Proxy Türü:** `SOCKS5` (veya `HTTP`)
* **Sunucu:** `127.0.0.1` | **Port:** `8849`
* **Desenler (Patterns):**
  * `*.roblox.com`
  * `*.rbxcdn.com`
  * `*.robloxlabs.com`

Bu sayede tarayıcınızda yalnızca Roblox siteleri tünele girer, diğer tüm siteler doğrudan açılır.

---

## Paket İçeriği

| Dosya | Açıklama |
| :--- | :--- |
| `1-Kurulum.bat` | ProxiFyre kurulumu (SHA-256 doğrulamalı), Roblox/Studio yapılandırması ve opsiyonel DoH (1.1.1.1) kurulumu. |
| `2-Tunel-Baslat-Discordsuz.bat` | Discord’u açmadan yalnızca DPIscord’un arka plan tünelini (`ciadpi` + `sing-box`) başlatır. Discord zaten açıksa dokunmaz. |
| `3-Roblox-DPI-Ac-Kapat.bat` | `ProxiFyreService` servisini tek tıkla durdurur veya başlatır. |
| `4-Durum-Kontrol.bat` | DPIscord tüneli, ProxiFyre servisi, GoodbyeDPI çakışması ve `roblox.com` bağlantısını kontrol eder. |
| `app-config.json` | Varsayılan **TCP-only** Roblox & Roblox Studio yapılandırması (0 ek oyun pingi). |
| `app-config-tcp-udp.json` | ISS’niz UDP oyun sunucularını da engelliyorsa kullanabileceğiniz **TCP + UDP** alternatifi. |

---

## Sorun Giderme

* **Oyuna bağlanırken hata alıyorsanız (ISS UDP engeli):** `app-config-tcp-udp.json` dosyasını `app-config.json` olarak kopyalayıp `1-Kurulum.bat` dosyasını tekrar çalıştırın (veya ProxiFyre arayüzünden kurala `UDP` seçeneğini ekleyip **Apply & Restart** deyin).
* **Discord kapalıyken Roblox açılmıyorsa:** Önce `2-Tunel-Baslat-Discordsuz.bat` dosyasını çalıştırın (veya Discord’u açın).
* **DPIscord farklı bir klasördeyse ve otomatik bulunamadıysa:** `DPIblox` klasörünün içine `dpiscord-path.txt` adlı bir dosya oluşturup içine DPIscord klasörünün tam yolunu yazın.
* **Kaldırma:** Windows **Ayarlar > Uygulamalar** menüsünden **ProxiFyre** (ve isterseniz **Windows Packet Filter**) uygulamasını kaldırabilirsiniz. DPIscord kurulumunuz etkilenmez.

---

## Kaynaklar ve Teşekkür (Credits)

Bu proje aşağıdaki açık kaynak projeler üzerine kuruludur:

* **[alimali54/DPIscord](https://github.com/alimali54/DPIscord)** — ByeDPI + sing-box yerel tünel altyapısı
* **[wiresock/proxifyre](https://github.com/wiresock/proxifyre)** — Uygulama bazlı transparent SOCKS5 yönlendirici
* **[hufrea/byedpi](https://github.com/hufrea/byedpi)** — DPI bypass motoru (`ciadpi`)
* **[sagernet/sing-box](https://github.com/sagernet/sing-box)** — Şifreli DoT DNS ve yerel proxy katmanı

## Lisans

Bu proje [MIT Lisansı](LICENSE) ile lisanslanmıştır.
