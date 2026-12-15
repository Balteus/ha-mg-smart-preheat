# MG Smart Preheat for Home Assistant

A self-contained **Home Assistant Package** and **Sections Dashboard** for intelligent, weather-aware preheating and defrosting of MG electric vehicles via the [`mg_saic`](https://github.com/SAIC-iSmart-API/saic-python-client-ng) / SAIC iSmart Home Assistant integration.

Designed to work out of the box with **only a single placeholder (`YOUR_MG_PREFIX`)**—all local weather sensors and mobile notifications are configured directly in the Home Assistant UI without editing YAML.

> [!TIP]
> **Central Installation (Recommended):** You can install and automatically keep **MG Smart Preheat**, **[MG Smart Charging](https://github.com/Balteus/ha-mg-smart-charging)**, and the combined **MG Cockpit** dashboard up to date from one place using the **[HA MG Smart Suite](https://github.com/Balteus/ha-mg-smart-suite)** Home Assistant Add-on.

## Related Projects

* **[HA MG Smart Suite](https://github.com/Balteus/ha-mg-smart-suite)** *(Recommended)* – Central Home Assistant OS / Supervised Add-on for one-click installation, configuration, and automatic updates of **MG Smart Preheat**, **MG Smart Charging**, and the combined 5-tab **MG Cockpit** dashboard.
* **[HA MG Smart Charging](https://github.com/Balteus/ha-mg-smart-charging)** – Configurable charge limit (20%–100%), automatic SoC cutoff, AC charging power learning, and daily/monthly consumption analytics (automatically syncs weather/notification settings and separates battery- vs. grid-sourced preheat energy when used together).

---

## Key Features

* **Connection Resilience & Safety Checks**
  * Automatically reloads the `mg_saic` integration if vehicle entities are `unavailable` or `unknown`, then triggers a fresh vehicle data update before starting.
  * Aborts safely if the vehicle is **unlocked**, HV battery **SoC is below 20%**, or **12V battery voltage is below 11.8 V**.
* **Flexible Weather Sources & Live Comparison**
  * Uses optional local outdoor temperature & humidity sensors (e.g., Shelly H&T, Zigbee, Netatmo) alongside your Home Assistant weather entity (`weather.forecast_home` by default) and vehicle sensor.
  * Separate **Temperature Source** and **Humidity Source** rules (`Custom first`, `Weather first`, `Coldest/Highest`, `Average`) plus a **Live Sensor Comparison** table (with `Δ` drift warning) at the bottom of the dashboard.
* **Thermal Comfort Frost Counter, Radiation Cooling & 12h Forecast**
  * Computes physical Dew Point & Frost Point plus clear-sky/calm-wind radiation cooling (`-2.0 °C` windshield drop), classified into 4 levels (`No risk`, `Low`, `Medium`, `High`).
  * Weighted Frost Counter (`0–9 h`, 5-minute steps) loads faster under severe frost (`+1.5 h/h`), holds during brief gaps/borderline `0…+1.5 °C` pauses, and thaws cleanly above `+1.5 °C` — plus optional 12h hourly forecast (`weather.get_forecasts`) and a combined 12h **Outdoor Weather & Frost** ApexCharts graph.
  * For heavy frost, runs front/rear defrost first, then starts cabin heating at 27 °C.
* **Dynamic Departure Timer & Safe Time Adjustments**
  * Calculates heating lead time dynamically: starts **10 minutes** (1 cycle) or **22 minutes** (2 cycles: 20 minutes heating plus a 2-minute buffer) before your planned departure.
  * Dashboard quick buttons (`-10 min`, `-1`, `+1`, `+10 min`, `Now`) adjust departure time; `Now` uses the current cycle lead time. Decreases are bounded so the calculated heating start cannot move earlier than the current time. A 10-second settle period after a timer or departure-time change prevents premature starts.
* **Cabin-Temperature-Based Heating & Adaptive Comfort Temperature**
  * A single-cycle preheat uses 30 °C when the interior is at or below 5 °C, 27 °C when it is above 5 °C and up to 15 °C, and 24 °C above 15 °C. If the interior sensor is unavailable, it uses 27 °C. Targets are capped at the number entity's supported maximum.
  * With two cycles, front defrost runs first; the second cycle uses normal cabin heating at 27 °C. The vehicle's last saved airflow direction is used because the integration does not expose vent-direction controls.
  * The target resets to a calculated driving comfort temperature once finished—or immediately when the car is unlocked.
  * Comfort temperature adapts automatically based on the outdoor temperature difference since your last trip.
* **Summer / Year-Round Climate Mode**
  * When **Cycle Mode** is set to `Summer`—or in `Automatic` mode once `cold_temp` reaches the configurable **Summer Mode Above Outdoor Temp** threshold (default `15 °C`)—the script starts HVAC without overriding the vehicle's saved target temperature or enabling defrost, letting the car heat or cool automatically to its own target.
* **Reliable Stop Script & Grouped Push Notifications**
  * Cancels active timers, halts running preheat scripts, and shuts down HVAC plus front/rear defrost sequentially with fallback handling.
  * Optional mobile push notifications update a single grouped notification (`tag: mg_smart_preheat`) from start through active heating/defrost cycles to departure readiness.
* **Preheat Energy Tracking & Consumption History**
  * Tracks HV battery and grid energy used per preheat run (and separately for Cycle 1 and Cycle 2) using `sensor.<prefix>_battery_energy`, charging state, and learned heating duration—distinguishing battery-sourced (`Akku`), grid-sourced (`Stromnetz` when plugged in), and mixed runs.
  * Learns your vehicle's heating rate (`kWh/min`) from stationary, unplugged battery runs and falls back to an estimated consumption when plugged in or when driving starts mid-preheat.
  * Stores a rolling history in `sensor.mg_preheat_energy_history` and displays last/total/battery/grid energy, a 7-day energy vs. outdoor temperature graph, and a detailed run history table on the dashboard.

---

## Screenshots

<p align="center">
  <img src="docs/dashboard1_main.png" alt="MG Preheat Dashboard Main" width="800" valign="top">
  <img src="docs/dashboard2_status.png" alt="Status Card" width="420" valign="top">
  <img src="docs/dashboard3_graph.png" alt="Graph" width="420" valign="top">
  <img src="docs/dashboard5_config_cyclemode.png" alt="Cycle Mode Configuration" width="420" valign="top">
  <img src="docs/dashboard4_config.png" alt="Configuration" width="420" valign="top">
</p>

---

## Frost & Preheating Logic

The package evaluates frost conditions continuously using `sensor.mg_preheat_outdoor_temp` and `sensor.mg_preheat_outdoor_humidity`. When starting, it uses `cold_temp = min(car_temp, local_temp)` so neither a warm garage/sun-exposed sensor nor a stale car reading underestimates the cold.

### Frost Risk Detection (`sensor.mg_preheat_frost_level` & `binary_sensor.mg_preheat_frost_risk`)
* `binary_sensor.mg_preheat_frost_risk` turns `on` whenever `sensor.mg_preheat_frost_level` reaches **`Medium`** or **`High`** (using Dew Point, Frost Point, and clear-sky radiation cooling on the windshield).
* `sensor.mg_preheat_frost_duration` is a weighted **0–9 h Frost Counter** (replacing fixed 9h `history_stats`) that charges at `+0.5` / `+1.0` / `+1.5 h/h`, pauses between `0…+1.5 °C` (or brief sensor gaps), and thaws above `+1.5 °C`.

### Preheating Modes

| Mode | Trigger Condition | Lead Time | Actions |
| :--- | :--- | :--- | :--- |
| **🌤️ Gentle Heat 1 & 2** *(1 Cycle)* | `cold_temp >= Gentle Heat` threshold (e.g. `≥ 5 °C → 26 °C`, `≥ 10 °C → 23 °C`; highest matching wins) | **10 min** | Moderate cabin heating to the configured Gentle target temp; no defrost switches unless Defrost Mode triggers |
| **🔥 Boost** *(1 Cycle)* | Below both Gentle Heat thresholds, and heavy-frost / 1-cycle defrost thresholds not met | **10 min** | Maximum cabin heating (`30 °C` if interior `≤ 5 °C`, `27 °C` `≤ 15 °C`, `24 °C` `> 15 °C`; fallback `27 °C`) **without** Front/Rear defrost switches |
| **❄️ 1-Cycle Defrost** *(1 Cycle)* | `Defrost Mode = Always on` **OR** (`Custom thresholds` AND (`cold_temp < Temp Threshold` OR (`cold_temp < Frost-Assist` AND `frost > Frost Duration`))) | **10 min** | Cabin heating (Gentle or Boost target) + at most **1** defrost switch (`Front` prioritized; `Rear` only if `Front` is off) due to the SAIC 3-command limit |
| **❄️ Heavy Frost** *(2 Cycles)* | `cold_temp <= -2.0 °C` **OR** (`cold_temp <= 0.5 °C` AND `frost_duration >= 4.0 h` AND `humidity >= 85 %`) | **20 min heating** *(22 min lead including buffer)* | Cycle 1: Front & Rear defrost (if enabled, no target temp command); Cycle 2: cabin heating at `27 °C` |
| **☀️ Summer Mode** *(1 Cycle)* | `Cycle Mode = Summer` **OR** (`Automatic` AND `cold_temp >= 15.0 °C` configurable) | **10 min** | Turn on HVAC using the vehicle's own saved target temperature (no target override, no defrost, no post-run reset) |

The integration's front-defrost command uses its own fixed defrost setting and ignores the numeric target. Changing the number entity itself sends no remote command; the following HVAC action sends the command using the selected target. A normal heating start does not let Home Assistant choose the air outlets, so configure the desired windscreen/footwell distribution in the vehicle.

### Thermal Comfort Physics, Weighted Frost Counter & 12h Forecast
- **Dew Point & Frost Point (`sensor.mg_preheat_dew_point`, `sensor.mg_preheat_frost_point`):** Calculated natively from active outdoor temperature and humidity (Magnus formula, no extra HACS component required).
- **Radiation Frost Cooling:** Evaluates `cloud_coverage` / `clear-night` and `wind_speed` from the weather entity (`-2.0 °C` windshield drop on clear calm nights; `-1.0 °C` when clear/breezy) so clear-sky frost at `+2 °C … +4 °C` is detected accurately.
- **4-Level Frost Risk (`sensor.mg_preheat_frost_level` & Weighted Counter `sensor.mg_preheat_frost_duration`, `0–9 h`):**
  - **High (`+1.5 h/h`)**: Active sub-zero icing or freezing precipitation — builds rapidly toward heavy-frost 2-cycle threshold.
  - **Medium (`+1.0 h/h`)**: Damp near-freezing air or clear-night radiation frost — triggers 1-cycle defrost after `0.75 h` and 2-cycle Block B after `4.0 h`.
  - **Low (`+0.5 h/h`)**: Cool borderline moisture — pre-loads slowly.
  - **Pause / Thaw (`No risk`)**: Holds accumulated frost between `0 … +1.5 °C` (or brief sensor dropouts/reloads so short interruptions never erase existing ice!), thaws at `-0.5 h/h` (`+1.5 … +3.5 °C`) and `-2.0 h/h` (`> +3.5 °C`).
- **12h Hourly Forecast (`sensor.mg_preheat_frost_forecast_12h`):** Uses `weather.get_forecasts` (`type: hourly`) every 30 minutes to preview upcoming overnight frost hours and minimum temperature *(informational only; actual morning preheat decisions use real sensors + the weighted counter)*.

### Mobile Swipe Protection & Multi-Day Undo / Defaults
- **`input_boolean.mg_preheat_edit_mode`:** Off on startup so parameters render as a compact read-only summary (preventing accidental slider drags when scrolling); toggle on to edit sliders, Undo, and Factory Defaults.
- **`sensor.mg_preheat_settings_history`:** Snapshots every parameter edit (5 s debounce, up to 10 timestamped changes + 14 calendar-day snapshots) without resetting custom values on restart. Use **Undo Last**, **Restore Snapshot / Day**, or **Factory Defaults** directly under the thresholds card.

### Adaptive Driving Temperature
15 seconds after the vehicle powers off, the current outdoor temperature is saved in `input_number.mg_preheat_last_trip_temp`. During the next preheat, the post-preheat target temperature is calculated as:

```text
comfort_temp = clamp(round_to_0.5(last_temp + (last_trip_temp - car_temp) * 0.3), 20.0, 25.5)
```

*(If `last_temp` was still stuck at a heating target ≥ 26 °C, it defaults to `22.5 °C` as the baseline.)*

---

## Prerequisites

* **Home Assistant** (2024.10+ recommended for Sections dashboard & modern action syntax)
* **MG SAIC Integration (`mg_saic`)** installed and configured (typically via HACS)
* **[`apexcharts-card`](https://github.com/RomRider/apexcharts-card)** (via HACS) for the combined dual-Y-axis Energy vs. Outdoor Temp and Outdoor Weather charts
* A working weather integration (Home Assistant's built-in `weather.forecast_home` works automatically) and/or local outdoor temperature & humidity sensors

---

## Installation

### Option 1: Central Installation via HA MG Smart Suite (Recommended)

If you run **Home Assistant OS** or **Home Assistant Supervised**, the easiest way to install and automatically update **MG Smart Preheat** (optionally alongside **[MG Smart Charging](https://github.com/Balteus/ha-mg-smart-charging)** and the combined **MG Cockpit** dashboard) is centrally via the **[HA MG Smart Suite](https://github.com/Balteus/ha-mg-smart-suite)** Add-on:

1. Open **[HA MG Smart Suite](https://github.com/Balteus/ha-mg-smart-suite)** and add the Add-on repository to Home Assistant.
2. Install **MG Smart Suite**, choose your language (`en` / `de`) and desired modules (`enable_charging`, `enable_preheat`, `enable_cockpit`), and start the add-on.
3. Enable **Auto update** so future updates to all selected modules are applied automatically.

---

### Option 2: Standalone / Manual Installation (Container, Core, or Custom Setup)

#### 1. Find Your MG Entity Prefix
In Home Assistant, go to **Developer Tools → States** and search for `_air_conditioning`.  
Example: If your entity is `switch.mg_mg4_ev_urban_air_conditioning`, your prefix is:

```text
mg_mg4_ev_urban
```

#### 2. Enable Home Assistant Packages
Add the `packages` line under `homeassistant:` in your `/config/configuration.yaml` (if `homeassistant:` already exists, add `packages:` inside the existing block):

```yaml
homeassistant:
  packages: !include_dir_named packages
```

Create the folder `/config/packages/` if it does not exist yet.

#### 3. Install the Package
1. Download `packages/mg_smart_preheat.yaml` from this repository.
2. Replace every occurrence of **`YOUR_MG_PREFIX`** with your actual prefix (e.g. `mg_mg4_ev_urban`).
3. Copy the file to `/config/packages/mg_smart_preheat.yaml`.
4. Go to **Developer Tools → YAML → Check Configuration** and **Restart Home Assistant**.

#### 4. Add the Dashboard
1. Download `dashboards/mg_smart_preheat_dashboard.yaml` and replace every occurrence of **`YOUR_MG_PREFIX`** with your prefix.
2. In Home Assistant, go to **Settings → Dashboards → Add Dashboard → New dashboard from scratch** (e.g. *MG Smart Preheat*).
3. Open the new dashboard, click the **Edit (pencil) icon → `⋮` → Raw configuration editor**.
4. Replace the default contents with your updated dashboard YAML and click **Save**.

---

## Configuration (UI Only – Optional)

Scroll to the **⚙️ Sensors & Notification (Optional)** card at the very bottom of the dashboard (with a live sensor comparison table directly above the inputs). All fields persist across restarts:

| Helper Entity | Description | Example / Default |
| :--- | :--- | :--- |
| `input_select.mg_preheat_temp_source` | Temperature source rule *(Custom first / Weather first / Coldest Min / Average)* | `Custom first (Fallback Weather)` *(2-way synced with `ha-mg-smart-charging`)* |
| `input_select.mg_preheat_humidity_source` | Humidity source rule *(Custom first / Weather first / Highest Max / Average)* | `Custom first (Fallback Weather)` |
| `input_text.mg_preheat_temp_sensor` | Custom outdoor temperature sensor | `sensor.outdoor_temp` *(empty = fallback)* |
| `input_text.mg_preheat_humidity_sensor` | Custom outdoor humidity sensor | `sensor.outdoor_humidity` *(empty = fallback)* |
| `input_text.mg_preheat_weather_entity` | Weather entity used as fallback | `weather.forecast_home` *(default if empty)* |
| `input_text.mg_preheat_notify_service` | Notification action for status & error alerts | `notify.mobile_app_my_phone` *(empty = disabled)* |

> **Tip:** Both sensors remain visible in the **Live Sensor Comparison** table even if you switch `Humidity Source` to `Weather first` (useful when a shaded humidity sensor sticks near 99–100%). When `ha-mg-smart-charging` is also installed, `temp_sensor`, `temp_source`, `weather_entity`, and `notify_service` automatically sync two-way between both modules.

---

## Automated Updates via Git & Samba (Optional)

If you want to pull future updates without manually replacing `YOUR_MG_PREFIX` every time—and without causing Git merge conflicts—keep the source files untouched and store your personal prefix in an ignored local `deploy.env` file.

### Prerequisites
* **Git** installed on your workstation
* **Home Assistant Samba share** add-on/app enabled (so `\\homeassistant\config` or a mounted network path is reachable), or leave the target path empty to generate ready-to-copy files in `./build`

### One-Time Setup

1. Clone the repository and create your local config file from the template:
   ```powershell
   git clone [https://github.com/Balteus/ha-mg-smart-preheat.git](https://github.com/Balteus/ha-mg-smart-preheat.git)
   cd ha-mg-smart-preheat
   copy deploy.env.example deploy.env
   ```
   *(Linux/macOS: use `cp deploy.env.example deploy.env`)*

2. Open `deploy.env` and set your vehicle prefix, target paths, and optional `LANGUAGE` (`en` or `de`, `deploy.env` is listed in `.gitignore` and stays strictly local). `HA_DASHBOARDS_DIR` is optional:
   ```env
   MG_PREFIX=mg_mg4_ev_urban
   HA_PACKAGES_DIR=\\homeassistant\config\packages
   HA_DASHBOARDS_DIR=\\homeassistant\config\dashboards
   LANGUAGE=en
   ```
   Leave `HA_DASHBOARDS_DIR` empty to copy the personalized dashboard YAML to the clipboard instead.
   All entity IDs remain identical across languages, while UI labels, `input_select` dropdown options, dashboard text, and status/notification messages are localized. To switch languages later, change `LANGUAGE` in `deploy.env` and re-run the deploy script.

   > **Note when switching languages:** Because `input_select` dropdown options are also localized, Home Assistant will show `Unknown` for `input_select` dropdowns (`mg_preheat_cycle_mode`, `mg_preheat_cycle1_defrost_mode`, `mg_preheat_temp_source`, `mg_preheat_humidity_source`, `mg_preheat_restore_slot`) right after switching `LANGUAGE` on an existing setup. Re-select your preferred option (or reload YAML) so Home Assistant stores the new option text. Cross-language 2-way sync with `ha-mg-smart-charging` (e.g., `en` Charging ↔ `de` Preheat) continues to work automatically.

3. *(Windows only – if your Samba user differs from your Windows login)* Store the Home Assistant Samba credentials once so the script runs unattended:
   ```powershell
   cmdkey /add:homeassistant /user:WORKGROUP\YOUR_SAMBA_USER /pass
   ```

### Updating to the Latest Version

Whenever a new update is released, run two commands—no source files need to be edited:

**Windows (PowerShell):**
```powershell
git pull
.\scripts\deploy.ps1
```
* Writes the personalized `mg_smart_preheat.yaml` directly to your Home Assistant `packages` folder (UTF-8 without BOM).
* If `HA_DASHBOARDS_DIR` is set, writes the personalized Dashboard YAML there (UTF-8 without BOM); otherwise copies it to your clipboard.

**Linux / macOS:**
```bash
git pull
chmod +x scripts/deploy.sh   # needed once
./scripts/deploy.sh
```
* Writes the personalized package to `HA_PACKAGES_DIR` and saves the rendered dashboard to `build/mg_smart_preheat_dashboard.yaml`.

### Apply Changes in Home Assistant
1. Go to **Developer Tools → YAML → Check Configuration** and reload/restart Home Assistant.
2. Only if the dashboard changed: open your dashboard → **Edit → `⋮` → Raw configuration editor**, paste (`Ctrl + V`), and click **Save**.

---

## Repository Structure

```text
ha-mg-smart-preheat/
├── packages/
│   └── mg_smart_preheat.yaml            # Helpers, sensor adapters, frost stats, scripts & automations
├── dashboards/
│   └── mg_smart_preheat_dashboard.yaml  # Ready-to-use Sections dashboard (mobile & desktop)
├── scripts/
│   ├── deploy.ps1                       # Automated Windows deploy script (replaces YOUR_MG_PREFIX & optionally deploys dashboard)
│   └── deploy.sh                        # Automated Linux/macOS deploy script
├── docs/
│   └── dashboard.png                    # Dashboard screenshots for README
├── deploy.env.example                   # Template for local prefix & Home Assistant Samba path
├── LICENSE
└── README.md

```

---

## Troubleshooting

* **Frost Counter shows `0.0 h` right after installation:** Normal behavior. `sensor.mg_preheat_frost_duration` initializes at `0.0 h` on load/reload and updates every 5 minutes (`+0.5 / +1.0 / +1.5 h/h` during frost risk, pausing between `0…+1.5 °C`, thawing above `+1.5 °C`) on a fixed 0–9 h scale.
* **HVAC stays ON after pressing Stop:** SAIC enforces a rate limit (typically 3 consecutive remote HVAC commands within a short window). The stop script detects this and warns you in the status field and push notification.
* **Integration entities not matching:** Verify that your `mg_saic` integration exposes `_air_conditioning`, `_front_defrost`, `_rear_window_defrost`, `_hvac_status`, `_climate`, `_climate_target_temperature`, `_lock`, `_state_of_charge`, `_ancillary_battery_voltage`, `_exterior_temperature`, `_interior_temperature`, `_data_refresh`, `_update_vehicle_data`, and `_last_powered_off` under the same prefix. The dashboard's data-freshness section also uses `_data_freshness`, `_last_update_time`, and `_charging_data_freshness`.

---

## Minimizing Vehicle Wake-Ups (Recommended `mg_saic` Settings)

Frequent cloud polling wakes up the vehicle's telematics and control units repeatedly, which can drain the 12V battery when parked for longer periods. `script.mg_preheat_start` triggers `button.YOUR_MG_PREFIX_update_vehicle_data` before evaluating sensors and starting HVAC, reducing reliance on idle polling; however, the integration or vehicle may still return cached or last-reported values.

The following tested configuration in **Settings → Devices & Services → MG SAIC → Configure** (`townsmcp/mg-saic-ha` v1.5.0+) reduces idle wake-ups to once per day while keeping preheating and charging responsive:

### Core Polling Intervals

| Option | Recommended Value | Purpose |
| :--- | :---: | :--- |
| **Update Interval (in minutes)** | `1440` | Polls a parked vehicle only once every 24 hours |
| **Holiday mode Idle Interval (hours)** | `24` | Keeps idle polling at 24 hours in holiday mode |
| **Data staleness threshold (hours)** | `24` | Matches the 24-hour idle interval |
| **Vehicle Powered On Update Interval (in minutes)** | `60` | Minimizes polling while driving |
| **After Shutdown Update Interval (in minutes)** | `2` | Short check right after power-off to capture final vehicle state |
| **Grace Period Update Interval (in minutes)** | `10` | Settling cadence right after vehicle or charging activity |
| **After Action Delay (in seconds)** | `15` | Waits 15 s after sending a command before confirming status *(works seamlessly with the script's 50 s HVAC wait)* |

### Charging & V2L Intervals

| Option | Recommended Value | Purpose |
| :--- | :---: | :--- |
| **AC Charging Update Interval (in minutes)** | `10` | Balanced SoC updates during AC charging |
| **DC Charging Update Interval (in minutes)** | `5` | Faster updates during DC fast charging |
| **V2X Discharging Update Interval (in minutes)** | `60` | Low-frequency polling during V2L/V2X discharging |
| **V2L Adapter Connected Update Interval (in minutes)** | `60` | Low-frequency polling when V2L adapter is plugged in idle |
| **Quiet charging: charger status (optional)** | *(optional)* | If you own a smart charger entity (e.g., Zappi, Ohme, or an `input_boolean`), link it here so the integration reads SAIC's cached status instead of waking the car repeatedly during charging |

### Post-Action "Long Intervals"

After a command is sent and confirmed via *After Action Delay*, `mg_saic` settles to these per-feature intervals:

| Option | Recommended Value |
| :--- | :---: |
| **Front Defrost / Rear Window Heat Long Interval (in minutes)** | `60` |
| **AC / Heated Seats / Battery Heating Long Interval (in minutes)** | `15` |
| **Lock/Unlock / Charging / Charging Port Lock / Target SOC / Charging Current / Alarm / Sunroof / Tailgate Long Interval (in minutes)** | `5` |

> **How this interacts with Smart Preheat:**
> * `After Action Delay: 15` ensures `binary_sensor.YOUR_MG_PREFIX_hvac_status` turns `on` well within the script's 50-second confirmation window.
> * Setting `Front Defrost` / `Rear Window Heat Long Interval` to `60` min (and `AC Long Interval` to `15` min) prevents unnecessary extra polls while preheating is running; the script simply relies on its built-in cycle timers (11 min for Cycle 1 in 2-cycle mode, 9 min before resetting to `comfort_temp`) to finish cleanly.
> * **Trade-off with `Vehicle Powered On: 60`:** Very short trips may not be detected immediately by Home Assistant until the next poll, so `mg_preheat_last_trip_temp` updates only when `last_powered_off` refreshes (with automatic fallback to the current outdoor temperature).

### Interpreting Vehicle Temperatures and Other Sensor Values

The recommended 24-hour parked polling interval reduces vehicle wake-ups, but it does **not** provide a live temperature history. Interior and exterior temperature entities can continue to show the last value reported by the vehicle while it is parked; a flat line in the dashboard history does not necessarily mean the cabin temperature stayed constant. The dashboard labels the cabin value as the last report and shows the integration's vehicle-data freshness and last successful update.

`sensor.YOUR_MG_PREFIX_data_freshness` reports whether the latest vehicle-data poll was `live`, `cached`, or `failed`, and `sensor.YOUR_MG_PREFIX_last_update_time` shows when the last successful update occurred. These describe the poll, not the physical measurement time of each individual sensor. Charging data has a separate status, `sensor.YOUR_MG_PREFIX_charging_data_freshness` (`live`, `stale`, or `no_data`), because charging telemetry can age independently. Keep the 24-hour interval if minimizing wake-ups is the priority; a more frequent interval may provide more updates, but still cannot guarantee that every parked-vehicle measurement is refreshed.

## Supported MG Models

This package works with any MG electric or plug-in hybrid vehicle connected via the Home Assistant **SAIC iSMART** (`mg_saic`) integration that exposes remote HVAC / climate control entities, including:

- **MG4 Electric / MG4 EV** (Standard, **MG4 Urban / MG4 Urban Premium / MG4 EV Urban**, Comfort, Luxury, Trophy, Extended Range, XPOWER; known in China/Asia as **MG Mulan** / **EH32**)
- **MG5 Electric / MG5 EV** (SW, Comfort, Luxury; known in Southeast Asia as **MG EP** / **MG EP Plus** / **MG ES**, and in China as **Roewe Ei5**)
- **MG ZS EV** (MK1 / MK2, Standard Range, Long Range, Facelift; known in China as **MG EZS**)
- **MG Marvel R Electric** (Comfort, Luxury, Performance; known in China as **Roewe Marvel R**)
- **MGS5 EV** (known in China as **MG ES5**)
- **MG Cyberster**
- **MG IM5 / MG IM6** *(where supported by SAIC iSMART)*
- **MG EHS / MG HS Plug-in Hybrid (PHEV)** *(depending on SAIC iSMART entity support)*

> **Related topics & keywords:** Home Assistant MG EV preheating, MG4 remote climate control / Vorklimatisierung / Standheizung, front & rear defrost / Scheibenheizung, departure timer automation, frost & winter preheat, SAIC iSMART (`mg_saic`).

## License

This project is licensed under the **GNU Affero General Public License v3.0 (AGPLv3)** – see the [LICENSE](LICENSE) file for details.
