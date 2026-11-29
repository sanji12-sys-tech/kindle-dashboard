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
