# Processo di build

Questa pagina descrive come è stata costruita la ISO e come ricostruirla da zero.

## 1. Ambiente di sviluppo

La distro è stata sviluppata su un PC Windows tramite **WSL2** (Windows Subsystem for Linux), con **Debian** come sistema ospite. Questi sono i passaggi per prepararlo.

```powershell
# Da PowerShell come amministratore
wsl --install -d Debian
# Riavvio completo del PC (necessario per attivare la virtualizzazione)
```

Dentro Debian (WSL):

```bash
sudo apt update
sudo apt install -y live-build debootstrap squashfs-tools xorriso \
                    isolinux syslinux-common grub-efi-amd64-bin mtools dosfstools \
                    qemu-system-x86 ovmf
```

- `live-build` e le sue dipendenze servono a generare l'immagine.
- **QEMU** e **OVMF** (firmware UEFI per QEMU) servono a provare la ISO in macchina virtuale, in modalità BIOS e UEFI.

Si può fare la build anche su una macchina Debian o Ubuntu nativa: i comandi sono gli stessi.

> **Nota su WSL:** lavora dentro il filesystem Linux (`~/...`) e non in `/mnt/c/...`. La build richiede permessi e collegamenti che il filesystem di Windows non supporta, e su `/mnt/c` è anche molto più lenta.

## 2. Generazione della configurazione

Lo script `setup_totem_linux.sh` crea da zero la cartella di lavoro di `live-build`. Fa queste cose:

1. **`lb config`**: imposta la distribuzione (`trixie`), l'architettura (`amd64`), il formato ISO ibrido, i bootloader (BIOS + UEFI), le aree dell'archivio Debian e i nomi di volume e prodotto.
2. **Elenco pacchetti** (`config/package-lists/*.list.chroot`): XFCE, LightDM, Plymouth, Firefox ESR, Calamares, gli strumenti di rete e di audio e le utility di base.
3. **File del sistema** (`config/includes.chroot/`): tutto quello che va copiato tale e quale nel filesystem finale:
   - `etc/skel/`: configurazione XFCE (pannello, menu, sfondo, terminale), cartella `Immagini/Sfondi`;
   - `usr/local/bin/ttm`: il comando del terminale;
   - `usr/share/backgrounds/`: sfondo predefinito e sfondi del media kit;
   - `usr/share/plymouth/themes/`: tema di avvio;
   - `etc/lightdm/`: tema della schermata di login;
   - policy, icone e lanciatori di Totem Browser e Totem Social;
   - configurazione e branding di Calamares.
4. **Parametri di avvio**: il sistema live parte con
   ```
   boot=live components quiet splash hostname=reply-totem username=totem user-fullname=Totem
   locales=it_IT.UTF-8 keyboard-layouts=it timezone=Europe/Rome
   ```
   Così lingua, tastiera e fuso orario sono già impostati in italiano.
5. **Hook** (`config/hooks/normal/*.hook.chroot`): script eseguiti dentro il sistema in costruzione, dopo l'installazione dei pacchetti. Completano la configurazione del sistema (tema di avvio, impostazioni di sistema, cache) e rimuovono i file superflui per ridurre la dimensione dell'immagine.
6. **Bootloader** (`config/bootloaders/`): tema nero/verde e logo per ISOLINUX (BIOS) e GRUB (UEFI), con le voci di menu Reply Totem.

## Struttura della ISO prodotta

```
/
├── .disk/info                 identificativo del supporto
├── EFI/boot/  efi.img         avvio UEFI (GRUB)
├── boot/grub/                 menu e tema GRUB
├── isolinux/                  avvio BIOS (menu, splash.png)
├── live/
│   ├── vmlinuz, initrd.img    kernel e initramfs (live-boot)
│   ├── filesystem.squashfs    l'intero sistema compresso
│   └── filesystem.packages    elenco dei pacchetti
└── sha256sum.txt              checksum dei file interni
```

Il volume ha etichetta `REPLY_TOTEM_LINUX`.

## 3. Build

Lo script e i file grafici che usa (logo, sfondo predefinito, cartella `wallpapers/`) sono nella cartella [`src/`](../src/) del repository. Lo script li cerca accanto a sé.

```bash
git clone https://github.com/saxuolo/REPLYTOTEM_LINUX.git
cd REPLYTOTEM_LINUX/src
chmod +x setup_totem_linux.sh
sudo ./setup_totem_linux.sh --dir ~/rt-build   # genera l'albero live-build
cd ~/rt-build
sudo ./auto/build                              # esegue lb build e salva build.log
```

Il risultato è l'immagine ibrida `reply-totem-linux-amd64.hybrid.iso` nella cartella di lavoro. Con `--build` lo script avvia la build da solo; con `--help` mostra tutte le opzioni.

Per ricostruire da zero:

```bash
sudo lb clean --purge
sudo lb build
```

Tempi indicativi: la prima build impiega 20–40 minuti, perché deve scaricare tutti i pacchetti. Le successive sono più rapide grazie alla cache.

## 4. Fasi interne di `lb build`

| Fase | Cosa succede |
|---|---|
| `bootstrap` | `debootstrap` scarica e installa un Debian trixie minimale |
| `chroot` | Installa i pacchetti dell'elenco, copia `includes.chroot`, esegue gli hook |
| `binary` | Comprime il sistema in SquashFS, prepara kernel e initramfs, installa ISOLINUX e GRUB EFI |
| `source` | Disattivata. I sorgenti sono disponibili dagli archivi Debian (vedi [LICENZE.md](LICENZE.md)) |

## 5. Ciclo di sviluppo

Lo sviluppo è andato avanti per iterazioni. Per ogni modifica:

1. Modifica dello script di generazione.
2. Nuova build in WSL.
3. Avvio della ISO in QEMU, in modalità BIOS e UEFI:
   ```bash
   # BIOS
   qemu-system-x86_64 -m 4096 -enable-kvm -cdrom reply-totem-linux-amd64.hybrid.iso
   # UEFI
   qemu-system-x86_64 -m 4096 -enable-kvm -bios /usr/share/ovmf/OVMF.fd \
                      -cdrom reply-totem-linux-amd64.hybrid.iso
   ```
4. Verifica visiva e funzionale (vedi [TEST.md](TEST.md)).
5. Per l'installer: macchina virtuale UEFI con un disco virtuale vuoto da 20 GB:
   ```bash
   qemu-img create -f qcow2 disco-test.qcow2 20G
   qemu-system-x86_64 -m 4096 -enable-kvm -bios /usr/share/ovmf/OVMF.fd \
                      -cdrom reply-totem-linux-amd64.hybrid.iso \
                      -drive file=disco-test.qcow2,format=qcow2
   ```

In WSL, `-enable-kvm` funziona solo se la virtualizzazione annidata è attiva. Senza quell'opzione, QEMU funziona lo stesso ma è più lento.

## 6. Scrittura su chiavetta e verifica

La ISO è stata scritta su una chiavetta USB come copia byte per byte. Poi la chiavetta è stata riletta e confrontata con la ISO, e i due contenuti coincidevano perfettamente.

```bash
sudo dd if=reply-totem-linux-amd64.hybrid.iso of=/dev/sdX bs=4M status=progress conv=fsync
sudo cmp -n $(stat -c%s reply-totem-linux-amd64.hybrid.iso) reply-totem-linux-amd64.hybrid.iso /dev/sdX && echo OK
```

(`/dev/sdX` è la chiavetta. Controllala con `lsblk` prima di scrivere: `dd` cancella tutto senza chiedere conferma.)

## 7. Secure Boot

La ISO usa GRUB EFI non firmato (`grub-efi-amd64-unsigned`) e non include `shim-signed`, quindi non si avvia con Secure Boot attivo. Per supportarlo bisognerebbe aggiungere i pacchetti `shim-signed` e `grub-efi-amd64-signed` e configurare live-build per usarli.

## 8. Pubblicazione

La ISO supera i 100 MB, il limite di GitHub per un singolo file nel repository. Per questo è pubblicata come allegato di una **Release**. Il checksum è nel file `SHA256SUMS` del repository:

```bash
sha256sum reply-totem-linux-amd64.hybrid.iso > SHA256SUMS
```
