#!/bin/bash
# shellcheck disable=SC2034
# Cekirdek islevler kutuphanesi

# Ayar dosyasini okuyup global degiskenlere yukleyen fonksiyon
ayarlari_oku() {
    local ayar_dosyasi="$1"

    # Varsayilan ayar degerleri
    YEDEK_DIZINI="$HOME/yedekler"
    KAYNAK_DIZINLER="$HOME/Belgeler"
    MAX_YEDEK_SAYISI=5
    LOG_DOSYASI="$HOME/yedekleme.log"
    RAPOR_DOSYASI="$HOME/yedek_rapor.txt"
    CRON_ZAMAN="0 2 * * *"

    # Dosya yolu bos mu veya dosya mevcut mu kontrol et
    if [ -z "$ayar_dosyasi" ] || [ ! -f "$ayar_dosyasi" ]; then
        echo "Hata: Ayar dosyasi bulunamadi ($ayar_dosyasi)." >&2
        return 1
    fi

    # Dosyanin okuma izni var mi kontrol et
    if [ ! -r "$ayar_dosyasi" ]; then
        echo "Hata: Ayar dosyasi okunamiyor ($ayar_dosyasi)." >&2
        return 1
    fi

    local satir anahtar deger
    # Dosyayi satir satir oku; yorum (#) ve bos satirlari regex ile atla
    while IFS= read -r satir || [ -n "$satir" ]; do
        # Gecerli ANAHTAR=DEGER bicimindeki satirlari yakala
        if [[ "$satir" =~ ^[[:space:]]*([A-Z0-9_]+)=(.*)$ ]]; then
            anahtar="${BASH_REMATCH[1]}"
            deger="${BASH_REMATCH[2]}"

            # Bastaki ve sondaki tirnak isaretlerini temizle
            if ! deger=$(echo "$deger" | sed -E 's/^["'\'']|["'\'']$//g'); then
                echo "Hata: Ayar satiri islenemedi ($anahtar)." >&2
                return 1
            fi

            # $HOME ifadesini kullanicinin gercek ev diziniyle degistir
            deger="${deger//\$HOME/$HOME}"

            case "$anahtar" in
                YEDEK_DIZINI) YEDEK_DIZINI="$deger" ;;
                KAYNAK_DIZINLER) KAYNAK_DIZINLER="$deger" ;;
                MAX_YEDEK_SAYISI)
                    # Pozitif tam sayi olup olmadigini kontrol et
                    if [[ "$deger" =~ ^[0-9]+$ ]] && [ "$deger" -gt 0 ]; then
                        MAX_YEDEK_SAYISI="$deger"
                    else
                        echo "Uyari: MAX_YEDEK_SAYISI gecersiz ($deger), varsayilan ($MAX_YEDEK_SAYISI) kullaniliyor." >&2
                    fi
                    ;;
                LOG_DOSYASI) LOG_DOSYASI="$deger" ;;
                RAPOR_DOSYASI) RAPOR_DOSYASI="$deger" ;;
                CRON_ZAMAN) CRON_ZAMAN="$deger" ;;
            esac
        fi
    done < "$ayar_dosyasi"

    return 0
}

# Islem ve hata mesajlarini tarih damgasiyla log dosyasina yazan fonksiyon
# Kullanim: log_yaz "BILGI|HATA" "Mesaj metni"
log_yaz() {
    local seviye="$1"
    local mesaj="$2"
    local log_yolu="${LOG_DOSYASI:-$HOME/yedekleme.log}"
    local log_dizini tarih

    if [ -z "$mesaj" ]; then
        echo "Hata: Log mesaji bos olamaz." >&2
        return 1
    fi

    # Log dosyasinin bulunacagi dizin yoksa olustur
    log_dizini=$(dirname "$log_yolu")
    if [ ! -d "$log_dizini" ]; then
        if ! mkdir -p "$log_dizini"; then
            echo "Hata: Log dizini olusturulamadi ($log_dizini)." >&2
            return 1
        fi
    fi

    tarih=$(date "+%Y-%m-%d %H:%M:%S")

    case "$seviye" in
        HATA)
            # Hata mesajini stderr uzerinden 2>> ile log dosyasina ekle
            if ! { echo "[$tarih] [HATA] $mesaj" >&2; } 2>> "$log_yolu"; then
                echo "Hata: Log dosyasina yazilamadi ($log_yolu)." >&2
                return 1
            fi
            ;;
        *)
            # Bilgi/islem mesajini stdout uzerinden >> ile log dosyasina ekle
            if ! echo "[$tarih] [BILGI] $mesaj" >> "$log_yolu"; then
                echo "Hata: Log dosyasina yazilamadi ($log_yolu)." >&2
                return 1
            fi
            ;;
    esac

    return 0
}

# Gerekli sistem araclarinin kurulu olup olmadigini kontrol eden fonksiyon
# Kullanim: bagimlilik_kontrol [cli|gui|tui|hepsi]
bagimlilik_kontrol() {
    local kip="${1:-hepsi}"
    local araclar=("tar" "sha256sum" "df")
    local eksik_sayisi=0
    local arac

    case "$kip" in
        cli) ;;
        gui) araclar+=("zenity") ;;
        tui) araclar+=("whiptail") ;;
        hepsi) araclar+=("zenity" "whiptail") ;;
        *)
            echo "Hata: Gecersiz kip ($kip)." >&2
            return 1
            ;;
    esac

    for arac in "${araclar[@]}"; do
        if ! command -v "$arac" >/dev/null 2>&1; then
            echo "Hata: Gerekli bagimlilik eksik: '$arac' bulunamadi. Lutfen kurunuz." >&2
            log_yaz "HATA" "Eksik bagimlilik: $arac"
            eksik_sayisi=$((eksik_sayisi + 1))
        fi
    done

    if [ "$eksik_sayisi" -gt 0 ]; then
        return 1
    fi

    return 0
}

# Hedef dizinin varligini ve yazma yetkisini kontrol eden fonksiyon
# Kullanim: yazma_yetkisi_kontrol "/hedef/dizin"
yazma_yetkisi_kontrol() {
    local hedef_dizin="$1"

    if [ -z "$hedef_dizin" ]; then
        echo "Hata: Hedef dizin belirtilmedi." >&2
        log_yaz "HATA" "Yazma yetkisi kontrolu: Hedef dizin bos."
        return 1
    fi

    # Dizin yoksa olusturmayi dene
    if [ ! -d "$hedef_dizin" ]; then
        if ! mkdir -p "$hedef_dizin" 2>/dev/null; then
            echo "Hata: Hedef dizin olusturulamadi (yetki yetersiz olabilir): $hedef_dizin" >&2
            log_yaz "HATA" "Hedef dizin olusturulamadi: $hedef_dizin"
            return 1
        fi
    fi

    # Yazma izni kontrolu
    if [ ! -w "$hedef_dizin" ]; then
        echo "Hata: Hedef dizine yazma yetkisi yok: $hedef_dizin" >&2
        log_yaz "HATA" "Yazma yetkisi yok: $hedef_dizin"
        return 1
    fi

    return 0
}

# Secilen dizinlerin tar.gz yedeğini alip yanina .sha256 dosyasi olusturan fonksiyon
# Kullanim: yedek_al [dizin1 dizin2 ...] (bos birakilirsa KAYNAK_DIZINLER kullanilir)
yedek_al() {
    local kaynaklar=()
    local dizin tarih dosya_adi yedek_dosyasi
    local log_yolu="${LOG_DOSYASI:-$HOME/yedekleme.log}"

    # Gerekli araclari ve hedef dizin yazma yetkisini kontrol et
    if ! bagimlilik_kontrol "cli"; then
        return 1
    fi
    if ! yazma_yetkisi_kontrol "$YEDEK_DIZINI"; then
        return 1
    fi

    # Parametre verilmisse onlari, verilmemisse ayardaki KAYNAK_DIZINLER'i diziye al
    if [ $# -gt 0 ]; then
        kaynaklar=("$@")
    else
        read -r -a kaynaklar <<< "$KAYNAK_DIZINLER"
    fi

    if [ "${#kaynaklar[@]}" -eq 0 ]; then
        echo "Hata: Yedeklenecek kaynak dizin belirtilmedi." >&2
        log_yaz "HATA" "Yedekleme iptal: Kaynak dizin listesi bos."
        return 1
    fi

    # Her kaynak dizinin varligini ve okuma iznini kontrol et
    for dizin in "${kaynaklar[@]}"; do
        if [ ! -d "$dizin" ]; then
            echo "Hata: Kaynak dizin bulunamadi: $dizin" >&2
            log_yaz "HATA" "Kaynak dizin bulunamadi: $dizin"
            return 1
        fi
        if [ ! -r "$dizin" ]; then
            echo "Hata: Kaynak dizini okuma yetkisi yok: $dizin" >&2
            log_yaz "HATA" "Kaynak dizin okuma yetkisi yok: $dizin"
            return 1
        fi
    done

    tarih=$(date "+%Y-%m-%d_%H-%M-%S")
    dosya_adi="yedek_${tarih}.tar.gz"
    yedek_dosyasi="$YEDEK_DIZINI/$dosya_adi"

    # Yedek arsivini olustur (hatalar log dosyasina yonlendirilir)
    if ! tar -czf "$yedek_dosyasi" "${kaynaklar[@]}" 2>> "$log_yolu"; then
        echo "Hata: Yedek olusturulamadi ($yedek_dosyasi)." >&2
        log_yaz "HATA" "tar komutu basarisiz oldu: $yedek_dosyasi"
        rm -f "$yedek_dosyasi"
        return 1
    fi

    # Yedegin yanina SHA256 dogrulama dosyasi olustur
    if ! (cd "$YEDEK_DIZINI" && sha256sum "$dosya_adi" > "${dosya_adi}.sha256"); then
        echo "Hata: SHA256 dogrulama dosyasi olusturulamadi." >&2
        log_yaz "HATA" "SHA256 dosyasi olusturulamadi: ${yedek_dosyasi}.sha256"
        return 1
    fi

    log_yaz "BILGI" "Yedek alindi: $yedek_dosyasi"
    echo "Basarili: Yedek olusturuldu -> $yedek_dosyasi"
    echo "SHA256: ${yedek_dosyasi}.sha256"

    # Belirlenen sayidan eski yedekleri otomatik temizle
    eski_yedek_temizle
    return 0
}

# Yedek dizinindeki yedekleri ad ve boyutlariyla listeleyen fonksiyon
yedek_listele() {
    local dosya boyut
    local bulunan=0

    if [ ! -d "$YEDEK_DIZINI" ]; then
        echo "Bilgi: Yedek dizini henuz olusturulmamis ($YEDEK_DIZINI)."
        return 0
    fi

    echo "Yedekler ($YEDEK_DIZINI):"
    echo "------------------------------------------------"
    # Sadece yedek_YYYY-AA-GG_SS-DD-SN.tar.gz bicimindeki dosyalari listele
    for dosya in "$YEDEK_DIZINI"/yedek_*.tar.gz; do
        [ -e "$dosya" ] || continue
        if [[ "$(basename "$dosya")" =~ ^yedek_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\.tar\.gz$ ]]; then
            boyut=$(du -h "$dosya" | awk '{print $1}')
            printf "%-35s %s\n" "$(basename "$dosya")" "$boyut"
            bulunan=$((bulunan + 1))
        fi
    done

    if [ "$bulunan" -eq 0 ]; then
        echo "Kayitli yedek bulunamadi."
    fi

    return 0
}

# Secilen yedek arsivinin icerigini listeleyen fonksiyon
# Kullanim: yedek_icerik "/yol/yedek.tar.gz"
yedek_icerik() {
    local yedek_dosyasi="$1"

    # Sadece dosya adi verilmisse YEDEK_DIZINI icinde ara
    if [ -n "$yedek_dosyasi" ] && [ ! -f "$yedek_dosyasi" ] && [ -f "$YEDEK_DIZINI/$yedek_dosyasi" ]; then
        yedek_dosyasi="$YEDEK_DIZINI/$yedek_dosyasi"
    fi

    if [ -z "$yedek_dosyasi" ] || [ ! -f "$yedek_dosyasi" ]; then
        echo "Hata: Yedek dosyasi bulunamadi ($yedek_dosyasi)." >&2
        log_yaz "HATA" "Icerik listeleme basarisiz: Dosya yok ($yedek_dosyasi)"
        return 1
    fi

    if ! bagimlilik_kontrol "cli"; then
        return 1
    fi

    echo "Arsiv icerigi ($yedek_dosyasi):"
    echo "------------------------------------------------"
    if ! tar -tzf "$yedek_dosyasi"; then
        echo "Hata: Yedek icerigi okunamadi ($yedek_dosyasi)." >&2
        log_yaz "HATA" "tar -tzf basarisiz: $yedek_dosyasi"
        return 1
    fi

    log_yaz "BILGI" "Yedek icerigi listelendi: $yedek_dosyasi"
    return 0
}

# Secilen yedegin butunlugunu .sha256 dosyasi ile dogrulayan fonksiyon
# Kullanim: yedek_dogrula "/yol/yedek.tar.gz"
yedek_dogrula() {
    local yedek_dosyasi="$1"
    local sha_dosyasi

    # Sadece dosya adi verilmisse YEDEK_DIZINI icinde ara
    if [ -n "$yedek_dosyasi" ] && [ ! -f "$yedek_dosyasi" ] && [ -f "$YEDEK_DIZINI/$yedek_dosyasi" ]; then
        yedek_dosyasi="$YEDEK_DIZINI/$yedek_dosyasi"
    fi

    if [ -z "$yedek_dosyasi" ] || [ ! -f "$yedek_dosyasi" ]; then
        echo "Hata: Dogrulanacak yedek dosyasi bulunamadi ($yedek_dosyasi)." >&2
        log_yaz "HATA" "Dogrulama basarisiz: Yedek yok ($yedek_dosyasi)"
        return 1
    fi

    if ! bagimlilik_kontrol "cli"; then
        return 1
    fi

    sha_dosyasi="${yedek_dosyasi}.sha256"
    if [ ! -f "$sha_dosyasi" ]; then
        echo "Hata: SHA256 dogrulama dosyasi bulunamadi ($sha_dosyasi)." >&2
        log_yaz "HATA" "Dogrulama basarisiz: SHA256 dosyasi yok ($sha_dosyasi)"
        return 1
    fi

    if ! (cd "$(dirname "$yedek_dosyasi")" && sha256sum -c "$(basename "$sha_dosyasi")"); then
        echo "Hata: Yedek dogrulamasi BASARISIZ! Dosya bozulmus olabilir." >&2
        log_yaz "HATA" "SHA256 dogrulamasi basarisiz: $yedek_dosyasi"
        return 1
    fi

    log_yaz "BILGI" "Yedek dogrulandi: $yedek_dosyasi"
    return 0
}

# MAX_YEDEK_SAYISI degerinden eski yedekleri ve .sha256 dosyalarini silen fonksiyon
eski_yedek_temizle() {
    local max_yedek="${MAX_YEDEK_SAYISI:-5}"
    local silinecek_baslangic=$((max_yedek + 1))
    local silinecekler=()
    local eski_dosya

    if [ ! -d "$YEDEK_DIZINI" ]; then
        return 0
    fi

    # En az 3 komutluk pipe zinciri: dosyalari tarihle bul, yeniden eskiye sirala, regex ile suz, limiti asanlari sec
    mapfile -t silinecekler < <(
        find "$YEDEK_DIZINI" -maxdepth 1 -type f -printf "%T@ %f\n" 2>/dev/null \
        | sort -rn \
        | awk '{print $2}' \
        | grep -E '^yedek_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\.tar\.gz$' \
        | tail -n +"$silinecek_baslangic"
    )

    for eski_dosya in "${silinecekler[@]}"; do
        [ -n "$eski_dosya" ] || continue
        if ! rm -f "$YEDEK_DIZINI/$eski_dosya" "$YEDEK_DIZINI/${eski_dosya}.sha256"; then
            echo "Hata: Eski yedek silinemedi ($eski_dosya)." >&2
            log_yaz "HATA" "Eski yedek silinemedi: $eski_dosya"
            return 1
        fi
        log_yaz "BILGI" "Eski yedek temizlendi: $eski_dosya"
        echo "Temizlendi (eski yedek): $eski_dosya"
    done

    return 0
}

# Secilen yedek arsivini dogrulayip hedef dizine geri yukleyen fonksiyon
# Kullanim: yedek_geri_yukle "<dosya>" "<hedef_dizin>" [evet]
yedek_geri_yukle() {
    local yedek_dosyasi="$1"
    local hedef_dizin="$2"
    local onay_atla="$3"
    local log_yolu="${LOG_DOSYASI:-$HOME/yedekleme.log}"
    local cevap

    # Sadece dosya adi verilmisse YEDEK_DIZINI icinde ara
    if [ -n "$yedek_dosyasi" ] && [ ! -f "$yedek_dosyasi" ] && [ -f "$YEDEK_DIZINI/$yedek_dosyasi" ]; then
        yedek_dosyasi="$YEDEK_DIZINI/$yedek_dosyasi"
    fi

    if [ -z "$yedek_dosyasi" ] || [ -z "$hedef_dizin" ]; then
        echo "Hata: Yedek dosyasi ve hedef dizin belirtilmelidir." >&2
        log_yaz "HATA" "Geri yukleme basarisiz: Eksik parametre."
        return 1
    fi

    # Geri yuklemeden once otomatik SHA256 dogrulamasi yap
    echo "Geri yukleme oncesi SHA256 dogrulamasi yapiliyor..."
    if ! yedek_dogrula "$yedek_dosyasi"; then
        echo "Hata: Dogrulama basarisiz oldugu icin geri yukleme durduruldu." >&2
        log_yaz "HATA" "Geri yukleme durduruldu (SHA256 hatasi): $yedek_dosyasi"
        return 1
    fi

    # Hedef dizin yazma yetkisini kontrol et (yoksa olusturur)
    if ! yazma_yetkisi_kontrol "$hedef_dizin"; then
        return 1
    fi

    # Hedef dizin bos degilse uzerine yazma onayi iste
    if [ -n "$(ls -A "$hedef_dizin" 2>/dev/null)" ] && [ "$onay_atla" != "evet" ]; then
        read -r -p "Uyari: '$hedef_dizin' bos degil, dosyalarin uzerine yazilabilir. Devam edilsin mi? (e/h): " cevap
        if [[ ! "$cevap" =~ ^[Ee]$ ]]; then
            echo "Geri yukleme kullanici tarafindan iptal edildi."
            log_yaz "BILGI" "Geri yukleme iptal edildi: $yedek_dosyasi"
            return 1
        fi
    fi

    if ! tar -xzf "$yedek_dosyasi" -C "$hedef_dizin" 2>> "$log_yolu"; then
        echo "Hata: Geri yukleme sirasinda arsiv acilamadi ($yedek_dosyasi)." >&2
        log_yaz "HATA" "tar -xzf basarisiz: $yedek_dosyasi -> $hedef_dizin"
        return 1
    fi

    log_yaz "BILGI" "Geri yukleme tamamlandi: $yedek_dosyasi -> $hedef_dizin"
    echo "Basarili: Yedek geri yuklendi -> $hedef_dizin"
    return 0
}

# Alinan yedekleri, boyutlarini ve kalan disk alanini raporlayan fonksiyon
rapor_uret() {
    local rapor_yolu="${RAPOR_DOSYASI:-$HOME/yedek_rapor.txt}"
    local rapor_dizini disk_yolu disk_ozeti tarih toplam_boyut

    if ! bagimlilik_kontrol "cli"; then
        return 1
    fi

    rapor_dizini=$(dirname "$rapor_yolu")
    if ! yazma_yetkisi_kontrol "$rapor_dizini"; then
        return 1
    fi

    # Yedek dizini yoksa disk alanini kontrol etmek icin HOME kullan
    if [ -d "$YEDEK_DIZINI" ]; then
        disk_yolu="$YEDEK_DIZINI"
        toplam_boyut=$(du -sh "$YEDEK_DIZINI" | awk '{print $1}')
    else
        disk_yolu="$HOME"
        toplam_boyut="0"
    fi

    # En az 3 komutluk pipe zinciri ile disk alan bilgisini ozetle
    disk_ozeti=$(df -h "$disk_yolu" | tail -n 1 | awk '{print "Toplam: "$2" | Kullanilan: "$3" | Kalan: "$4" ("$5" dolu)"}')
    if [ -z "$disk_ozeti" ]; then
        echo "Hata: Disk alani bilgisi alinamadi." >&2
        log_yaz "HATA" "df -h ile disk bilgisi alinamadi."
        return 1
    fi

    tarih=$(date "+%Y-%m-%d %H:%M:%S")

    # Raporu RAPOR_DOSYASI'na yaz
    if ! {
        echo "================================================"
        echo "PARDUS YEDEKLEME RAPORU - $tarih"
        echo "================================================"
        yedek_listele
        echo "------------------------------------------------"
        echo "Yedek Dizini Toplam Boyut : $toplam_boyut"
        echo "Disk Durumu ($disk_yolu)  : $disk_ozeti"
        echo "================================================"
    } > "$rapor_yolu"; then
        echo "Hata: Rapor dosyasina yazilamadi ($rapor_yolu)." >&2
        log_yaz "HATA" "Rapor yazilamadi: $rapor_yolu"
        return 1
    fi

    cat "$rapor_yolu"
    log_yaz "BILGI" "Rapor uretildi: $rapor_yolu"
    return 0
}

# --rapor komutunu tam yoluyla crontab'a ekleyen fonksiyon
cron_ekle() {
    local cron_zaman="${CRON_ZAMAN:-0 2 * * *}"
    local arac_yolu yeni_satir mevcut_cron

    if ! command -v crontab >/dev/null 2>&1; then
        echo "Hata: 'crontab' komutu bulunamadi." >&2
        log_yaz "HATA" "Crontab bagimliligi eksik."
        return 1
    fi

    arac_yolu="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/arac.sh"
    yeni_satir="$cron_zaman $arac_yolu --rapor >/dev/null 2>&1"

    # Ayni gorev zaten ekliyse tekrar ekleme
    if crontab -l 2>/dev/null | grep -Fq "$arac_yolu --rapor"; then
        echo "Bilgi: Cron gorevi zaten ekli ($arac_yolu --rapor)."
        return 0
    fi

    mevcut_cron=$(crontab -l 2>/dev/null || true)
    if ! printf "%s\n%s\n" "$mevcut_cron" "$yeni_satir" | grep -v '^$' | crontab -; then
        echo "Hata: Crontab guncellenemedi." >&2
        log_yaz "HATA" "Crontab'a gorev eklenemedi."
        return 1
    fi

    log_yaz "BILGI" "Cron gorevi eklendi: $yeni_satir"
    echo "Basarili: Cron gorevi eklendi -> $yeni_satir"
    return 0
}

# --rapor komutunu crontab'dan kaldiran fonksiyon
cron_kaldir() {
    local arac_yolu yeni_cron

    if ! command -v crontab >/dev/null 2>&1; then
        echo "Hata: 'crontab' komutu bulunamadi." >&2
        log_yaz "HATA" "Crontab bagimliligi eksik."
        return 1
    fi

    arac_yolu="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/arac.sh"

    if ! crontab -l 2>/dev/null | grep -Fq "$arac_yolu --rapor"; then
        echo "Bilgi: Kaldirilacak cron gorevi bulunamadi."
        return 0
    fi

    # Sadece bu araca ait --rapor satirini cikar, diger cron satirlarina dokunma
    yeni_cron=$(crontab -l 2>/dev/null | grep -Fv "$arac_yolu --rapor" || true)
    if [ -z "$yeni_cron" ]; then
        crontab -r 2>/dev/null || true
    else
        if ! printf "%s\n" "$yeni_cron" | crontab -; then
            echo "Hata: Crontab'dan gorev kaldirilamadi." >&2
            log_yaz "HATA" "Crontab'dan gorev kaldirilamadi."
            return 1
        fi
    fi

    log_yaz "BILGI" "Cron gorevi kaldirildi: $arac_yolu --rapor"
    echo "Basarili: Cron gorevi kaldirildi."
    return 0
}

# Gecerli yedek dosya adlarini yeniden eskiye sirali olarak satir satir donduren yardimci fonksiyon
yedek_listesi_getir() {
    if [ ! -d "$YEDEK_DIZINI" ]; then
        return 0
    fi

    find "$YEDEK_DIZINI" -maxdepth 1 -type f -printf "%T@ %f\n" 2>/dev/null \
        | sort -rn \
        | awk '{print $2}' \
        | grep -E '^yedek_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\.tar\.gz$'
    return 0
}
