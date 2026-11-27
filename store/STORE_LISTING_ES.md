# TrueHRV — Ficha de Connect IQ Store (Español)

Versión: 1.0.1 · Tipo: Watch App · Idiomas: inglés, español

---

## Nombre

TrueHRV

## Lema corto (≤ 80 caracteres)

HRV matutina y test ortostático con banda pectoral. Sin estimaciones de muñeca.

## Descripción

**TrueHRV convierte tu reloj Garmin y una banda pectoral en un control diario
de HRV.** Colócate la banda, pulsa START y obtén una recomendación clara
Verde / Ámbar / Rojo en aproximadamente un minuto.

TrueHRV nunca lee el sensor óptico de la muñeca. Todos los datos salen de
intervalos RR reales (latido a latido) enviados por una banda externa ANT+ o
Bluetooth LE. Si no encuentra banda, la app espera a que conectes una. No
recurre a datos de muñeca.

### Dos protocolos de test

- **HRV matutina**: una lectura en decúbito supino de 60, 90, 120 o 180 segundos.
- **Test ortostático guiado**: Supino → 15 s de levantarse → De pie. El reloj
  vibra en cada cambio de fase. Cada fase dura 90 s o 120 s. Registra rMSSD
  y frecuencia cardiaca en supino y de pie, la FC máxima al incorporarte y
  la variación de FC (ΔFC).

En ajustes hay una guía opcional de respiración a 6 respiraciones por minuto
y una espera de estabilización de 0 / 10 / 15 s.

### Bandas compatibles (ANT+ y BLE directos)

Se conecta directamente a la banda, sin necesidad del móvil durante el test:

- Polar H10, Polar H9, Polar Verity Sense
- Garmin HRM-Pro, Garmin HRM-Dual
- Wahoo TICKR
- Otras bandas con ANT+ Heart Rate estándar o servicio Bluetooth LE Heart
  Rate **que envíen intervalos RR**

Elige Auto (ANT+ y BLE), solo ANT+ o solo BLE. TrueHRV recuerda tu banda y
puedes olvidarla desde el menú.

> **Aviso: brazaletes que solo envían BPM.** Algunos dispositivos, como el
> brazalete COROS HRM, envían la frecuencia cardiaca sin intervalos RR. La
> HRV no se puede calcular solo con BPM. TrueHRV lo detecta y muestra
> "¡Sin datos RR!" en lugar de inventar un número. Usa una banda que
> transmita RR.

### Señal limpia, números honestos

- Descarta latidos fuera de 30–200 lpm, latidos que se desvían de la mediana
  local (Estricto 15% / Normal 20% / Permisivo 25%) y saltos aislados tipo
  extrasístole.
- Los latidos rechazados y los huecos de radio no se "puentean", así que no
  entran diferencias falsas en el rMSSD.
- Muestra rMSSD, ln(rMSSD), SDNN, pNN50, FC en reposo, porcentaje de
  artefactos y calidad de señal (Buena / Aceptable / Pobre).

### Tu propia línea base, no una media poblacional

- **Rango normal de 60 días (SWC)**: media ± 0,5 DE de tu propio ln(rMSSD).
- **Línea base móvil de 7 días** comparada con ese rango.
- Necesita 4 o más días válidos para salir de la fase CALIBRANDO.
- La FC en reposo elevada, las tendencias a la baja de 7 días y la ΔFC
  ortostática influyen en la recomendación.

| Resultado | Texto en el reloj | Significado |
|---|---|---|
| Verde | PROCEED | Entrena según lo planificado |
| Ámbar | REDUCE | Opta por baja intensidad |
| Rojo | REST | Prioriza descanso y recuperación |

### Check-in de 1 minuto

Tras cada test, valora sueño, fatiga, agujetas, estrés y disposición física
(1–5) y añade **8 etiquetas de estilo de vida**: Alcohol, Viaje,
Enfermo / Malestar, Sesión dura ayer, Cena tardía, Cafeína tardía,
Lesión / Dolor, Ciclo menstrual. Las etiquetas de enfermedad y lesión hacen
la recomendación más prudente.

### Tus datos, tus archivos

- **Actividad FIT** guardada en Garmin Connect (se puede desactivar), con
  **hasta 13 campos personalizados (0–12)**: rMSSD, ln(rMSSD), puntuación HRV, FC
  en reposo, SDNN, pNN50, artefactos, preparación, flujo RR latido a latido
  y, en el test ortostático, rMSSD de pie, FC de pie, FC máxima y ΔFC.
- **Sincronización directa con Intervals.icu (Wellness)** desde el reloj:
  HRV (rMSSD), SDNN, FC en reposo, readiness, sueño, fatiga, agujetas, estrés
  y un comentario con tus etiquetas. Usa tu propia API key. Los días sin
  sincronizar se envían por lotes desde el menú.
- Sin cuenta, sin analítica, sin anuncios, sin servidor del desarrollador.
- Glance con tu último estado. Historial y tendencias en el reloj.

### Relojes compatibles

Muchos relojes Garmin con Connect IQ 3.2.0 o superior, entre ellos Forerunner
(70, 165, 170, 245, 255, 265, 570, 745, 945, 955, 965, 970), fēnix 6 / 7 / 8
/ 9 / E, Epix 2, Enduro, MARQ, Descent, D2, Approach, Venu, Vivoactive 5 / 6
e Instinct AMOLED. Incluye iconos de alta resolución para pantallas AMOLED.
Consulta la lista de dispositivos de esta página para tu modelo exacto.

### Aviso legal

TrueHRV es una herramienta de bienestar y entrenamiento. **No es un producto
sanitario**, y no diagnostica, trata ni previene ninguna enfermedad. No la
uses para tomar decisiones médicas. Si te encuentras mal, notas dolor
torácico, mareo o desmayo al ponerte de pie, o un ritmo cardiaco anormal,
detén la prueba y consulta a un profesional sanitario. Levántate con cuidado
si eres propenso a los mareos.

TrueHRV es una app independiente. No está afiliada, respaldada ni
patrocinada por Garmin, Polar, Wahoo, COROS ni Intervals.icu. Todos los
nombres de productos y empresas son marcas de sus respectivos propietarios y
se usan solo para indicar compatibilidad.

---

## Novedades de la v1.0.1

- Las actividades se guardan como FIT de deporte genérico (SPORT_GENERIC),
  con mayor compatibilidad en Garmin Connect.
- La duración de la medición coincide exactamente con tu ajuste.
- Sincronización por lotes con Intervals.icu: envía todos los días
  pendientes de una vez desde el menú.
- Iconos de alta resolución para relojes AMOLED.
- Filtrado de artefactos y manejo del sensor más robustos, incluida la
  recuperación tras cambios sostenidos de frecuencia cardiaca y huecos de
  radio.

## Palabras clave

HRV, rMSSD, variabilidad de la frecuencia cardiaca, recuperación, test
ortostático, HRV matutina, banda pectoral, Polar H10, ANT+, Bluetooth,
Intervals.icu, carga de entrenamiento, línea base

## Soporte

Contacto: jonurnieta@gmail.com
Política de privacidad: https://jramosg.github.io/true-hrv/es/privacy/ (también en `PRIVACY.md`)
