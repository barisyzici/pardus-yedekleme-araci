#!/bin/bash
# Terminal arayuzu (TUI - whiptail) kutuphanesi

# Uzun veya kisa ciktilari whiptail penceresinde gosteren yardimci fonksiyon
tui_mesaj_goster() {
    local baslik="$1"
    local icerik="$2"
    whiptail --title "$baslik" --scrolltext --msgbox "$icerik" 20 75
}

# Yedek dizininden whiptail --menu ile bir yedek dosyasi sectiren yardimci fonksiyon
tui_yedek_sec() {
    local dosyalar=()
    local menu_secenekleri=()
    local dosya boyut secim

    if [ ! -d "$YEDEK_DIZINI" ]; then
        whiptail --title "Bilgi" --msgbox "Yedek dizini henuz yok ($YEDEK_DIZINI)." 8 60
        return 1
    fi

    mapfile -t dosyalar < <(
        find "$YEDEK_DIZINI" -maxdepth 1 -type f -printf "%T@ %f\n" 2>/dev/null \
        | sort -rn \
        | awk '{print $2}' \
        | grep -E '^yedek_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\.tar\.gz$'
    )

    if [ "${#dosyalar[@]}" -eq 0 ]; then
        whiptail --title "Bilgi" --msgbox "Kayitli yedek bulunamadi." 8 50
        return 1
    fi

    for dosya in "${dosyalar[@]}"; do
        boyut=$(du -h "$YEDEK_DIZINI/$dosya" | awk '{print $1}')
        menu_secenekleri+=("$dosya" "$boyut")
    done

    if ! secim=$(whiptail --title "Yedek Secimi" --menu "Islem yapilacak yedegi seciniz:" 18 70 8 "${menu_secenekleri[@]}" 3>&1 1>&2 2>&3); then
        return 1
    fi

    echo "$YEDEK_DIZINI/$secim"
    return 0
}

# TUI ana menusunu baslatan fonksiyon
tui_baslat() {
    if ! bagimlilik_kontrol "tui"; then
        return 1
    fi

    local secim girdi secilen hedef cikti
    local dizinler=()

    while true; do
        if ! secim=$(whiptail --title "Pardus Yedekleme ve Geri Yukleme Araci" \
            --menu "Bir islem seciniz:" 19 68 9 \
            "1" "Yedek Al" \
            "2" "Yedekleri Listele" \
            "3" "Yedek Icerigi Goster" \
            "4" "Yedek Dogrula (SHA256)" \
            "5" "Yedekten Geri Yukle" \
            "6" "Rapor Uret ve Goster" \
            "7" "Cron Gorevi Ekle" \
            "8" "Cron Gorevi Kaldir" \
            "9" "Cikis" \
            3>&1 1>&2 2>&3); then
            # Iptal veya ESC tusuna basildi
            break
        fi

        case "$secim" in
            1)
                if ! girdi=$(whiptail --title "Yedek Al" \
                    --inputbox "Yedeklenecek dizin(ler)i yaziniz (boslukla ayirin):" \
                    10 68 "$KAYNAK_DIZINLER" 3>&1 1>&2 2>&3); then
                    continue
                fi

                if [ -z "$girdi" ]; then
                    cikti=$(yedek_al 2>&1)
                else
                    read -r -a dizinler <<< "$girdi"
                    cikti=$(yedek_al "${dizinler[@]}" 2>&1)
                fi
                tui_mesaj_goster "Yedek Alma Sonucu" "$cikti"
                ;;
            2)
                cikti=$(yedek_listele 2>&1)
                tui_mesaj_goster "Yedek Listesi" "$cikti"
                ;;
            3)
                if ! secilen=$(tui_yedek_sec); then
                    continue
                fi
                cikti=$(yedek_icerik "$secilen" 2>&1)
                tui_mesaj_goster "Yedek Icerigi" "$cikti"
                ;;
            4)
                if ! secilen=$(tui_yedek_sec); then
                    continue
                fi
                cikti=$(yedek_dogrula "$secilen" 2>&1)
                tui_mesaj_goster "SHA256 Dogrulama" "$cikti"
                ;;
            5)
                if ! secilen=$(tui_yedek_sec); then
                    continue
                fi

                if ! hedef=$(whiptail --title "Geri Yukleme Hedefi" \
                    --inputbox "Geri yuklenecek hedef dizini yaziniz:" \
                    10 68 "$HOME/geri_yukleme" 3>&1 1>&2 2>&3); then
                    continue
                fi

                if [ -z "$hedef" ]; then
                    whiptail --title "Hata" --msgbox "Hedef dizin bos birakilamaz." 8 50
                    continue
                fi

                # Hedef dizin bos degilse whiptail --yesno ile onay al
                if [ -n "$(ls -A "$hedef" 2>/dev/null)" ]; then
                    if ! whiptail --title "Uzerine Yazma Onayi" \
                        --yesno "Hedef dizin ($hedef) bos degil. Mevcut dosyalarin uzerine yazilabilir. Devam edilsin mi?" \
                        10 68; then
                        whiptail --title "Bilgi" --msgbox "Geri yukleme iptal edildi." 8 50
                        continue
                    fi
                fi

                cikti=$(yedek_geri_yukle "$secilen" "$hedef" "evet" 2>&1)
                tui_mesaj_goster "Geri Yukleme Sonucu" "$cikti"
                ;;
            6)
                cikti=$(rapor_uret 2>&1)
                tui_mesaj_goster "Yedekleme ve Disk Raporu" "$cikti"
                ;;
            7)
                cikti=$(cron_ekle 2>&1)
                tui_mesaj_goster "Cron Ekleme" "$cikti"
                ;;
            8)
                cikti=$(cron_kaldir 2>&1)
                tui_mesaj_goster "Cron Kaldirma" "$cikti"
                ;;
            9)
                break
                ;;
        esac
    done

    return 0
}
