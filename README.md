# Reply Totem Linux

Distribuzione Linux live e installabile con il brand **Reply Totem**: desktop XFCE nero/verde, browser Totem Browser, app con tutti i social del team e il comando `ttm` nel terminale.

Basata su **Debian 13 "trixie"** (amd64), costruita con `live-build`. Avvio da chiavetta USB su PC con **BIOS** o **UEFI**, con la possibilità di installarla sul disco come un sistema operativo vero e proprio.

---

## Download

Scarica la ISO dalla pagina **[Releases](https://github.com/saxuolo/REPLYTOTEM_LINUX/releases/latest)**:

| File | Dimensione | Architettura |
|---|---|---|
| `reply-totem-linux-amd64.hybrid.iso` | ~940 MB | 64 bit (x86_64) |

Prima di usarla, verifica l'integrità con il checksum SHA-256 (anche nel file [`SHA256SUMS`](SHA256SUMS)):

```
4b3bdc90279ea77c04684239608b89d4c0a31dc4074b8d5ea2c06dfa305b822f  reply-totem-linux-amd64.hybrid.iso
```

```bash
# Linux / macOS
sha256sum reply-totem-linux-amd64.hybrid.iso
```

```powershell
# Windows (PowerShell)
Get-FileHash .\reply-totem-linux-amd64.hybrid.iso -Algorithm SHA256
```

## Avvio rapido

1. Scrivi la ISO su una chiavetta USB da almeno 2 GB con [Rufus](https://rufus.ie) (modalità "DD"), [balenaEtcher](https://etcher.balena.io) oppure `dd` su Linux. **Tutti i dati sulla chiavetta verranno cancellati.**
2. Disattiva **Secure Boot** nel BIOS/UEFI (vedi [Problemi noti](#problemi-noti)), riavvia il PC e scegli la chiavetta dal menu di avvio (di solito F12, F11, F8 o Esc).
3. Nel menu di avvio Reply Totem lascia selezionata la prima voce, **Live system (amd64)**, e premi Invio.
4. Il desktop si apre automaticamente, già in italiano, con tastiera italiana e fuso orario di Roma.

| Utente live | Password |
|---|---|
| `totem` | `live` |

In modalità live le modifiche **non vengono salvate** allo spegnimento. Per tenerle, installa il sistema sul disco con l'icona **Installa Reply Totem Linux** sul desktop.

Guida completa: [docs/INSTALLAZIONE.md](docs/INSTALLAZIONE.md)

## Cosa contiene

- **Desktop XFCE** con tema nero/verde, sfondo Reply Totem, menu Start e pannello personalizzati
- **Avvio brandizzato**: menu GRUB (UEFI) e ISOLINUX (BIOS), splash Plymouth e schermata di login LightDM con il logo Reply Totem
- **Comando `ttm`**: apre nel terminale il banner ASCII del team con i colori del logo
- **Totem Browser**: browser basato su Firefox ESR con identità Reply Totem, interfaccia verde e segnalibri del team
- **Totem Social**: un'app con i collegamenti a Instagram, TikTok, YouTube, Twitch, X, Discord, Facebook, LinkedIn, al sito, allo store, alle news e alla gaming house
- **Sfondi**: lo sfondo predefinito, quelli del media kit ufficiale e quelli personali messi nella cartella `~/Immagini/Sfondi`
- **Installer grafico** (Calamares) con le opzioni "Cancella disco" e "Installa a fianco"
- Rete con NetworkManager e firmware Wi-Fi per le schede più diffuse (Intel, Realtek, Atheros, Broadcom), audio con PipeWire, file manager Thunar

## Codice sorgente

Tutta la distro è generata dallo script [`src/setup_totem_linux.sh`](src/setup_totem_linux.sh), che si trova insieme a logo e sfondi nella cartella [`src/`](src/). Per ricostruire la ISO:

```bash
cd src
sudo ./setup_totem_linux.sh --dir ~/rt-build
cd ~/rt-build && sudo ./auto/build
```

Struttura dello script e opzioni: [src/README.md](src/README.md). Guida completa: [docs/BUILD.md](docs/BUILD.md).

## Documentazione tecnica

| Documento | Contenuto |
|---|---|
| [Architettura](docs/ARCHITETTURA.md) | Base Debian, struttura del sistema, scelte progettuali |
| [Processo di build](docs/BUILD.md) | Ambiente di sviluppo, `live-build`, struttura dell'albero, come ricostruire la ISO |
| [Componenti e branding](docs/COMPONENTI.md) | Tema, avvio, `ttm`, Totem Browser, Totem Social, sfondi, installer |
| [Installazione](docs/INSTALLAZIONE.md) | Scrivere la chiavetta, uso live, installazione su disco |
| [Test](docs/TEST.md) | Cosa è stato verificato e come provare la distro su hardware reale |
| [Licenze](docs/LICENZE.md) | Licenze del software incluso e sorgenti |

## Requisiti minimi

- CPU x86_64 (64 bit)
- 2 GB di RAM (4 GB consigliati)
- Chiavetta USB da 2 GB o più
- Per l'installazione: almeno 10 GB di spazio su disco (il sistema installato ne occupa circa 3 GB)

## Problemi noti

- Nella schermata di login, il menu di spegnimento mostra le voci senza icone.
- La finestra "Informazioni" di Totem Browser riporta ancora il nome del motore originale (Firefox).
- **Secure Boot non è supportato**: la ISO non contiene un bootloader firmato. Disattiva Secure Boot nel BIOS/UEFI prima di avviare la chiavetta e prima di installare.

Segnalazioni e proposte: apri una [Issue](https://github.com/saxuolo/REPLYTOTEM_LINUX/issues).

---

Reply Totem Linux non è un prodotto ufficiale Debian né Mozilla. Debian è un marchio di Software in the Public Interest, Inc.; Firefox è un marchio di Mozilla Foundation.
