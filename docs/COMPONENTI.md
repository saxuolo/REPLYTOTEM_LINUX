# Componenti e branding

## Palette

L'intero sistema usa i colori del logo Reply Totem: **nero** come sfondo e **verde** come colore di accento, per selezioni, bordi, titoli e testo evidenziato. Il logo ufficiale sostituisce ogni logo generico di Debian o di XFCE.

## Avvio

| Fase | Componente | Personalizzazione |
|---|---|---|
| Menu di avvio BIOS | ISOLINUX | Sfondo nero con logo (`isolinux/splash.png`), voci di menu in verde |
| Menu di avvio UEFI | GRUB | Tema grafico nero/verde con logo |
| Caricamento | Plymouth | Tema dedicato: logo Reply Totem su nero |
| Login | LightDM + GTK greeter | Sfondo e colori Reply Totem. In live l'accesso dell'utente `totem` è automatico |

## Desktop XFCE

- Sfondo predefinito Reply Totem.
- Pannello con menu Start (Whisker Menu, logo Reply Totem, apribile anche con il tasto Windows), lanciatori rapidi per Totem Browser, Thunar e terminale, area di notifica e orologio.
- Tema scuro con accenti verdi.
- Icone sul desktop live: **Installa Reply Totem Linux**, **Totem Browser**, **Totem Social**.
- Tutte le impostazioni stanno in `/etc/skel/.config/xfce4/`, quindi le eredita ogni nuovo utente.
- All'accesso parte lo script `/usr/local/bin/totem-session-setup` (da `/etc/xdg/autostart`). Lo script:
  - crea le cartelle utente e `~/Immagini/Sfondi`;
  - imposta lo sfondo alla prima sessione e poi rispetta la scelta dell'utente;
  - assegna le scorciatoie: Windows apre il menu, Windows+E apre Thunar;
  - in live mette sulla scrivania l'icona dell'installer.
- La grafica comune (logo, avatar, sfondo, immagini di GRUB, login e Plymouth) è in `/usr/share/reply-totem/`.

## Comando `ttm`

`ttm` è uno script Bash in `/usr/local/bin/ttm`. Stampa nel terminale il logo ASCII Reply Totem in verde e bianco, il motto e alcune informazioni di sistema. Parte anche all'apertura di ogni terminale. Il terminale XFCE è preconfigurato con sfondo nero e palette verde.

```
ttm [opzioni]
  -n, --no-clear   non pulisce lo schermo prima di stampare
  -c, --compact    versione compatta (senza logo grande)
  -v, --version    mostra la versione
  -h, --help       mostra l'aiuto

Variabili:
  TTM_MOTTO="..."  personalizza il motto
  TTM_DISABLE=1    (in ~/.bashrc) non mostra ttm all'apertura del terminale
  NO_COLOR=1       output senza colori
```

## Totem Browser

Totem Browser è **Firefox ESR** (il pacchetto ufficiale Debian `firefox-esr`) con un'identità Reply Totem, senza ricompilazione:

- **Lanciatore e icona propri**: `/usr/share/applications/totem-browser.desktop` richiama lo script `/usr/local/bin/totem-browser`, che avvia `firefox-esr --class TotemBrowser`. Così la finestra ha icona e nome Totem Browser.
- **Browser predefinito** del sistema.
- **Policy aziendali** (`/etc/firefox-esr/policies/policies.json`):
  - pagina iniziale https://www.replytotem.com/;
  - segnalibri del team nella barra, senza i segnalibri predefiniti;
  - telemetria e Firefox Studies disattivati;
  - nessuna pagina di benvenuto o di aggiornamento;
  - nessun controllo del browser predefinito.
- **Aspetto**: profilo predefinito in `/etc/skel/.mozilla/firefox/totem.default/` con `userChrome.css` (interfaccia nero/verde) e `user.js`.

Limite noto: la finestra "Informazioni" e alcune stringhe interne mostrano ancora il nome Firefox. Per cambiarle bisognerebbe ricompilare il browser.

## Totem Social

È un'app desktop (`totem-social.desktop`, icona `totem-social.svg`) che apre in Totem Browser la pagina locale `/usr/share/reply-totem/social/index.html`. La pagina ha un pulsante per ogni canale ufficiale:

| Canale | Indirizzo |
|---|---|
| Instagram | https://www.instagram.com/reply_totem/ |
| TikTok | https://tiktok.com/@reply_totem |
| YouTube | https://youtube.com/@replytotem |
| Twitch | https://www.twitch.tv/reply_totem |
| X | https://x.com/reply_totem |
| Discord | https://discord.gg/replytotem |
| Facebook | https://www.facebook.com/ReplyTotem/ |
| LinkedIn | https://www.linkedin.com/company/reply-totem/ |
| Sito | https://www.replytotem.com/ |
| Store | https://store.replytotem.com/ |
| News | https://www.replytotem.com/news/ |
| Gaming house | https://www.replytotem.com/gaming-house/ |

## Sfondi

Nel selettore sfondi di XFCE compaiono solo questi:

1. lo **sfondo predefinito** Reply Totem;
2. le quattro **immagini del media kit ufficiale** Reply Totem (replytotem.com/media-kit), in `/usr/share/backgrounds/reply-totem/`: `reply-totem-desktop.jpg`, `reply-totem-nero.jpg`, `reply-totem-verde.jpg`, `reply-totem-bianco.jpg`;
3. le **immagini personali** (JPG o PNG) che l'utente copia in `~/Immagini/Sfondi`. La cartella viene creata automaticamente per ogni utente e contiene già i collegamenti agli sfondi ufficiali e un file `LEGGIMI.txt`. In alternativa: tasto destro su un'immagine in Thunar → "Imposta come sfondo".

## Installer (Calamares)

- Lanciatore **Installa Reply Totem Linux** sul desktop live. Richiama `/usr/local/bin/totem-install`, che funziona solo in live e avvia Calamares con i permessi di amministratore.
- Branding Calamares in `/etc/calamares/branding/reply-totem/`.
- Schermate: benvenuto → lingua e fuso orario → tastiera → partizionamento → utente → riepilogo → fine.
- Partizionamento:
  - **Cancella disco**: usa tutto il disco;
  - **Installa a fianco**: dual boot con un sistema già presente, per esempio Windows.
- Filesystem `ext4`. Su UEFI crea una partizione EFI da 512 MiB montata in `/boot/efi`. Lo swap è su file di default (si può scegliere anche nessuno, piccolo o con ibernazione).
- Fasi eseguite (`/etc/calamares/settings.conf`):
  1. partizionamento e montaggio;
  2. copia del sistema live (`unpackfs`);
  3. fstab, lingua, tastiera, utente, login, rete, orologio;
  4. pulizia;
  5. GRUB, Plymouth e initramfs.
- **Pulizia** (`shellprocess-cleanup.conf`): sul sistema installato rimuove l'icona e lo script dell'installer, i permessi sudo dell'utente live, i pacchetti `live-boot`, `live-config` e `calamares` e le loro dipendenze non più necessarie.
- Il sistema installato mantiene tutto il branding e occupa circa 2,9 GB.
