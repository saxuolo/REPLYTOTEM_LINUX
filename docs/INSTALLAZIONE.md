# Installazione

## 1. Scarica e verifica la ISO

Scarica `reply-totem-linux-amd64.hybrid.iso` dalla pagina [Releases](https://github.com/saxuolo/REPLYTOTEM_LINUX/releases/latest) e il file [`SHA256SUMS`](https://github.com/saxuolo/REPLYTOTEM_LINUX/blob/main/SHA256SUMS) dal repository. Mettili nella stessa cartella e controlla che la ISO sia integra:

```bash
sha256sum -c SHA256SUMS
```

```powershell
Get-FileHash .\reply-totem-linux-amd64.hybrid.iso -Algorithm SHA256
# confronta il risultato con il valore in SHA256SUMS
```

## 2. Crea la chiavetta USB

Serve una chiavetta da **almeno 2 GB**. **Il suo contenuto verrà cancellato.**

### Windows: Rufus

1. Apri [Rufus](https://rufus.ie) e seleziona la chiavetta.
2. Scegli la ISO.
3. Quando Rufus lo chiede, scegli **"Scrivi in modalità immagine DD"**.
4. Premi **Avvia**.

### Windows, macOS, Linux: balenaEtcher

Seleziona la ISO, seleziona la chiavetta e premi **Flash**.

### Linux: dd

```bash
lsblk                                   # individua la chiavetta, es. /dev/sdb
sudo dd if=reply-totem-linux-amd64.hybrid.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

## 3. Avvia dalla chiavetta

1. Inserisci la chiavetta e accendi o riavvia il PC.
2. Apri il menu di avvio. Il tasto cambia a seconda del produttore: di solito **F12**, F11, F10, F8 o Esc.
3. Scegli la voce USB. Se compaiono due voci, una con "UEFI" e una senza, preferisci quella **UEFI**.
4. Nel menu di avvio Reply Totem scegli la prima voce, **Live system (amd64)**. La seconda, "fail-safe mode", serve per i PC che non si avviano normalmente.

**Importante: disattiva Secure Boot.** Reply Totem Linux non ha un bootloader firmato e con Secure Boot attivo non parte. Entra nel BIOS/UEFI (di solito F2 o Canc all'accensione), cerca **Secure Boot** e mettilo su **Disabled**.

**Se la chiavetta non parte comunque:**
- Prova la voce "fail-safe mode".
- Su PC molto vecchi attiva **Legacy/CSM**.
- Riscrivi la chiavetta in modalità DD.

## 4. Modalità live

Il desktop si apre direttamente, già in italiano, con tastiera italiana e fuso orario di Roma.

- Utente: `totem`. Password (per esempio per `sudo`): `live`.
- Tutto funziona dalla RAM. **Allo spegnimento le modifiche e i file salvati si perdono.**
- È il modo giusto per provare la distro su un PC senza toccare il disco.

## 5. Installazione sul disco

> ⚠️ **Fai un backup dei tuoi dati prima di installare.** Le operazioni sulle partizioni possono cancellare il contenuto del disco.

1. Dal desktop live fai doppio clic su **Installa Reply Totem Linux**.
2. Scegli lingua, fuso orario e tastiera.
3. Scegli il partizionamento:
   - **Cancella disco**: Reply Totem Linux occupa tutto il disco. Tutto quello che c'era viene eliminato.
   - **Installa a fianco**: affianca Reply Totem Linux a un sistema esistente, per esempio Windows, ridimensionando la sua partizione. A ogni avvio puoi scegliere quale sistema usare.
4. Crea il tuo utente e la password.
5. Conferma e attendi. In una macchina di prova sono serviti circa 10 minuti. Alla fine l'installer rimuove dal sistema installato i componenti che servono solo in live, compreso se stesso.
6. Riavvia e togli la chiavetta.

Il sistema installato si avvia con il menu GRUB Reply Totem, poi mostra la schermata di login e il desktop. A differenza della modalità live, **le modifiche vengono salvate**.

Spazio richiesto: almeno **10 GB**. Il sistema appena installato ne occupa circa 3.

## 6. Aggiornamenti

Il sistema installato usa i repository Debian 13 "trixie", quindi riceve gli aggiornamenti di sicurezza ufficiali:

```bash
sudo apt update && sudo apt full-upgrade
```
