# LibreELEC pentru Rikomagic MK808 (RK3066)

Construiește LibreELEC 12.2.1 (Kodi 21) pentru stick-ul MK808, pe Linux oficial
(kernel 6.16), cu decodare video hardware (hantro), placă grafică Mali-400 (lima)
și ieșire HDMI.

## Cum pornește

- Bootloader-ul original Rockchip din NAND rămâne neatins.
- Kernelul (cu device tree atașat) se scrie în partiția NAND `boot`
  (`boot-nand.img`, format Android boot image, ca `recovery.img` original).
- Sistemul (`SYSTEM`) și datele (`STORAGE`) stau pe cardul microSD.
- Linux nu are acces la NAND (controlerul e dezactivat în device tree).

## Fișiere produse (Releases)

| Fișier | Ce e |
|---|---|
| `LibreELEC-MK808-sdcard.img.xz` | imaginea pentru microSD |
| `boot-nand.img` | kernelul pentru partiția NAND `boot` |
| `rk3066a-mk808-kodi.dtb` | device tree (deja inclus în `boot-nand.img`) |
| `kernel.config` | configurația kernelului |

## Scriere în NAND (din modul de flash, cu rkflashtool)

```
rkflashtool w boot < boot-nand.img
rkflashtool b
```

Revenire la Android: `rkflashtool w boot < boot.img` (copia originală) și
`rkflashtool w kernel < kernel.img`, dacă a fost modificat.

## Limitări cunoscute

- Frecvența procesorului e limitată la 1,008 GHz (placa nu permite controlul
  tensiunii din Linux).
- Decodorul video: H.264, VP8, MPEG-2, maximum 1920×1088. Fără VP9/HEVC/AV1.
- Fără Widevine DRM (Netflix, Disney+ etc. nu merg).
