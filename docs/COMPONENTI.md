# Componenti e branding

## Palette

L'intero sistema usa i colori del logo Reply Totem: **nero** come sfondo e **verde** come colore di accento, per selezioni, bordi, titoli e testo evidenziato. Il logo ufficiale sostituisce ogni logo generico di Debian o di XFCE.

## Avvio

| Fase | Componente | Personalizzazione |
|---|---|---|
| Menu di avvio BIOS | ISOLINUX | Sfondo nero con logo, voci di menu in verde |
| Menu di avvio UEFI | GRUB | Tema grafico nero/verde con logo |
| Caricamento | Plymouth | Tema dedicato: logo Reply Totem su nero |
| Login | LightDM + GTK greeter | Sfondo e colori Reply Totem. In live l'accesso dell'utente `totem` è automatico |

## Desktop XFCE

- Sfondo predefinito Reply Totem.
- Pannello con menu Start (logo Reply Totem), lanciatori rapidi, area di notifica e orologio.
- Tema scuro con accenti verdi.
- Icone sul desktop live: **Installa Reply Totem Linux**, **Totem Browser**, **Totem Social**.
- Tutte le impostazioni stanno in `/etc/skel/.config/xfce4/`, quindi le eredita ogni nuovo utente.

## Comando `ttm`

`ttm` è uno script in `/usr/local/bin/ttm`. Stampa nel terminale il banner ASCII del team Reply Totem, colorato con codici colore ANSI che riproducono i colori del logo, e sotto il motto del team. Il terminale XFCE è preconfigurato con sfondo nero e palette verde.

```bash
ttm
```

## Totem Browser

Totem Browser è **Firefox ESR** (il pacchetto ufficiale Debian `firefox-esr`) con un'identità Reply Totem, senza ricompilazione:

- **Lanciatore e icona propri**: un file `.desktop` "Totem Browser" con il logo Reply Totem sostituisce quello di Firefox nei menu.
- **Browser predefinito** del sistema.
- **Policy aziendali** di Firefox ESR (`policies.json`):
  - pagina iniziale Reply Totem;
  - segnalibri del team nella barra;
  - nessuna schermata di benvenuto o telemetria al primo avvio.
- **Aspetto**: tema scuro con accenti verdi.

Limite noto: la finestra "Informazioni" e alcune stringhe interne mostrano ancora il nome Firefox. Per cambiarle bisognerebbe ricompilare il browser.

## Totem Social

È un'app desktop (voce di menu e icona) con i pulsanti verso tutti i canali ufficiali Reply Totem:

- Instagram, TikTok, YouTube, Twitch, X, Discord, Facebook, LinkedIn
- Sito ufficiale, store, news, gaming house

## Sfondi

Nel selettore sfondi di XFCE compaiono solo questi:

1. lo **sfondo predefinito** Reply Totem;
2. le **immagini del media kit ufficiale** Reply Totem (replytotem.com/media-kit);
3. le **immagini personali** che l'utente copia in `~/Immagini/Sfondi`. La cartella viene creata automaticamente per ogni utente.

## Installer (Calamares)

- Lanciatore **Installa Reply Totem Linux** sul desktop live.
- Branding Calamares con logo, colori e testi Reply Totem.
- Partizionamento:
  - **Cancella disco**: usa tutto il disco;
  - **Installa a fianco**: dual boot con un sistema già presente, per esempio Windows.
- Copia il sistema live sul disco, installa il bootloader GRUB e crea l'utente scelto durante l'installazione.
- Il sistema installato mantiene tutto il branding e occupa circa 2,9 GB.
