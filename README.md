# App Asistencias

App de los empleados (Android / iOS) para checar entrada y salida, consultar su
horario y responder la conformidad de cada periodo. Consume la API
`/api/v1` de `systemar-asistencias` (Laravel + Sanctum).

## Correr en un teléfono contra el backend local

1. Levanta el backend escuchando en la red local:

   ```sh
   php artisan serve --host=0.0.0.0 --port=8000
   ```

2. Averigua la IP de tu PC en la red Wi-Fi (`ipconfig` en Windows), por ejemplo
   `192.168.1.50`. El teléfono debe estar en la misma red.

3. Corre la app indicando la URL de la API:

   ```sh
   flutter run --dart-define=API_URL=http://192.168.1.50:8000/api/v1
   ```

   Sin `API_URL` se usa `http://10.0.2.2:8000/api/v1` (la PC vista desde el
   emulador de Android). `127.0.0.1` no sirve en un teléfono físico, salvo
   con el cable USB (ver abajo).

**Teléfono conectado por USB (PC y teléfono en redes distintas):** redirige el
puerto por el cable y usa `127.0.0.1`. La redirección se pierde al desconectar
el cable, así que repite `adb reverse` cada vez que lo conectes.

```sh
adb reverse tcp:8000 tcp:8000
flutter run --dart-define=API_URL=http://127.0.0.1:8000/api/v1
```

En VS Code, la configuración **"Asistencia (teléfono USB, API local)"** de
`.vscode/launch.json` ya hace los dos pasos.

El tráfico `http` solo está permitido en builds de debug (Android) y en la red
local (iOS). En producción la API debe ir por `https`.

## Qué usa de la API

| Endpoint | En la app |
| --- | --- |
| `POST login`, `POST logout` | Inicio y cierre de sesión. Un token por teléfono (`dispositivo` = id estable guardado en el almacenamiento seguro). |
| `PUT contrasena` | Pantalla obligatoria cuando `debe_cambiar_contrasena` o la API responde 403 `cambio_contrasena`. |
| `GET yo` | Perfil, centro de trabajo y política (foto / ubicación obligatorias). Se guarda para abrir la app sin conexión. |
| `GET avisos`, `POST avisos/{id}/aceptar` | Pantalla de aviso de privacidad y acuerdo; bloquea la app mientras haya pendientes (403 `aceptacion_pendiente`). |
| `POST checadas` | Entrada/salida con GPS, precisión, foto y señal de ubicación simulada. Cada checada lleva `uuid`; sin conexión se guarda en una cola local y se manda en lote al volver la red. |
| `GET checadas`, `GET horario` | Inicio y Mi horario (día/semana/mes): turno, checadas y estado estimado de los días que el sistema aún no calcula. |
| `GET calendario` | Mi horario: festivos, ausencias (con el color de la web), faltas y asistencias oficiales. Mandan sobre el estimado del teléfono. Si falla, el mes se muestra solo con el estimado. |
| `GET acumulado` | Resumen → "Mi acumulado": totales oficiales de la semana, quincena, mes o año, con navegación a periodos anteriores. |
| `GET conformidades`, `POST conformidades/{id}/responder` | Resumen oficial de cada periodo cerrado y la respuesta *conforme* / *no conforme* con motivo. |

`POST dispositivos/checadas` es para checadores físicos; la app no lo usa.

## Lo que todavía no tiene endpoint

- **Solicitudes** (vacaciones, baja por emergencia): las pantallas existen pero
  no envían nada; muestran un aviso de vista previa.
- **Alertas**: se calculan en el teléfono a partir del horario, las checadas,
  la cola y las conformidades. No hay notificaciones push.
- El estado de **hoy** y de los días que el sistema aún no calcula es un
  estimado del teléfono; lo demás viene de `GET calendario`.

## Pruebas

```sh
flutter analyze
flutter test
```

`test/api_contract_test.dart` verifica el formato de las peticiones y
respuestas contra lo que valida el backend.
