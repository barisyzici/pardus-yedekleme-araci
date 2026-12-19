#!/bin/bash
# Grafik arayuz (GUI - zenity) kutuphanesi

# Islem sonucunu basari (--info/--text-info) veya hata (--error) penceresiyle gosteren yardimci fonksiyon
gui_sonuc_goster() {
    local durum="$1"
    local baslik="$2"
    local icerik="$3"
    local kip="${4:-info}"

    if [ "$durum" -ne 0 ]; then
        zenity --error --title="$baslik" --text="$icerik" --width=450
        return 0
    fi

    if [ "$kip" = "text" ]; then
        zenity --text-info --title="$baslik" --width=680 --height=420 <<< "$icerik"
    else
        zenity --info --title="$baslik" --text="$icerik" --width=450
    fi
}

# Yedek dizininden zenity --list ile bir yedek dosyasi sectiren yardimci fonksiyon
gui_yedek_sec() {
    local dosyalar=()
    local satirlar=()
    local dosya boyut secim

    if [ ! -d "$YEDEK_DIZINI" ]; then
        zenity --info --title="Bilgi" --text="Yedek dizini henuz yok ($YEDEK_DIZINI)." --width=400
        return 1
    fi

    mapfile -t dosyalar < <(
        find "$YEDEK_DIZINI" -maxdepth 1 -type f -printf "%T@ %f\n" 2>/dev/null \
        | sort -rn \
        | awk '{print $2}' \
        | grep -E '^yedek_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\.tar\.gz$'
    )

    if [ "${#dosyalar[@]}" -eq 0 ]; then
        zenity --info --title="Bilgi" --text="Kayitli yedek bulunamadi." --width=350
        return 1
    fi

    for dosya in "${dosyalar[@]}"; do
        boyut=$(du -h "$YEDEK_DIZINI/$dosya" | awk '{print $1}')
        satirlar+=("$dosya" "$boyut")
    done

    if ! secim=$(zenity --list \
        --title="Yedek Secimi" \
        --text="Islem yapilacak yedegi seciniz:" \
        --column="Yedek Dosyasi" --column="Boyut" \
        --width=560 --height=360 \
        "${satirlar[@]}"); then
        return 1
    fi

    if [ -z "$secim" ]; then
        return 1
    fi

    echo "$YEDEK_DIZINI/$secim"
    return 0
}

# GUI ana menusunu baslatan fonksiyon
gui_baslat() {
    if ! bagimlilik_kontrol "gui"; then
        return 1
    fi

    local secim dizin_secimi secilen hedef cikti durum
    local dizinler=()

    while true; do
        if ! secim=$(zenity --list \
            --title="Pardus Yedekleme ve Geri Yukleme Araci" \
            --text="Bir islem seciniz:" \
            --column="No" --column="Islem" \
            --width=520 --height=400 \
            "1" "Yedek Al" \
            "2" "Yedekleri Listele" \
            "3" "Yedek Icerigi Goster" \
            "4" "Yedek Dogrula (SHA256)" \
            "5" "Yedekten Geri Yukle" \
            "6" "Rapor Uret ve Goster" \
            "7" "Cron Gorevi Ekle" \
            "8" "Cron Gorevi Kaldir" \
            "9" "Cikis"); then
            # Iptal veya pencere kapatildi
            break
        fi

        if [ -z "$secim" ]; then
            break
        fi

        case "$secim" in
            1)
                if ! dizin_secimi=$(zenity --file-selection --directory --multiple --separator="|" \
                    --title="Yedeklenecek Dizin(ler)i Seciniz"); then
                    continue
                fi

                if [ -z "$dizin_secimi" ]; then
                    continue
                fi

                IFS='|' read -r -a dizinler <<< "$dizin_secimi"
                cikti=$(yedek_al "${dizinler[@]}" 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "Yedek Alma Sonucu" "$cikti" "info"
                ;;
            2)
                cikti=$(yedek_listele 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "Yedek Listesi" "$cikti" "text"
                ;;
            3)
                if ! secilen=$(gui_yedek_sec); then
                    continue
                fi
                cikti=$(yedek_icerik "$secilen" 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "Yedek Icerigi" "$cikti" "text"
                ;;
            4)
                if ! secilen=$(gui_yedek_sec); then
                    continue
                fi
                cikti=$(yedek_dogrula "$secilen" 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "SHA256 Dogrulama" "$cikti" "info"
                ;;
            5)
                if ! secilen=$(gui_yedek_sec); then
                    continue
                fi

                if ! hedef=$(zenity --file-selection --directory \
                    --title="Geri Yuklenecek Hedef Dizini Seciniz"); then
                    continue
                fi

                if [ -z "$hedef" ]; then
                    zenity --error --title="Hata" --text="Hedef dizin secilmedi." --width=350
                    continue
                fi

                # Hedef dizin bos degilse zenity --question ile onay al
                if [ -n "$(ls -A "$hedef" 2>/dev/null)" ]; then
                    if ! zenity --question --title="Uzerine Yazma Onayi" \
                        --text="Hedef dizin ($hedef) bos degil. Mevcut dosyalarin uzerine yazilabilir. Devam edilsin mi?" \
                        --width=450; then
                        zenity --info --title="Bilgi" --text="Geri yukleme iptal edildi." --width=350
                        continue
                    fi
                fi

                cikti=$(yedek_geri_yukle "$secilen" "$hedef" "evet" 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "Geri Yukleme Sonucu" "$cikti" "info"
                ;;
            6)
                cikti=$(rapor_uret 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "Yedekleme ve Disk Raporu" "$cikti" "text"
                ;;
            7)
                cikti=$(cron_ekle 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "Cron Ekleme" "$cikti" "info"
                ;;
            8)
                cikti=$(cron_kaldir 2>&1)
                durum=$?
                gui_sonuc_goster "$durum" "Cron Kaldirma" "$cikti" "info"
                ;;
            9)
                break
                ;;
        esac
    done

    return 0
}
