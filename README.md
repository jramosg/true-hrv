# TrueHRV — HRV Matutino y Test Ortostático para Garmin (ANT+ / BLE)

[![CI](https://github.com/jramosg/true-hrv/actions/workflows/ci.yml/badge.svg)](https://github.com/jramosg/true-hrv/actions/workflows/ci.yml)
[![License: PolyForm Noncommercial](https://img.shields.io/badge/license-PolyForm%20Noncommercial%201.0.0-blue)](LICENSE)
[![Garmin Connect IQ Store](https://img.shields.io/badge/Garmin%20Connect%20IQ-TrueHRV-007CC3?logo=garmin&logoColor=white)](https://apps.garmin.com/apps/8f60d99a-c554-4e6e-b13f-8e735cd04f2c)

![TrueHRV Banner](store/hero_image_1440x720.jpg)

**TrueHRV** es una aplicación nativa para relojes **Garmin Connect IQ** (**94 familias de relojes / 146 variantes de hardware**: Fenix 6/7/8/9, Epix, Enduro, Forerunner, Instinct AMOLED, MARQ, Venu, Vivoactive) diseñada para ofrecer un análisis matutino de recuperación y **Test Ortostático guiado** directamente en la muñeca — sin sacar el móvil y usando **exclusivamente sensores externos reales** (Polar H10, Polar H9, Garmin HRM-Pro/Dual, Wahoo TICKR, Polar Verity Sense) mediante **ANT+ y BLE directos**.

> **Sin fallback óptico de muñeca:** TrueHRV no importa ni llama a `Toybox.Sensor` para garantizar intervalos RR reales y avisa en pantalla (`¡Sin datos RR!`) si conectas un brazalete que solo envía BPM (como el **COROS Heart Rate Monitor**).

---

## Capturas de pantalla

<p align="center">
  <img src="store/screenshots/screen_1_readiness.jpg" width="160" alt="Readiness" />
  <img src="store/screenshots/screen_4_measuring.jpg" width="160" alt="Live Measurement" />
  <img src="store/screenshots/screen_2_orthostatic.jpg" width="160" alt="Orthostatic Test" />
  <img src="store/screenshots/screen_5_checkin.jpg" width="160" alt="Morning Check-In" />
  <img src="store/screenshots/screen_3_trends.jpg" width="160" alt="14-Day HRV Trend" />
</p>

---

## Características principales

| Característica | HRV Analysis | Test HRV | HRV4Training | **TrueHRV** |
|---|---|---|---|---|
| 100% autónomo en el reloj | Sí | Sí | No (móvil) | **Sí** |
| ANT+ y BLE directos (sin fallback óptico) | Parcial | No (óptico) | Sí (vía móvil) | **Sí (ANT+ y BLE)** |
| **Test Ortostático guiado** (Tumbado → De pie) | No | No | No | **Sí (ΔFC, Pico FC, Ratio)** |
| Filtro de artefactos (mediana local + ectópicos) | Básico | No | Sí | **Sí (15% / 20% / 25%)** |
| Media de 7 días frente a rango normal de 60 días | No | No | Sí | **Sí (+ gráfica 14 días)** |
| Cuestionario subjetivo + 8 etiquetas | No | No | Sí | **Sí (en el reloj)** |
| Sync directo API *Wellness* de Intervals.icu | Indirecto | No | Sí | **Sí (PUT directo por lotes)** |
| Campos FIT personalizados en Garmin Connect | Sí | Sí | No | **Sí (hasta 13 campos FIT)** |
| Puntuación 1–10 relativa a tu propia línea base | n/d | n/d | n/d | **Sí (5,0 = tu media de 60 días)** |
| Posición en el rango normal + página de Contexto (CV 7 días, rMSSD/RR, FC en reposo) | n/d | n/d | n/d | **Sí (en el reloj)** |
| Lecturas con señal pobre descartadas, con aviso para repetir | n/d | n/d | n/d | **Sí** |
| Análisis de etiquetas (cambio típico de rMSSD) + consistencia de 14 días | n/d | n/d | n/d | **Sí (en el reloj)** |
| Restaurar historial desde Intervals.icu | n/d | n/d | n/d | **Sí (solo días con la marca TrueHRV)** |

*n/d: no verificado para esa aplicación.*

---

## Documentación y recursos de la Store

- **Garmin Connect IQ Store:** [Descargar TrueHRV en Connect IQ Store](https://apps.garmin.com/apps/8f60d99a-c554-4e6e-b13f-8e735cd04f2c)
- **Guía del atleta:** [docs/USER_GUIDE.md](docs/USER_GUIDE.md)
- **Arquitectura técnica:** [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- **Política de privacidad (EN/ES):** [PRIVACY.md](PRIVACY.md) y web lista para GitHub Pages en [docs/index.html](docs/index.html)
- **Textos listos para Connect IQ Store:** [store/STORE_LISTING_EN.md](store/STORE_LISTING_EN.md) y [store/STORE_LISTING_ES.md](store/STORE_LISTING_ES.md)
- **Assets de Store:** Hero [1440×720](store/hero_image_1440x720.jpg), Cover [500×500](store/cover_image_500x500.jpg) y 5 capturas (`454×454`, `< 150 KB`) en [store/screenshots/](store/screenshots/)

---

## Estructura del repositorio

```text
true-hrv/
├── .github/workflows/ci.yml        # CI automático (tests + validación XML/Monkey C/assets)
├── .vscode/tasks.json              # Tareas de compilación, simulador y exportación
├── docs/
│   ├── ARCHITECTURE.md             # Diagramas de estado, ANT+/BLE y algoritmo SWC
│   ├── USER_GUIDE.md               # Manual completo para el atleta (ES + EN)
│   ├── BETA_HISTORY.md             # Historia de los builds beta privados (nunca publicados)
│   ├── index.html                  # Landing + Política de Privacidad para GitHub Pages
│   └── img/                        # Copias de imágenes para GitHub Pages
├── store/
│   ├── hero_image_1440x720.jpg     # Hero Banner oficial (1440x720)
│   ├── cover_image_500x500.jpg     # Cover Image oficial (500x500)
│   ├── screenshots/                # 5 capturas 454x454 (<150 KB)
│   ├── STORE_LISTING_EN.md         # Ficha lista para copiar en Connect IQ Store (EN)
│   └── STORE_LISTING_ES.md         # Ficha lista para copiar en Connect IQ Store (ES)
├── manifest.xml                    # 94 familias Garmin soportadas + permisos + EN/ES
├── monkey.jungle                   # Configuración de compilación Connect IQ
├── resources/                      # Icono 40x40, FIT contributions, ajustes, strings EN
├── resources-round-*/              # Iconos nativos 60x60 alta resolución para AMOLED
├── resources-spa/                  # Localización completa en español (con tildes)
├── scripts/build.sh                # Script CLI: build .prg / simulador / export .iq
├── scripts/set_version.py          # Fija la versión en todos los ficheros que la declaran
├── source/                         # Código fuente Monkey C
├── tests/verify_project.py         # Suite de validación estática, assets y tests numéricos
├── CHANGELOG.md                    # Primera versión pública (1.0.0, aún sin publicar)
├── PRIVACY.md
└── LICENSE
```

---

## Sensores compatibles

| Sensor | Protocolo | RR Reales | Compatible |
|---|---|---|---|
| **Polar H10** (ECG pecho) | ANT+ y BLE | Sí | **Recomendado** |
| **Polar H9** (ECG pecho) | ANT+ y BLE | Sí | Sí |
| **Garmin HRM-Pro / Pro Plus / Dual** | ANT+ y BLE | Sí | Sí |
| **Wahoo TICKR** | ANT+ y BLE | Sí | Sí |
| **Polar Verity Sense** (brazalete) | ANT+ y BLE (PPI) | Sí | Sí |
| **COROS Heart Rate Monitor** | Solo BLE | **No** (solo BPM) | **No compatible** |

---

## Compilación y pruebas (macOS)

1. Instala **Garmin Connect IQ SDK Manager** desde [developer.garmin.com/connect-iq/sdk](https://developer.garmin.com/connect-iq/sdk/) y descarga el SDK + los dispositivos.
2. Genera tu clave local `developer_key.der` *(excluida en `.gitignore`, nunca la subas al repo)*:
   ```bash
   openssl genrsa -out developer_key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
   rm -f developer_key.pem
   ```
3. Compila, simula o exporta para Connect IQ Store:
   ```bash
   ./scripts/build.sh fenix7pro        # Genera bin/TrueHRV-fenix7pro.prg
   ./scripts/build.sh --sim fenix7pro  # Abre el simulador
   ./scripts/build.sh --export         # Genera bin/TrueHRV.iq (146 targets)
   ```
4. Ejecuta la suite de verificación:
   ```bash
   python3 tests/verify_project.py
   ```

---

## Licencia

Código bajo **[PolyForm Noncommercial License 1.0.0](LICENSE)**: puedes leerlo, usarlo, modificarlo y compartirlo para fines **no comerciales** (uso personal, estudio, investigación, docencia). El uso comercial, incluida la redistribución de la app del reloj o de derivados en tiendas o servicios de pago, requiere permiso escrito del titular. Es *source-available*, no open source según la OSI.

El nombre y el logotipo de TrueHRV no están cubiertos por la licencia.

## Repositorios relacionados

Este repositorio contiene solo la app del reloj, su documentación y la investigación. La web y el backend de TrueHRV Cloud viven en repositorios privados; los tests del backend usan `tests/verify_project.py` de este repositorio como implementación de referencia.
