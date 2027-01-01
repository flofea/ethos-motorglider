# Unreleased

In development, no release yet.

- **Motorglider Flight**: vario, altitude with barogram, speed, distance, battery, motor time, flight phase
- **Motorglider History**: every flight, with totals and best values
- Propulsion: none, motor or retractable engine; each with or without GPS
- German and English packages
- Flight logs are stored in `LOGS:/motorsegler/`; logs from older versions are copied there automatically

Since 0.1.0:

- New flight screen layout: every value has a fixed place on all models, maximum values are shown next to the live value
- Flight time, clock, cell voltage and receiver voltage are always visible; without GPS the altitude is larger
- The altitude gain is no longer shown
- Flights are no longer lost when the radio is switched off right after landing
- The demo never shows a made-up "locked" state, with a source selected it shows the real one
- The logbook stores the year (`YYYY-MM-DD`)
- Long logbooks need about a third of the memory (600 flights: 250 KB instead of 720 KB), the list shows the latest 1000 flights
- The widget stops itself after 5 internal errors and says so on the screen
- Invalid sensor values (NaN, infinite) are shown as `--`

Tested in the X20RS simulator (Ethos 26.2.1), not yet on a real radio.

***
