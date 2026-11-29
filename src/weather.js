// Weather from Open-Meteo (free, no API key).
import { LOCATION, TIMEZONE } from './config.js';

const WMO = {
  0: ['Clear', 'clear'],
  1: ['Mostly clear', 'clear'],
  2: ['Partly cloudy', 'partly'],
  3: ['Cloudy', 'cloud'],
  45: ['Fog', 'fog'],
  48: ['Fog', 'fog'],
  51: ['Light drizzle', 'drizzle'],
  53: ['Drizzle', 'drizzle'],
  55: ['Heavy drizzle', 'drizzle'],
  56: ['Freezing drizzle', 'drizzle'],
  57: ['Freezing drizzle', 'drizzle'],
  61: ['Light rain', 'rain'],
  63: ['Rain', 'rain'],
  65: ['Heavy rain', 'rain'],
  66: ['Freezing rain', 'rain'],
  67: ['Freezing rain', 'rain'],
  71: ['Light snow', 'snow'],
  73: ['Snow', 'snow'],
  75: ['Heavy snow', 'snow'],
  77: ['Snow grains', 'snow'],
  80: ['Light showers', 'showers'],
  81: ['Showers', 'showers'],
  82: ['Heavy showers', 'showers'],
  85: ['Snow showers', 'snow'],
  86: ['Snow showers', 'snow'],
  95: ['Thunderstorm', 'storm'],
  96: ['Storm with hail', 'storm'],
  99: ['Storm with hail', 'storm'],
};

export function describe(code) {
  const [text, icon] = WMO[code] ?? ['Unknown', 'cloud'];
  return { text, icon };
}

const COMPASS = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
const compass = (deg) => COMPASS[Math.round(deg / 45) % 8];

export async function getWeather() {
  const params = new URLSearchParams({
    latitude: LOCATION.latitude,
    longitude: LOCATION.longitude,
    timezone: TIMEZONE,
    forecast_days: '2',
    wind_speed_unit: 'kmh',
    current: 'temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m',
    hourly: 'temperature_2m,precipitation_probability,precipitation,weather_code,is_day',
    daily: 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum',
  });
  const res = await fetch(`https://api.open-meteo.com/v1/forecast?${params}`, {
    signal: AbortSignal.timeout(20000),
  });
  if (!res.ok) throw new Error(`Open-Meteo HTTP ${res.status}`);
  const d = await res.json();

  const c = d.current;
  const today = d.daily.time[0];

  // Hours left today, starting from the current hour (Open-Meteo times are local, "YYYY-MM-DDTHH:00").
  const nowHour = c.time.slice(0, 13);
  const hours = d.hourly.time
    .map((t, i) => ({
      time: t,
      hour: Number(t.slice(11, 13)),
      temp: d.hourly.temperature_2m[i],
      rainChance: d.hourly.precipitation_probability[i] ?? 0,
      rainMm: d.hourly.precipitation[i] ?? 0,
      icon: describe(d.hourly.weather_code[i]).icon,
      isDay: d.hourly.is_day[i] === 1,
    }))
    .filter((h) => h.time.slice(0, 13) >= nowHour);

  // The "Now" column should match the big current-conditions icon, not the hourly forecast.
  if (hours[0]) {
    hours[0] = { ...hours[0], temp: c.temperature_2m, icon: describe(c.weather_code).icon, isDay: c.is_day === 1 };
  }

  const restOfToday = hours.filter((h) => h.time.startsWith(today));
  const rain = rainVerdict(restOfToday);

  return {
    now: {
      temp: c.temperature_2m,
      feelsLike: c.apparent_temperature,
      humidity: c.relative_humidity_2m,
      windKmh: c.wind_speed_10m,
      gustKmh: c.wind_gusts_10m,
      windDir: compass(c.wind_direction_10m),
      isDay: c.is_day === 1,
      ...describe(c.weather_code),
    },
    today: {
      high: d.daily.temperature_2m_max[0],
      low: d.daily.temperature_2m_min[0],
      rainChance: d.daily.precipitation_probability_max[0] ?? 0,
      rainMm: d.daily.precipitation_sum[0] ?? 0,
      ...describe(d.daily.weather_code[0]),
    },
    rain,
    // Next few hours, every second hour, for the strip under the main weather.
    hourly: hours.filter((_, i) => i % 2 === 0).slice(0, 6),
  };
}

// Will it rain for the rest of today? Based on the remaining hours only, not the whole day.
function rainVerdict(hours) {
  if (hours.length === 0) return { level: 'none', text: 'No rain expected' };
  const maxChance = Math.max(...hours.map((h) => h.rainChance));
  const totalMm = hours.reduce((s, h) => s + h.rainMm, 0);
  const first = hours.find((h) => h.rainChance >= 50 || h.rainMm >= 0.5);
  const from = first ? ` from ${formatHour(first.hour)}` : '';

  if (maxChance >= 60 || totalMm >= 1) return { level: 'likely', text: `Rain likely${from}`, maxChance };
  if (maxChance >= 30) return { level: 'possible', text: 'Possible showers today', maxChance };
  return { level: 'none', text: 'No rain expected today', maxChance };
}

export function formatHour(h) {
  if (h === 0) return '12am';
  if (h === 12) return '12pm';
  return h < 12 ? `${h}am` : `${h - 12}pm`;
}
