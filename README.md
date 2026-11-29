# kindle-dashboard

An always-on living-room dashboard for a jailbroken Kindle Paperwhite 5. It shows West Ryde weather and the next direct trains from West Ryde to Town Hall and Wynyard.

GitHub Actions renders a 1236x1648 grayscale PNG every 15 minutes and publishes it to GitHub Pages. On the Kindle, [kindle-dash](https://github.com/pascalw/kindle-dash) downloads the image and shows it.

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
3. The image is published at `https://<user>.github.io/kindle-dashboard/dashboard.png`.

`keepalive.yml` stops GitHub from turning off the 15-minute schedule after 60 days without commits.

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
- A full-size `sleeping.png` for overnight (`node src/make-sleeping.js`).
- Working files (image, log) live in RAM (`/tmp/kindle-dash`), not the Kindle's storage.
- A short press of the power button (`/dev/input/event0`) stops the dashboard and restarts the reader UI.

Install or update over SSH: `bash kindle/install.sh` (the SSH host defaults to `kindle`).
Start: KUAL → Kindle Dashboard → Start dashboard. Exit: press the power button once (briefly). The dashboard closes and the normal Kindle screen returns. **Never force-restart** (holding power for 10+ s) while it runs: an interrupted storage write can trigger "Critical device error E3".
The schedule lives in `kindle/dashboard/local/env.sh`.
