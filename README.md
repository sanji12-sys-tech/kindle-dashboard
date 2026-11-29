# kindle-dashboard

An always-on living-room dashboard for a jailbroken Kindle Paperwhite 5. It shows West Ryde weather and the next direct trains from West Ryde to Town Hall and Wynyard.

GitHub Actions renders a 1236x1648 grayscale PNG and publishes it to GitHub Pages: every 5 minutes from 6:00 to 22:55, and every 3 minutes from 7:00 to 8:30. On the Kindle, [kindle-dash](https://github.com/pascalw/kindle-dash) downloads the image 2 minutes after each publish and shows it.

Between downloads, the Kindle wakes every minute (6:00-22:59) without Wi-Fi to redraw the current time (top right) and "in X min" next to each train.

## Data
- **Weather:** [Open-Meteo](https://open-meteo.com/). No key needed.
- **Trains:** the Transport for NSW Trip Planner API (`/v1/tp/trip`). It asks for train trips only. Direct trains show their arrival time; during trackwork, trips that need a change show "change at X". The key is read from the `TFNSW_API_KEY` env var and is **never committed**.

## Run locally
```sh
npm install
cp .env.example .env    # then put your TfNSW key in .env (optional)
npm run preview         # writes out/dashboard.png and opens it
```
Without a key, the train section shows sample data, labelled as such.

## Deploy
1. Repo **Settings → Secrets and variables → Actions**: add the `TFNSW_API_KEY` secret.
2. Repo **Settings → Pages**: set the source to **GitHub Actions**.
3. The image is published at `https://<user>.github.io/kindle-dashboard/dashboard.png`, with `departures.txt` (train times and countdown positions) and `clock.txt` (clock position) for the Kindle.

**Schedule:** GitHub's cron is too unreliable for this (a `*/15` schedule ran about hourly), so `day.yml` starts once before 6am and publishes on a fixed timetable: one matrix job per slot, run in order, each waiting for its time. `build.yml` only publishes on push or by hand. Test the timetable with `gh workflow run day.yml -f slots=3 -f every=150`.

`keepalive.yml` stops GitHub from turning off the daily schedule after 60 days without commits.

## Customise
Location, stations and screen size are set in `src/config.js`.

Font: Atkinson Hyperlegible (SIL Open Font License, see `fonts/OFL.txt`).

## Kindle side (`kindle/`)
Based on kindle-dash v1.0.0-beta.4, with fixes for the Paperwhite 5 on FW 5.19:
- The wake timer uses `/sys/class/rtc/rtc0/wakealarm`; the PW5 has no `mxc_rtc.0`.
- The reader UI is stopped with `initctl stop framework` / `lab126_gui`; there's no `/etc/init.d/framework`.
- If suspend is refused or cut short, it waits out the rest instead of refreshing in a tight loop.
- `local/fetch-dashboard.sh` tries `xh` first, falls back to `curl`, and only replaces the image with a valid PNG.
- `local/after-refresh.sh` prints the battery level in the top-right corner with FBInk.
- `local/tick.sh` (`clock.sh` + `countdown.sh`) redraws the clock and train countdown. It runs after each download and on each `TICK_SCHEDULE` wake. It wipes exactly each box (`fbink -k`), draws without a background, then refreshes once.
- `wait-for-wifi.sh`: after a deep sleep, Wi-Fi stays on but doesn't rejoin the network (the reader UI that normally asks is stopped). Only switching the radio off and on reconnects it, so it does that after 8 s.
- If a suspend is refused right after waking, it retries a few times.
- A full-size `sleeping.png` for overnight (`node src/make-sleeping.js`).
- Working files (image, log) live in RAM (`/tmp/kindle-dash`), not the Kindle's storage.
- A short press of the power button (`/dev/input/event0`) stops the dashboard and restarts the reader UI.

Install or update over SSH: `bash kindle/install.sh` (the SSH host defaults to `kindle`).
Start: KUAL → Kindle Dashboard → Start dashboard. Exit: press the power button once (briefly). The dashboard closes and the normal Kindle screen returns. **Never force-restart** (holding power for 10+ s) while it runs: an interrupted storage write can trigger "Critical device error E3".
The schedules live in `kindle/dashboard/local/env.sh`: `REFRESH_SCHEDULE` (downloads) and `TICK_SCHEDULE` (minute redraws; leave empty to save battery).
