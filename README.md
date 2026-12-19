# Pardus Yedekleme ve Geri Yükleme Aracı

**BLM0365 Linux Araçları ve Kabuk Programlama** dersi kapsamında Pardus işletim sistemi için tamamen Bash ile geliştirilmiş sistem yönetim aracıdır. Seçilen dizinlerin sıkıştırılmış yedeklerini alır, SHA256 bütünlük doğrulaması yapar, belirlenen sayıdan eski yedekleri otomatik temizler, disk/yedek raporu üretir ve `crontab` üzerinden zamanlanabilir.

Araç üç farklı kipte çalışır ve tüm iş mantığı tek bir çekirdek kütüphanede ([lib/core.sh](lib/core.sh)) toplanmıştır:
- **GUI (`--gui`)**: Zenity grafik arayüzü
- **TUI (`--tui`)**: Whiptail terminal arayüzü
- **CLI**: Penceresiz komut satırı kipi (`cron` ile otomasyona uygun)

---

## Tanıtım Videosu

YouTube tanıtım videosu bağlantısı: **VIDEO_LINKI_BURAYA**

---

## Özellikler

- **Yedek Alma**: Seçilen dizinleri `tar -czf` ile sıkıştırır. Yedek dosya adları **`yedek_YYYY-AA-GG_SS-DD-SN.tar.gz`** biçiminde tarih-saat damgalı oluşturulur.
- **SHA256 Bütünlük Doğrulaması**: Her yedeğin yanına otomatik olarak `.sha256` özet dosyası yazılır. `--dogrula` komutuyla arşiv bütünlüğü kontrol edilebilir; geri yükleme öncesinde de otomatik doğrulama yapılır, doğrulama başarısız olursa geri yükleme durdurulur.
- **Otomatik Yedek Rotasyonu**: Her yedek alma işlemi sonunda `MAX_YEDEK_SAYISI` değerinden eski kalan yedekler ve `.sha256` dosyaları otomatik silinir. Rotasyon, yalnızca `yedek_YYYY-AA-GG_SS-DD-SN.tar.gz` ad kalıbına uyan dosyalar üzerinde düzenli ifade (regex) ile çalışır.
- **İçerik Listeleme ve Geri Yükleme**: Alınan yedekler boyutlarıyla listelenebilir, arşiv içeriği açılmadan görüntülenebilir (`tar -tzf`) ve hedef dizine geri yüklenebilir (dolu hedef dizinlerde üzerine yazma onayı istenir).
- **Raporlama**: Alınan yedekler, boyutları ve `df -h` ile kalan disk alanı özetlenerek hem ekrana basılır hem `RAPOR_DOSYASI` içine kaydedilir.
- **Cron Zamanlama**: `--rapor` komutu tam dosya yoluyla `crontab`'a eklenip kaldırılabilir (mevcut diğer cron satırlarına dokunmaz, aynı görevi iki kez eklemez).
- **Günlük (Log) Tutma**: Tüm işlem (`>>`) ve hata (`2>>`) kayıtları tarih-saat damgasıyla `LOG_DOSYASI`'na yazılır.

---

## Bağımlılıklar

Pardus üzerinde aşağıdaki paketlerin kurulu olması gerekir (`tar`, `coreutils` içindeki `sha256sum` ve `df`, `cron` genellikle sistemle hazır gelir; `zenity` ve `whiptail` arayüzler için gereklidir):

```bash
sudo apt update
sudo apt install -y tar coreutils cron zenity whiptail
```

*(İsteğe bağlı olarak kod denetimi için `sudo apt install -y shellcheck` kurulabilir.)*

---

## Kurulum

```bash
git clone <DEPO_BAGLANTISI>
cd pardus-yedekleme-araci
chmod +x arac.sh
```

---

## Yapılandırma (`ayar.conf`)

Araç varsayılan ayarları proje kök dizinindeki [ayar.conf](ayar.conf) dosyasından okur:

| Değişken | Varsayılan Değer | Açıklama |
| :--- | :--- | :--- |
| `YEDEK_DIZINI` | `$HOME/yedekler` | Alınan `.tar.gz` ve `.sha256` dosyalarının kaydedileceği dizin |
| `KAYNAK_DIZINLER` | `$HOME/Belgeler` | Parametre verilmediğinde yedeklenecek varsayılan dizinler (boşlukla ayrılmış) |
| `MAX_YEDEK_SAYISI` | `5` | Saklanacak en fazla yedek sayısı (aşan eski yedekler silinir) |
| `LOG_DOSYASI` | `$HOME/yedekleme.log` | İşlem ve hata günlüklerinin yazılacağı dosya |
| `RAPOR_DOSYASI` | `$HOME/yedek_rapor.txt` | Üretilen özet raporun yazılacağı dosya |
| `CRON_ZAMAN` | `0 2 * * *` | Crontab zamanlama ifadesi (`dakika saat gün ay haftanın_günü`) |

---

## Kullanım

### 1. Grafik Arayüz (GUI - Zenity)

```bash
./arac.sh --gui
```

Ana menüden yedek alma (dizin seçici), listeleme, içerik görüntüleme, SHA256 doğrulama, geri yükleme (onay pencereli), raporlama ve cron ekleme/kaldırma işlemleri fare ile yapılabilir.

### 2. Terminal Arayüzü (TUI - Whiptail)

```bash
./arac.sh --tui
```

SSH veya masaüstü olmayan ortamlarda terminal içinden menülerle tüm işlemler yönetilebilir.

### 3. Komut Satırı Kipi (CLI)

Pencere açmadan doğrudan parametrelerle çalışır:

```bash
# Yardım mesajını göster
./arac.sh --yardim

# ayar.conf içindeki varsayılan dizinleri yedekle
./arac.sh --yedekle

# Belirli dizin(ler)i yedekle
./arac.sh --yedekle /home/kullanici/Belgeler /home/kullanici/Projeler

# Alınan yedekleri ad ve boyutlarıyla listele
./arac.sh --listele

# Seçilen yedek arşivinin içeriğini görüntüle
./arac.sh --icerik yedek_2026-12-19_09-30-00.tar.gz

# Seçilen yedeğin SHA256 bütünlüğünü doğrula
./arac.sh --dogrula yedek_2026-12-19_09-30-00.tar.gz

# Yedeği doğrulayıp hedef dizine geri yükle
./arac.sh --geri-yukle yedek_2026-12-19_09-30-00.tar.gz /tmp/geri_yukleme

# Yedek ve disk alanı raporu üret
./arac.sh --rapor

# Rapor görevini crontab'a ekle / crontab'dan kaldır
./arac.sh --cron-ekle
./arac.sh --cron-kaldir
```

---

## Ekran Görüntüleri

### Grafik Arayüz (GUI)
![GUI Ekran Görüntüsü](ekran_goruntuleri/gui.png)

### Terminal Arayüzü (TUI)
![TUI Ekran Görüntüsü](ekran_goruntuleri/tui.png)

### Komut Satırı (CLI)
![CLI Ekran Görüntüsü](ekran_goruntuleri/cli.png)

---

## Zorunlu Özellikler Tablosu

Proje yönergesinin 4. bölümündeki zorunlu maddelerin kodda karşılandığı dosya ve satır numaraları aşağıdadır:

| No | Özellik | Karşılandığı Dosya ve Satırlar |
| :---: | :--- | :--- |
| 1 | **Üç çalışma kipi (GUI, TUI, CLI)** | `arac.sh` (satır 48–143), `lib/gui.sh` (`gui_baslat`, satır 64–180), `lib/tui.sh` (`tui_baslat`, satır 43–151) |
| 2 | **Cron ile zamanlama** | `lib/core.sh` (`cron_ekle` satır 487–516, `cron_kaldir` satır 519–550), `arac.sh` (satır 123–134) |
| 3 | **Günlük (log) tutma (`>>` ve `2>>`)** | `lib/core.sh` (`log_yaz`, satır 69–109; `2>>` satır 94, `>>` satır 101; `tar ... 2>>` satır 222 ve 421) |
| 4 | **Fonksiyonlar (en az 3)** | `lib/core.sh` (14 fonksiyon: satır 6, 69, 113, 147, 177, 246, 276, 308, 345, 380, 433, 487, 519, 553), `arac.sh` (satır 23), `lib/gui.sh` (satır 5, 24, 64), `lib/tui.sh` (satır 5, 12, 43) |
| 5 | **Koşul ve döngüler (`if`, `case`, `for`/`while`)** | `if`: `arac.sh` (satır 10, 18, 41) ve `lib/core.sh`; `case`: `arac.sh` (satır 48–143), `lib/core.sh` (satır 45–59, 91–106, 120–128); `while`: `lib/core.sh` (satır 30), `lib/gui.sh` (satır 72), `lib/tui.sh` (satır 51); `for`: `lib/core.sh` (satır 130, 205, 257, 364) |
| 6 | **Dizi (Bash array)** | `lib/core.sh` (`araclar` satır 115, `kaynaklar` satır 178, `silinecekler` satır 348), `lib/gui.sh` (satır 25–26, 70), `lib/tui.sh` (satır 13–14, 49) |
| 7 | **Pipe zinciri (en az 3 komut)** | `lib/core.sh`: `find \| sort \| awk \| grep \| tail` (satır 357–361), `df -h \| tail \| awk` (satır 456), `find \| sort \| awk \| grep` (satır 558–561) |
| 8 | **Düzenli ifade (regex)** | `lib/core.sh`: `sed -E` ile tırnak temizleme (satır 38), `grep -E` ile yedek adı eşleştirme (satır 360, 561), `[[ ... =~ ... ]]` doğrulamaları (satır 32, 50, 259, 413) |
| 9 | **Ayarlar (ayar dosyası okuma)** | `ayar.conf` (satır 1–18), `lib/core.sh` (`ayarlari_oku`, satır 6–64), `arac.sh` (satır 18–20) |
| 10 | **Hata kontrolü (çıkış kodu, bağımlılık, yetki, girdi)** | `lib/core.sh`: `bagimlilik_kontrol` (satır 113–143), `yazma_yetkisi_kontrol` (satır 147–173) ve tüm komutlarda `if ! ...` çıkış kodu kontrolü (satır 38, 83, 222, 230, 296, 334, 400, 421, 466, 507) |

**BLM0365 Linux Araçları ve Kabuk Programlama** dersi kapsamında Pardus işletim sistemi için tamamen Bash ile geliştirilmiş sistem yönetim aracıdır. Seçilen dizinlerin sıkıştırılmış yedeklerini alır, SHA256 bütünlük doğrulaması yapar, belirlenen sayıdan eski yedekleri otomatik temizler, disk/yedek raporu üretir ve `crontab` üzerinden zamanlanabilir.

Araç üç farklı kipte çalışır ve tüm iş mantığı tek bir çekirdek kütüphanede ([lib/core.sh](lib/core.sh)) toplanmıştır:
- **GUI (`--gui`)**: Zenity grafik arayüzü
- **TUI (`--tui`)**: Whiptail terminal arayüzü
- **CLI**: Penceresiz komut satırı kipi (`cron` ile otomasyona uygun)

---

## Tanıtım Videosu

YouTube tanıtım videosu bağlantısı: **VIDEO_LINKI_BURAYA**

---

## Özellikler

- **Yedek Alma**: Seçilen dizinleri `tar -czf` ile sıkıştırır. Yedek dosya adları **`yedek_YYYY-AA-GG_SS-DD-SN.tar.gz`** biçiminde tarih-saat damgalı oluşturulur.
- **SHA256 Bütünlük Doğrulaması**: Her yedeğin yanına otomatik olarak `.sha256` özet dosyası yazılır. `--dogrula` komutuyla arşiv bütünlüğü kontrol edilebilir; geri yükleme öncesinde de otomatik doğrulama yapılır, doğrulama başarısız olursa geri yükleme durdurulur.
- **Otomatik Yedek Rotasyonu**: Her yedek alma işlemi sonunda `MAX_YEDEK_SAYISI` değerinden eski kalan yedekler ve `.sha256` dosyaları otomatik silinir. Rotasyon, yalnızca `yedek_YYYY-AA-GG_SS-DD-SN.tar.gz` ad kalıbına uyan dosyalar üzerinde düzenli ifade (regex) ile çalışır.
- **İçerik Listeleme ve Geri Yükleme**: Alınan yedekler boyutlarıyla listelenebilir, arşiv içeriği açılmadan görüntülenebilir (`tar -tzf`) ve hedef dizine geri yüklenebilir (dolu hedef dizinlerde üzerine yazma onayı istenir).
- **Raporlama**: Alınan yedekler, boyutları ve `df -h` ile kalan disk alanı özetlenerek hem ekrana basılır hem `RAPOR_DOSYASI` içine kaydedilir.
- **Cron Zamanlama**: `--rapor` komutu tam dosya yoluyla `crontab`'a eklenip kaldırılabilir (mevcut diğer cron satırlarına dokunmaz, aynı görevi iki kez eklemez).
- **Günlük (Log) Tutma**: Tüm işlem (`>>`) ve hata (`2>>`) kayıtları tarih-saat damgasıyla `LOG_DOSYASI`'na yazılır.

---

## Bağımlılıklar

Pardus üzerinde aşağıdaki paketlerin kurulu olması gerekir (`tar`, `coreutils` içindeki `sha256sum` ve `df`, `cron` genellikle sistemle hazır gelir; `zenity` ve `whiptail` arayüzler için gereklidir):

```bash
sudo apt update
sudo apt install -y tar coreutils cron zenity whiptail
```

*(İsteğe bağlı olarak kod denetimi için `sudo apt install -y shellcheck` kurulabilir.)*

---

## Kurulum

```bash
git clone <DEPO_BAGLANTISI>
cd pardus-yedekleme-araci
chmod +x arac.sh
```

---

## Yapılandırma (`ayar.conf`)

Araç varsayılan ayarları proje kök dizinindeki [ayar.conf](ayar.conf) dosyasından okur:

| Değişken | Varsayılan Değer | Açıklama |
| :--- | :--- | :--- |
| `YEDEK_DIZINI` | `$HOME/yedekler` | Alınan `.tar.gz` ve `.sha256` dosyalarının kaydedileceği dizin |
| `KAYNAK_DIZINLER` | `$HOME/Belgeler` | Parametre verilmediğinde yedeklenecek varsayılan dizinler (boşlukla ayrılmış) |
| `MAX_YEDEK_SAYISI` | `5` | Saklanacak en fazla yedek sayısı (aşan eski yedekler silinir) |
| `LOG_DOSYASI` | `$HOME/yedekleme.log` | İşlem ve hata günlüklerinin yazılacağı dosya |
| `RAPOR_DOSYASI` | `$HOME/yedek_rapor.txt` | Üretilen özet raporun yazılacağı dosya |
| `CRON_ZAMAN` | `0 2 * * *` | Crontab zamanlama ifadesi (`dakika saat gün ay haftanın_günü`) |

---

## Kullanım

### 1. Grafik Arayüz (GUI - Zenity)

```bash
./arac.sh --gui
```

Ana menüden yedek alma (dizin seçici), listeleme, içerik görüntüleme, SHA256 doğrulama, geri yükleme (onay pencereli), raporlama ve cron ekleme/kaldırma işlemleri fare ile yapılabilir.

### 2. Terminal Arayüzü (TUI - Whiptail)

```bash
./arac.sh --tui
```

SSH veya masaüstü olmayan ortamlarda terminal içinden menülerle tüm işlemler yönetilebilir.

### 3. Komut Satırı Kipi (CLI)

Pencere açmadan doğrudan parametrelerle çalışır:

```bash
# Yardım mesajını göster
./arac.sh --yardim

# ayar.conf içindeki varsayılan dizinleri yedekle
./arac.sh --yedekle

# Belirli dizin(ler)i yedekle
./arac.sh --yedekle /home/kullanici/Belgeler /home/kullanici/Projeler

# Alınan yedekleri ad ve boyutlarıyla listele
./arac.sh --listele

# Seçilen yedek arşivinin içeriğini görüntüle
./arac.sh --icerik yedek_2026-12-19_09-30-00.tar.gz

# Seçilen yedeğin SHA256 bütünlüğünü doğrula
./arac.sh --dogrula yedek_2026-12-19_09-30-00.tar.gz

# Yedeği doğrulayıp hedef dizine geri yükle
./arac.sh --geri-yukle yedek_2026-12-19_09-30-00.tar.gz /tmp/geri_yukleme

# Yedek ve disk alanı raporu üret
./arac.sh --rapor

# Rapor görevini crontab'a ekle / crontab'dan kaldır
./arac.sh --cron-ekle
./arac.sh --cron-kaldir
```

---

## Ekran Görüntüleri

### Grafik Arayüz (GUI)
![GUI Ekran Görüntüsü](ekran_goruntuleri/gui.png)

### Terminal Arayüzü (TUI)
![TUI Ekran Görüntüsü](ekran_goruntuleri/tui.png)

### Komut Satırı (CLI)
![CLI Ekran Görüntüsü](ekran_goruntuleri/cli.png)

---

## Zorunlu Özellikler Tablosu

Proje yönergesinin 4. bölümündeki zorunlu maddelerin kodda karşılandığı dosya ve satır numaraları aşağıdadır:

| No | Özellik | Karşılandığı Dosya ve Satırlar |
| :---: | :--- | :--- |
| 1 | **Üç çalışma kipi (GUI, TUI, CLI)** | `arac.sh` (satır 48–143), `lib/gui.sh` (`gui_baslat`, satır 64–180), `lib/tui.sh` (`tui_baslat`, satır 43–151) |
| 2 | **Cron ile zamanlama** | `lib/core.sh` (`cron_ekle` satır 487–516, `cron_kaldir` satır 519–550), `arac.sh` (satır 123–134) |
| 3 | **Günlük (log) tutma (`>>` ve `2>>`)** | `lib/core.sh` (`log_yaz`, satır 69–109; `2>>` satır 94, `>>` satır 101; `tar ... 2>>` satır 222 ve 421) |
| 4 | **Fonksiyonlar (en az 3)** | `lib/core.sh` (14 fonksiyon: satır 6, 69, 113, 147, 177, 246, 276, 308, 345, 380, 433, 487, 519, 553), `arac.sh` (satır 23), `lib/gui.sh` (satır 5, 24, 64), `lib/tui.sh` (satır 5, 12, 43) |
| 5 | **Koşul ve döngüler (`if`, `case`, `for`/`while`)** | `if`: `arac.sh` (satır 10, 18, 41) ve `lib/core.sh`; `case`: `arac.sh` (satır 48–143), `lib/core.sh` (satır 45–59, 91–106, 120–128); `while`: `lib/core.sh` (satır 30), `lib/gui.sh` (satır 72), `lib/tui.sh` (satır 51); `for`: `lib/core.sh` (satır 130, 205, 257, 364) |
| 6 | **Dizi (Bash array)** | `lib/core.sh` (`araclar` satır 115, `kaynaklar` satır 178, `silinecekler` satır 348), `lib/gui.sh` (satır 25–26, 70), `lib/tui.sh` (satır 13–14, 49) |
| 7 | **Pipe zinciri (en az 3 komut)** | `lib/core.sh`: `find \| sort \| awk \| grep \| tail` (satır 357–361), `df -h \| tail \| awk` (satır 456), `find \| sort \| awk \| grep` (satır 558–561) |
| 8 | **Düzenli ifade (regex)** | `lib/core.sh`: `sed -E` ile tırnak temizleme (satır 38), `grep -E` ile yedek adı eşleştirme (satır 360, 561), `[[ ... =~ ... ]]` doğrulamaları (satır 32, 50, 259, 413) |
| 9 | **Ayarlar (ayar dosyası okuma)** | `ayar.conf` (satır 1–18), `lib/core.sh` (`ayarlari_oku`, satır 6–64), `arac.sh` (satır 18–20) |
| 10 | **Hata kontrolü (çıkış kodu, bağımlılık, yetki, girdi)** | `lib/core.sh`: `bagimlilik_kontrol` (satır 113–143), `yazma_yetkisi_kontrol` (satır 147–173) ve tüm komutlarda `if ! ...` çıkış kodu kontrolü (satır 38, 83, 222, 230, 296, 334, 400, 421, 466, 507) |
