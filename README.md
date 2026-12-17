# DPIblox

Windows’ta **sadece Roblox ve Roblox Studio** trafiğini yerel ByeDPI + şifreli DoT DNS tüneli (`127.0.0.1:8849`) üzerinden geçiren uygulama bazlı (split-tunnel) yardımcı araç.

**İki modda otomatik çalışır:**
* **DPIscord kuruluysa:** Mevcut **[DPIscord](https://github.com/alimali54/DPIscord)** kurulumunuza dokunmadan onun `127.0.0.1:8849` tünelini paylaşır.
* **DPIscord kurulu değilse (Bağımsız Mod — v1.1.0+):** Resmi **ByeDPI (`ciadpi.exe`)** ve **sing-box (`sing-box.exe`)** dosyalarını otomatik indirir (SHA-256 doğrulamalı), internet hattınıza uygun çalışan Roblox stratejisini kendisi bulur ve tüneli kurar.

> Diğer oyunlara (CS2, Valorant, LoL, Steam vb.) veya sistem geneline dokunmaz; **izin listesi (whitelist)** ile yalnızca Roblox & Roblox Studio süreçlerini yönlendirir.

---

## Özellikler

* **DPIscord Zorunlu Değil (v1.1.0+):** DPIscord kurulu olmayan bilgisayarlarda kendi ByeDPI + sing-box tünelini otomatik kurar ve ISS hattına uygun stratejiyi seçer. DPIscord kuruluysa mevcut kurulumla %100 uyumlu ortak çalışır.
* **Diğer Oyunlara Sıfır Etki:** Sadece `app-config.json` içindeki Roblox & Roblox Studio uygulamaları (Bloxstrap, Fishstrap ve Microsoft Store sürümü dâhil) tünele girer; diğer tüm oyunlar ve uygulamalar normal internetinizden çıkar (**0 ms ek ping**).
* **Roblox Oyun İçi Pingi Artmaz:** Varsayılan ayar (`TCP` modu) giriş, API, asset indirme, Roblox Studio ve WebView2 trafiğini tünelden geçirir; **oyun içi UDP (RakNet) trafiği doğrudan çıkar**.
* **Hyperion (Byfron) Anti-Cheat Güvenli:** Roblox klasörüne DLL bırakmaz veya sürece DLL enjekte etmez; ağ katmanında resmi **[ProxiFyre](https://github.com/wiresock/proxifyre)** (Windows Packet Filter) kullanır.
* **Tek Tıkla Aç / Kapat:** `3-Roblox-DPI-Ac-Kapat.bat` servisi açarken tünel kapalıysa onu da otomatik başlatır.
* **Şifreli DNS Seçeneği:** Kurulum sırasında isteğe bağlı **Cloudflare DoH (`1.1.1.1`)** veya **Google DoH (`8.8.8.8`)** etkinleştirilebilir.

---

## Çalışma Mantığı

```text
[RobloxPlayerBeta / RobloxStudioBeta / Bloxstrap + Alt Süreçler (WebView2)]
      │
      ▼  (ProxiFyre — yalnızca listedeki Roblox süreçlerinin TCP trafiği)
[sing-box (127.0.0.1:8849 — Şifreli DoT DNS)]      ← DPIscord veya DPIblox Bağımsız
      │
      ▼
[ByeDPI / ciadpi (127.0.0.1:8848 — Çalışan strateji)]
      │
      ▼
[Roblox Sunucuları]

Diğer tüm oyunlar ve Roblox oyun içi UDP (RakNet) ──► Doğrudan internet (0 ms ek gecikme)
```

---

## Gereksinimler

* Windows 10 / 11 (x64)
* Kurulum için Yönetici (UAC) izni (ProxiFyre kurulumu ve servis yönetimi için)
* *(İsteğe bağlı)* Mevcut **[alimali54/DPIscord](https://github.com/alimali54/DPIscord)** kurulumu — yoksa DPIblox bağımsız modu otomatik devreye girer.

---

## Kurulum

1. **[Releases](https://github.com/aybrk-art/DPIblox/releases/latest)** sayfasından en güncel `DPIblox-v*.zip` dosyasını indirip **bir klasöre çıkarın** *(ZIP içinden direkt çalıştırmayın)*.
2. **`1-Kurulum.bat`** dosyasına çift tıklayın (Yönetici/UAC izni verin):
   * Sistemde kurulu değilse resmi **ProxiFyre v2.11.0** kurulumunu indirir (SHA-256 doğrulamalı) ve kurulum ekranını açar.
   * Roblox & Roblox Studio yapılandırmasını (`app-config.json`) otomatik uygulayıp `ProxiFyreService` servisini başlatır.
   * Bilgisayarda **DPIscord** varsa onun tünelini kullanır; **yoksa** resmi **ByeDPI** ve **sing-box**’ı indirip hattınıza uygun stratejiyi otomatik bulur (isterseniz Windows başlangıcına da ekler).
   * Son adımda şifreli DNS için **1 (Cloudflare DoH)** veya **2 (Google DoH)** seçmeniz önerilir (ISS DNS engeline takılmamak için; oyun pingini artırmaz).
3. Bilgisayarınızda çalışan bir **`goodbyedpi.exe`** varsa artık kapatabilirsiniz.
4. Roblox veya Roblox Studio’yu açıp kullanabilirsiniz *(CMD penceresini işlem bitince kapatabilirsiniz, her şey arka planda çalışır)*.

---

## Günlük Kullanım

* **DPIscord + Roblox birlikte kullanıyorsanız:** Sadece normal **`Discord (DPI)`** kısayolunu açmanız yeterli; Roblox & Roblox Studio otomatik bağlanır.
* **DPIscord’suz (Bağımsız Mod) kullanıyorsanız:** Kurulumda başlangıca eklediyseniz hiçbir şey açmanıza gerek yok. Eklemediyseniz **`2-Tunel-Baslat-Discordsuz.bat`** dosyasını çalıştırıp pencereyi kapatabilirsiniz.
* **Başka oyuna girmeden önce geçici kapatmak isterseniz:** **`3-Roblox-DPI-Ac-Kapat.bat`** ile tek tıkla durdurup tekrar açabilirsiniz.

---

## Tarayıcıdan `roblox.com` Açmak İçin (1 Dakikalık Ayar)

Web üzerinden giriş yapmak veya tarayıcıdan oyun/Studio başlatmak için tarayıcınıza **FoxyProxy** (veya **SwitchyOmega**) eklentisini kurup yalnızca Roblox alan adlarını `127.0.0.1:8849` adresine yönlendirebilirsiniz:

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
| `1-Kurulum.bat` | ProxiFyre kurulumu, Roblox/Studio yapılandırması, DPIscord yoksa otomatik bağımsız ByeDPI + sing-box kurulumu ve opsiyonel DoH ayarı. |
| `2-Tunel-Baslat-Discordsuz.bat` | DPIscord veya bağımsız DPIblox tünelini (`ciadpi` + `sing-box`) arka planda başlatır. Tünel zaten açıksa dokunmaz. |
| `3-Roblox-DPI-Ac-Kapat.bat` | `ProxiFyreService` servisini tek tıkla açıp kapatır (açarken tünel kapalıysa onu da başlatır). |
| `4-Durum-Kontrol.bat` | Tünel modu, portlar (`8848`/`8849`), ProxiFyre servisi, GoodbyeDPI çakışması ve `roblox.com` bağlantısını kontrol eder. |
| `app-config.json` | Varsayılan **TCP-only** Roblox & Roblox Studio yapılandırması (0 ek oyun pingi). |
| `app-config-tcp-udp.json` | ISS’niz UDP oyun sunucularını da engelliyorsa kullanabileceğiniz **TCP + UDP** alternatifi. |

---

## Sorun Giderme

* **Oyuna bağlanırken hata alıyorsanız (`Error 279 / 277` — UDP engeli):** `app-config-tcp-udp.json` dosyasını `app-config.json` olarak kopyalayıp `1-Kurulum.bat` dosyasını tekrar çalıştırın (veya ProxiFyre arayüzünden kurala `UDP` seçeneğini ekleyip **Apply & Restart** deyin).
* **ISS değiştirdiyseniz ve bağımsız modda yeni strateji bulmak istiyorsanız:** `byedpi\strategy.txt` dosyasını silip `2-Tunel-Baslat-Discordsuz.bat` dosyasını tekrar çalıştırın.
* **Cloudflare DoH (`1.1.1.1`) ISS’nizde sorun çıkarıyorsa:** `1-Kurulum.bat`’ı tekrar çalıştırıp DNS adımında **2 (Google DoH `8.8.8.8`)** seçin.
* **Kaldırma:** Windows **Ayarlar > Uygulamalar** menüsünden **ProxiFyre** (ve isterseniz **Windows Packet Filter**) uygulamasını kaldırabilir, `DPIblox` klasörünü silebilirsiniz. DPIscord kurulumunuz etkilenmez.

---

## Kaynaklar ve Teşekkür (Credits)

Bu proje aşağıdaki açık kaynak projeler üzerine kuruludur:

* **[alimali54/DPIscord](https://github.com/alimali54/DPIscord)** — ByeDPI + sing-box mimarisi ve Türkiye ISS strateji listesi ilhamı
* **[wiresock/proxifyre](https://github.com/wiresock/proxifyre)** — Uygulama bazlı transparent SOCKS5 yönlendirici
* **[hufrea/byedpi](https://github.com/hufrea/byedpi)** — DPI bypass motoru (`ciadpi`)
* **[sagernet/sing-box](https://github.com/sagernet/sing-box)** — Şifreli DoT DNS ve yerel proxy katmanı

## Lisans

Bu proje [MIT Lisansı](LICENSE) ile lisanslanmıştır.
