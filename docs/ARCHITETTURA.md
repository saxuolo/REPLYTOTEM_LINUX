# Architettura

## Obiettivi del progetto

Reply Totem Linux nasce con quattro obiettivi:

1. **Avviabile da chiavetta USB** su PC comuni, sia con firmware BIOS sia con firmware UEFI.
2. **Identità Reply Totem completa**: dal menu di avvio al desktop, tutto è nei colori nero e verde del logo ufficiale.
3. **Leggera**: la ISO deve stare sotto 1,8 GB. Quella attuale pesa circa 940 MB.
4. **Installabile**: oltre all'uso live, il sistema si installa sul disco con un installer grafico.

## Base

| Elemento | Scelta | Motivo |
|---|---|---|
| Distribuzione di partenza | Debian 13 "trixie" | Stabile, con supporto a lungo termine, ottimo supporto hardware e strumenti ufficiali per creare sistemi live |
| Architettura | amd64 (x86_64) | Copre praticamente tutti i PC attuali |
| Strumento di build | `live-build` (Debian Live Project) | Lo strumento ufficiale Debian per le immagini live. L'intera configurazione vive in un albero di file versionabile |
| Desktop | XFCE | Leggero, veloce anche su PC datati, interamente personalizzabile con file di configurazione |
| Display manager | LightDM + greeter GTK | Leggero, con tema configurabile |
| Splash di avvio | Plymouth | Animazione di avvio con il logo invece del testo del kernel |
| Installer | Calamares | Installer grafico usato da molte distribuzioni, con supporto per i sistemi live Debian |
| Browser | Firefox ESR, ribrandizzato come Totem Browser | Motore maturo e aggiornato; le policy aziendali permettono di cambiarne l'aspetto senza ricompilarlo |

## Formato dell'immagine

L'immagine è una **ISO ibrida** (`*.hybrid.iso`). Lo stesso file:

- si masterizza su DVD;
- si scrive byte per byte su una chiavetta USB (`dd`, Rufus in modalità DD, Etcher);
- si avvia con due bootloader:
  - **ISOLINUX/SYSLINUX** su PC con BIOS (Legacy/CSM);
  - **GRUB EFI** su PC con UEFI.

Il sistema live è compresso in un file **SquashFS**. All'avvio viene montato in sola lettura, con sopra un livello scrivibile in RAM (overlayfs). Per questo le modifiche fatte in live si perdono allo spegnimento.

## Struttura logica

```
┌──────────────────────────────────────────────────────────┐
│  Bootloader (ISOLINUX per BIOS / GRUB per UEFI)          │  tema nero/verde, logo Reply Totem
├──────────────────────────────────────────────────────────┤
│  Kernel Linux Debian + initramfs (live-boot)             │
│  Plymouth splash                                         │  logo Reply Totem
├──────────────────────────────────────────────────────────┤
│  SquashFS (filesystem root) + overlay in RAM             │
│   ├─ LightDM (autologin utente "totem" in live)          │
│   ├─ XFCE (tema, pannello, menu, sfondo)                 │
│   ├─ Totem Browser (Firefox ESR + policy + branding)     │
│   ├─ Totem Social (app con i link ai social)             │
│   ├─ Selettore sfondi (media kit + ~/Immagini/Sfondi)    │
│   ├─ ttm (banner del team nel terminale)                 │
│   └─ Calamares (installazione su disco)                  │
└──────────────────────────────────────────────────────────┘
```

## Principi di personalizzazione

- **Configurazione, non fork.** Non è stato ricompilato nessun pacchetto Debian. Tutta la personalizzazione avviene tramite:
  - file di configurazione inseriti nell'immagine (`includes.chroot`);
  - script eseguiti durante la build (hook);
  - le policy di Firefox ESR.

  Così gli aggiornamenti di sicurezza Debian si applicano normalmente.
- **Un solo script di generazione.** L'intero albero di `live-build` è prodotto da uno script (`setup_totem_linux.sh`). Ogni build parte da zero ed è riproducibile.
- **Impostazioni per tutti gli utenti.** Le configurazioni del desktop stanno in `/etc/skel`. Le ereditano sia l'utente live sia ogni utente creato dopo l'installazione.
- **Palette unica.** Gli stessi colori del logo (nero e verde Reply Totem) sono usati in bootloader, splash, login, tema GTK/XFCE, terminale e browser.
