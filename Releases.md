# 27.1.0-dev8

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- Settings sorted into groups that open and close: readings, warnings, motor & battery, gyro & tow release, display, demo. Propulsion and GPS always stay visible.
- Yellow and red limits now share one line.
- The version number is shown at the bottom of the settings page.

Your settings are kept. Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***

# 27.1.0-dev7

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- Same layout in every field: name at the top left, current value large at the bottom left, maximum (↑) or minimum (↓) of the flight small at the top right.
- New: largest distance, lowest cell voltage and lowest receiver voltage of the flight.
- New flight summary after landing, with best values and records from the flight log.
- New LiPo field for sensors with single cells (FLVSS, MLVSS): up to 6 cells, total voltage and the lowest cell of the flight. It replaces the cell and receiver fields when a LiPo sensor is selected.

Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***

# 27.1.0-dev6

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- The time of day now sits in a capsule with a small clock instead of the label, with larger digits. Same place as before.

Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***

# 27.1.0-dev5

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- New symbol for the retractable engine: a ring above the glider, in the line style of the tow release. Orange with an arrow = moving, green = ready, circling arcs = running.
- The red warning tile (impeller running, not fully out) now always shows the impeller.

Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***

# 27.1.0-dev4

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- New warning lights in the altitude field: gyro on, motor armed, impeller, battery, cell, receiver and telemetry lost. They replace the "motor armed" band.
- The rest of the screen loses its color while a warning is new, so that the warning stands out.
- Tow release: shows whether it is open or closed.
- New settings: gyro source, tow release source, limits for cell and receiver voltage (0 = off).

Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***

# 27.1.0-dev3

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- Updated GitHub release workflow with repeatable publishing and ZIP asset verification.

***


# 27.1.0-dev2

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- Removed the repository's MIT license file; no explicit open-source license is currently provided.
- No new flight functionality introduced in this snapshot.

***

# 27.1.0-dev1

Development snapshot of **XMotorGlider** — Your Motor Glider Flight Assistant.

- **XMotorGlider Flight**: vario, altitude with barogram, speed, distance, battery, motor time and flight phase.
- **XMotorGlider History**: saved flights, totals and best values.
- Propulsion: none, motor or retractable engine; each with or without GPS.
- English and German packages.
- Flight logs are stored in `LOGS:/xmotorglider/`.

This is a development snapshot, not a stable release. Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***

# 27.1.0

Initial version line for XMotorGlider.

***
