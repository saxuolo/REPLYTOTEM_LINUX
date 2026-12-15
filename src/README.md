# Codice sorgente

Reply Totem Linux è generata interamente dallo script **[`setup_totem_linux.sh`](setup_totem_linux.sh)**:
crea la configurazione `live-build` (Debian 13 "trixie", XFCE) con tutto il branding Reply Totem,
poi `lb build` produce la ISO.

## File

| File | A cosa serve |
|---|---|
| [`setup_totem_linux.sh`](setup_totem_linux.sh) | Lo script completo (bash, ~2500 righe) |
| `reply-totem-logo-outline.png` | Logo con bordo per sfondi scuri: icone, avvio, login, installer |
| `reply-totem-logo.png` | Logo ufficiale originale |
| `reply-totem-wallpaper.webp` | Sfondo predefinito del desktop e del login |
| `wallpapers/` | Sfondi del media kit, selezionabili dall'utente |

Lo script cerca logo, sfondo e cartella `wallpapers/` **accanto a sé**: non spostarli,
oppure indica dove sono con `--logo`, `--wallpaper` e `--wallpapers`.

## Struttura dello script

| Sezione | Contenuto |
|---|---|
| 0 | Controlli preliminari e dipendenze dell'host |
| 1 | `auto/config`: `lb config` (trixie, amd64, ISO ibrida, BIOS + UEFI) |
| 2 | Elenco pacchetti: XFCE, firmware, audio, rete, Firefox ESR, Calamares |
| 3 | Grafica: logo, sfondi, splash nero/verde |
| 4 | Tema GTK3 "ReplyTotem" (Adwaita dark + accenti verdi) |
| 5 | Configurazione XFCE in `/etc/skel`, cartella `Immagini/Sfondi`, Totem Browser, Totem Social, installer Calamares |
| 6 | LightDM, Plymouth, identità del sistema (`reply-totem`, `/etc/os-release`) |
| 7 | Comando `ttm` con il logo ASCII |
| 8 | Hook chroot: icone, pulizia, utente `totem` |
| 9 | Bootloader GRUB / ISOLINUX nero/verde |
| 10 | Riepilogo e build opzionale |

## Build

Su Debian/Ubuntu (o WSL2 Debian), come root, con ~15 GB liberi e connessione a Internet:

```bash
cd src
chmod +x setup_totem_linux.sh
sudo ./setup_totem_linux.sh --dir ~/rt-build    # genera l'albero live-build
cd ~/rt-build && sudo ./auto/build              # 20-40 minuti
```

Risultato: `~/rt-build/reply-totem-linux-amd64.hybrid.iso` (~940 MB).

Opzioni utili: `--build` lancia subito la build, `--force` rigenera una cartella esistente,
`--generate-only` scrive solo i file senza root (per revisione), `--help` mostra tutto.
Dettagli completi in [docs/BUILD.md](../docs/BUILD.md).

## Grafica

Logo e sfondi sono materiale ufficiale Reply Totem: non sono coperti da licenze libere
(vedi [docs/LICENZE.md](../docs/LICENZE.md)).
