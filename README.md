# TrueHRV — HRV Matutino y Test Ortostático para Garmin (ANT+ / BLE)

[![CI](https://github.com/jon/true-hrv/actions/workflows/ci.yml/badge.svg)](https://github.com/jon/true-hrv/actions/workflows/ci.yml)

**TrueHRV** es una aplicación nativa para relojes **Garmin Connect IQ** (94 familias de relojes: Fenix 6/7/8/9, Epix, Enduro, Forerunner, Instinct AMOLED, MARQ, Venu, Vivoactive) que replica el flujo de **HRV4Training** directamente en el reloj — sin sacar el móvil y usando **exclusivamente sensores externos reales** (Polar H10, Polar H9, Garmin HRM-Pro/Dual, Wahoo TICKR, Polar Verity Sense) por **ANT+ y BLE directos**.

> **Sin fallback óptico de muñeca:** TrueHRV bloquea explícitamente `Toybox.Sensor` para garantizar intervalos RR reales y avisa en pantalla si conectas un brazalete que solo envía BPM (como el **COROS Heart Rate Monitor**).

---

## Características principales

| Característica | HRV Analysis | Test HRV | HRV4Training | **TrueHRV** |
|---|---|---|---|---|
| 100% autónomo en el reloj | Sí | Sí | No (móvil) | **Sí** |
| ANT+ y BLE directos (sin fallback óptico) | Parcial | No (óptico) | Sí (vía móvil) | **Sí (ANT+ y BLE)** |
| **Test Ortostático guiado** (Tumbado → De pie) | No | No | No | **Sí (ΔFC, Pico FC, Ratio)** |
| Filtro de artefactos (mediana local + ectópicos) | Básico | No | Sí | **Sí (15% / 20% / 25%)** |
| Baseline 7 días vs Rango normal 60 días (SWC) | No | No | Sí | **Sí (+ gráfica 14 días)** |
| Cuestionario subjetivo + 8 etiquetas | No | No | Sí | **Sí (en el reloj)** |
| Sync directo API *Wellness* de Intervals.icu | Indirecto | No | Sí | **Sí (PUT directo)** |
| Campos FIT personalizados en Garmin Connect | Sí | Sí | No | **Sí (13 campos FIT)** |

---

## Estructura del repositorio

```text
true-hrv/
├── .github/workflows/ci.yml        # CI automático (tests + validación XML/Monkey C)
├── .vscode/tasks.json              # Tareas de compilación, simulador y exportación
├── docs/ARCHITECTURE.md            # Diagramas de estado, ANT+/BLE y algoritmo SWC
├── manifest.xml                    # 94 familias Garmin soportadas + permisos + EN/ES
├── monkey.jungle                   # Configuración de compilación Connect IQ
├── resources/                      # Icono, FIT contributions, ajustes, strings EN
├── resources-spa/                  # Localización completa en español
├── scripts/build.sh                # Script CLI: build .prg / simulador / export .iq
├── source/
│   ├── TrueHrvApp.mc               # AppBase + entrada Glance
│   ├── export/                     # FitRecorder (campos 0..12) + IntervalsSync
│   ├── hrv/                        # HrvCalculator + BaselineEngine (7d vs 60d SWC)
│   ├── models/                     # HrvModels (DailyRecord, BaselineStatus, Tags)
│   ├── sensors/                    # AntHrmReceiver, BleHrmReceiver, SensorManager
│   ├── storage/                    # AppConfig + HistoryStore (90 días)
│   ├── ui/                         # Home, Measure, Questionnaire, Summary, Trends, History, Menu, Glance
│   └── utils/                      # LicenseManager (trial/clave opcional para distribución)
├── tests/verify_project.py         # Suite de validación estática y tests numéricos
├── CHANGELOG.md
└── LICENSE
```

Más detalles técnicos en [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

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

## Sincronización con Intervals.icu

1. En [intervals.icu](https://intervals.icu) → **Settings → Developer Settings**, copia tu **API Key**.
2. En la app móvil **Garmin Connect IQ** → **TrueHRV → Configuración**:
   - Activa **Sincronizar Intervals.icu**
   - **ID Atleta:** `0`
   - **API Key:** pega tu clave y guarda.

---

## Publicación en GitHub y Connect IQ Store

> **Consejo comercial:** Si vas a vender TrueHRV como app de pago en la Garmin Connect IQ Store (Garmin Pay o `LicenseManager`), crea el repositorio en GitHub como **Privado** (`gh repo create true-hrv --private`). Asegúrate siempre de que `developer_key.der` no está versionado.
