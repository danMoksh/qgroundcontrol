# QGroundControl: Flight Health Strip & Degradation Alerts

A real-time **Flight Health Strip** and **Degradation Alert Banner** for QGroundControl's **Fly View**, built with a C++ `QML_ELEMENT` backend wired to QGC's `Vehicle` / `Fact` system and tested against **ArduPilot SITL (`ArduCopter V4.8.0-dev`)** on Linux.

> **Demo Video (SITL Faults & Non-Duplicate Alerts):** [Watch on YouTube](https://youtu.be/XIX-Wyr4mpA)
>
> [![Flight Health Strip Demo Video](https://img.youtube.com/vi/XIX-Wyr4mpA/maxresdefault.jpg)](https://youtu.be/XIX-Wyr4mpA)

## Architecture

```mermaid
flowchart LR
    SITL["ArduCopter SITL (UDP 14550)"] --> MVM["MultiVehicleManager (activeVehicleChanged)"]
    MVM --> FHC["FlightHealthController (C++ QML_ELEMENT)"]
    BAT["batteries()[0] percentRemaining"] --> FHC
    GPS["gpsFactGroup() count"] --> FHC
    LNK["vehicleLinkManager() communicationLost"] --> FHC
    FHC -->|"Q_PROPERTY + Q_ENUM(HealthState)"| STRIP["FlightHealthStrip.qml"]
    FHC -->|"alertTriggered() on newState > oldState"| BANNER["FlightHealthAlertBanner.qml"]
```

- **Backend ([`FlightHealthController`](src/FlyView/FlightHealthController.h) / [`.cc`](src/FlyView/FlightHealthController.cc)):** A `QObject` exposed to QML via `QML_ELEMENT` with `Q_ENUM(HealthState)` (`OK = 0`, `Warning = 1`, `Critical = 2`). It follows `MultiVehicleManager::activeVehicleChanged`, cleans up old signal connections on vehicle switch/disconnect, and subscribes to battery `percentRemaining`, GPS satellite `count`, and link `communicationLost`. Alerts emit only on strict degradation (`newState > lastState`), suppressing duplicate alerts and recovery noise.
- **Frontend ([`FlightHealthStrip.qml`](src/FlyView/FlightHealthStrip.qml), [`FlightHealthAlertBanner.qml`](src/FlyView/FlightHealthAlertBanner.qml)):** `FlightHealthStrip` is docked inside [`FlyViewBottomRightRowLayout.qml`](src/FlyView/FlyViewBottomRightRowLayout.qml) directly above the telemetry values bar and beside the compass/instrument panel so the pilot can scan all flight data in one place. `FlightHealthAlertBanner` sits top-center in [`FlyViewWidgetLayer.qml`](src/FlyView/FlyViewWidgetLayer.qml) as a compact avionics toast with a 10 s auto-hide timer and flat `×` dismiss button.

## Health Thresholds

| Metric | Source (`Vehicle` / `Fact`) | `OK` (`0`, Green) | `Warning` (`1`, Amber) | `Critical` (`2`, Red) |
| --- | --- | --- | --- | --- |
| **Battery** | `batteries()->get(0)->percentRemaining()` | `> 30%` (or unavailable `NaN` / `< 0`) | `15% - 30%` | `< 15%` |
| **GPS Satellites** | `gpsFactGroup()->count()` | `>= 8` (or `< 0` pre-init) | `5 - 7` | `< 5` |
| **Telemetry Link** | `vehicleLinkManager()->communicationLost()` | Connected (`false`) | N/A | Lost (`true`) |

## Challenges & Fixes

- **QGC v5 Battery Model & Startup Guards:** Modern QGC exposes batteries through `Vehicle::batteries()` (`QmlObjectListModel`) rather than a single static `FactGroup`, and `percentRemaining()` can report `NaN` or `-1` before the first `BATTERY_STATUS` packet arrives. Subscribed dynamically to `rowsInserted` / `rowsRemoved` and treated invalid initial values as unavailable (`OK`) to prevent false startup Critical alerts.
- **HUD Placement & Layout Cohesion:** Anchoring the strip across QML parent hierarchies initially caused overlap with left-side map controls. Embedding `FlightHealthStrip` directly inside `FlyViewBottomRightRowLayout` locked it cleanly above `TelemetryValuesBar` beside the compass, while keeping it visible during `communicationLost` (`_activeVehicle !== null`).
- **Fade-Out State Integrity & Timer Reset:** Clearing alert severity during `dismissAlert()` caused Critical toasts to flash amber mid-fade. Preserved `_alertMessage` and `_alertSeverity` while clearing `_alertActive`, and hooked `alertTriggered()` to restart the 10 s auto-hide timer on consecutive alerts.
- **ArduCopter 4.8-dev SITL Fault Simulation:** Changing `SIM_BATT_VOLTAGE` while disarmed leaves `percentRemaining` at `100%` (computed from `mAh` consumed vs `BATT_CAPACITY`), and legacy parameter names (`ARMING_CHECK`, `SIM_GPS_DISABLE`) changed in newer ArduPilot. Verified battery drain via `BATT_CAPACITY 50` + `arm throttle force` + `rc 3 1600`, and GPS faults via `SIM_GPS1_NUMSATS` / `SIM_GPS1_ENABLE`.

## Build & SITL Verification (Linux)

### Build QGroundControl (CMake + Ninja + Qt 6)

```bash
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$PWD/.qt/6.12.0/gcc_64"
cmake --build build --parallel "$(nproc)"
./build/Release/QGroundControl
```

### ArduPilot SITL Fault Injection (`ArduCopter V4.8.0-dev`)

Launch SITL in a separate terminal (QGC auto-connects on UDP `14550`):

```bash
sim_vehicle.py -v ArduCopter --console --out=udp:127.0.0.1:14550
```

| Scenario | Command(s) | Expected Strip & Toast Behavior |
| --- | --- | --- |
| **Low Battery (`OK -> Warn -> Crit`)** | `param set SIM_BATT_VOLTAGE 12.6`<br>`param set BATT_CAPACITY 50`<br>`arm throttle force`<br>`rc 3 1600` | Drains smoothly: `WARN` toast once at `<= 30%`, silent across `29%..15%`, `CRIT` toast once at `< 15%`. |
| **Battery Recovery** | `rc 3 1000` -> `disarm` -> `param set BATT_CAPACITY 3300` | Returns to `OK` green silently (no alert). |
| **GPS Loss (`OK -> Warn -> Same -> Crit`)** | `param set SIM_GPS1_NUMSATS 6`<br>`param set SIM_GPS1_NUMSATS 5`<br>`param set SIM_GPS1_ENABLE 0` | `WARN` toast at `6` sats; silent at `5` sats (same band); `CRIT` toast at `0` sats. |
| **GPS Recovery** | `param set SIM_GPS1_ENABLE 1`<br>`param set SIM_GPS1_NUMSATS 10` | Returns to `OK` green silently (no alert). |
| **Link Loss (`OK -> Crit -> Recover`)** | `Ctrl+Z` in SITL terminal (wait ~5 s), then `fg` | Strip remains visible; `LINK` turns `LOST` (red) + `CRIT` toast once; `fg` restores `OK` silently. |

---

*Forked from [mavlink/qgroundcontrol](https://github.com/mavlink/qgroundcontrol).*
