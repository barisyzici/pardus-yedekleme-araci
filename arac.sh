#!/bin/bash
# Pardus Yedekleme ve Geri Yukleme Araci - Ana Betik

# Betigin bulundugu dizini guvenli sekilde bul
BETIK_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORE_DOSYASI="$BETIK_DIZINI/lib/core.sh"
AYAR_DOSYASI="$BETIK_DIZINI/ayar.conf"

# Cekirdek kutuphaneyi yukle
if [ ! -f "$CORE_DOSYASI" ]; then
    echo "Hata: Cekirdek kutuphane bulunamadi ($CORE_DOSYASI)." >&2
    exit 1
fi
# shellcheck source=lib/core.sh
source "$CORE_DOSYASI"

# Ayarlari yukle
if ! ayarlari_oku "$AYAR_DOSYASI"; then
    exit 1
fi

# Yardim metnini ekrana yazdiran fonksiyon
yardim_goster() {
    echo "Kullanim: ./arac.sh [SECENEK]"
    echo ""
    echo "Secenekler:"
    echo "  --gui                        Grafik arayuzu (zenity) baslatir"
    echo "  --tui                        Terminal arayuzunu (whiptail) baslatir"
    echo "  --yedekle [dizin...]        Belirtilen dizinleri (veya ayar.conf'takileri) yedekler"
    echo "  --listele                   Alinan yedekleri ad ve boyutlariyla listeler"
    echo "  --icerik <dosya>            Secilen yedek arsivinin icerigini gosterir"
    echo "  --dogrula <dosya>           Secilen yedegin SHA256 butunlugunu dogrular"
    echo "  --geri-yukle <dosya> <hedef> Yedegi dogrulayip hedef dizine geri yukler"
    echo "  --rapor                      Yedek ve disk alani raporu uretir"
    echo "  --cron-ekle                  Rapor gorevini crontab'a ekler"
    echo "  --cron-kaldir                Rapor gorevini crontab'dan kaldirir"
    echo "  -h, --yardim                 Bu yardim mesajini gosterir"
}

# Parametre verilmemisse yardimi goster
if [ $# -eq 0 ]; then
    echo "Hata: Bir parametre belirtmelisiniz." >&2
    yardim_goster
    exit 1
fi

# Komut satiri parametrelerini isle
case "$1" in
    --gui)
        GUI_DOSYASI="$BETIK_DIZINI/lib/gui.sh"
        if [ ! -f "$GUI_DOSYASI" ]; then
            echo "Hata: GUI kutuphanesi bulunamadi ($GUI_DOSYASI)." >&2
            exit 1
        fi
        # shellcheck source=lib/gui.sh
        source "$GUI_DOSYASI"
        if ! gui_baslat; then
            exit 1
        fi
        exit 0
        ;;
    --tui)
        TUI_DOSYASI="$BETIK_DIZINI/lib/tui.sh"
        if [ ! -f "$TUI_DOSYASI" ]; then
            echo "Hata: TUI kutuphanesi bulunamadi ($TUI_DOSYASI)." >&2
            exit 1
        fi
        # shellcheck source=lib/tui.sh
        source "$TUI_DOSYASI"
        if ! tui_baslat; then
            exit 1
        fi
        exit 0
        ;;
    --yedekle)
        shift
        if ! yedek_al "$@"; then
            exit 1
        fi
        exit 0
        ;;
    --listele)
        if ! yedek_listele; then
            exit 1
        fi
        exit 0
        ;;
    --icerik)
        if [ -z "$2" ]; then
            echo "Hata: --icerik icin bir yedek dosyasi belirtmelisiniz." >&2
            exit 1
        fi
        if ! yedek_icerik "$2"; then
            exit 1
        fi
        exit 0
        ;;
    --dogrula)
        if [ -z "$2" ]; then
            echo "Hata: --dogrula icin bir yedek dosyasi belirtmelisiniz." >&2
            exit 1
        fi
        if ! yedek_dogrula "$2"; then
            exit 1
        fi
        exit 0
        ;;
    --geri-yukle)
        if [ -z "$2" ] || [ -z "$3" ]; then
            echo "Hata: --geri-yukle icin <dosya> ve <hedef> belirtmelisiniz." >&2
            exit 1
        fi
        if ! yedek_geri_yukle "$2" "$3"; then
            exit 1
        fi
        exit 0
        ;;
    --rapor)
        if ! rapor_uret; then
            exit 1
        fi
        exit 0
        ;;
    --cron-ekle)
        if ! cron_ekle; then
            exit 1
        fi
        exit 0
        ;;
    --cron-kaldir)
        if ! cron_kaldir; then
            exit 1
        fi
        exit 0
        ;;
    -h|--yardim)
        yardim_goster
        exit 0
        ;;
    *)
        echo "Hata: Bilinmeyen parametre: $1" >&2
        yardim_goster
        exit 1
        ;;
esac
