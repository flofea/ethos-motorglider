# Unreleased

In development, no release yet.

- **Motorglider Flight**: vario, altitude with barogram, speed, distance, battery, motor time, flight phase
- **Motorglider History**: every flight, with totals and best values
- Propulsion: none, motor or retractable engine; each with or without GPS
- German and English packages
- Flight logs are stored in `LOGS:/motorsegler/`; logs from older versions are copied there automatically

Since 0.1.0:

- Flights are no longer lost when the radio is switched off right after landing
- The demo never shows a made-up "locked" state, with a source selected it shows the real one
- The logbook stores the year (`YYYY-MM-DD`)

Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***
