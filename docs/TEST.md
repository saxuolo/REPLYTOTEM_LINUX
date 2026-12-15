# Test

## Verifiche fatte in macchina virtuale (QEMU)

Ogni build è stata avviata in QEMU, sia con firmware **BIOS** (SeaBIOS) sia con firmware **UEFI** (OVMF).

| Area | Verifica | Esito |
|---|---|---|
| Avvio BIOS | Menu ISOLINUX nero/verde con logo, avvio fino al desktop | ✅ |
| Avvio UEFI | Menu GRUB nero/verde con logo, avvio fino al desktop | ✅ |
| Splash | Plymouth mostra il logo Reply Totem | ✅ |
| Desktop | Sfondo predefinito, pannello, menu Start | ✅ |
| `ttm` | Banner con i colori del logo | ✅ |
| Rete | Connessione a internet, `ping` | ✅ |
| Audio | Riproduzione audio | ✅ |
| Totem Browser | Avvio, branding, interfaccia verde, segnalibri Reply Totem | ✅ |
| Totem Social | Tutti i collegamenti aprono il canale corretto | ✅ |
| Sfondi | Il selettore mostra solo lo sfondo predefinito e quelli del media kit | ✅ |
| Sfondi personali | Un'immagine copiata in `~/Immagini/Sfondi` compare e si applica | ✅ |
| Installer | Installazione UEFI su disco virtuale vuoto da 20 GB (circa 10 min), riavvio fino a GRUB, login e desktop | ✅ |
| Chiavetta USB | ISO scritta e riletta: identica byte per byte | ✅ |
| Release v1.0 | ISO scaricata da GitHub: immagine avviabile con etichetta `REPLY_TOTEM_LINUX`, SHA-256 `4b3bdc90279e…` | ✅ |

## Problemi noti

| Problema | Stato |
|---|---|
| Il menu di spegnimento nella schermata di login non mostra le icone | Aperto |
| La finestra "Informazioni" di Totem Browser riporta il nome Firefox | Aperto (richiede ricompilazione) |
| Secure Boot non supportato (bootloader non firmato) | Aperto: per ora va disattivato |
| Le modifiche in modalità live non vengono salvate | Comportamento previsto: per salvarle bisogna installare il sistema |

## Prove su hardware reale

La compatibilità con l'hardware fisico va verificata PC per PC. Se provi la distro sul tuo computer, controlla questo:

- [ ] La chiavetta si avvia (indica se in modalità UEFI o BIOS)
- [ ] Secure Boot attivo o disattivato
- [ ] Risoluzione dello schermo corretta
- [ ] Wi-Fi: rileva le reti e si connette
- [ ] Rete cablata
- [ ] Audio da altoparlanti e cuffie
- [ ] Tastiera (layout italiano) e touchpad
- [ ] Porte USB
- [ ] Spegnimento e riavvio
- [ ] Installazione su disco (Cancella disco / Installa a fianco)

Apri una [Issue](https://github.com/saxuolo/REPLYTOTEM_LINUX/issues) con il modello del PC e l'esito di ogni voce.
