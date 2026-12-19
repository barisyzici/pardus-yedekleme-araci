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
