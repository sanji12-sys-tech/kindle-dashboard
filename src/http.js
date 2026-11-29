// fetch() with a timeout and retries, for flaky networks (GitHub runners sometimes fail with "fetch failed").
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export async function fetchJson(url, { headers = {}, attempts = 3, timeoutMs = 20000, label = url } = {}) {
  let lastErr;
  for (let i = 1; i <= attempts; i++) {
    try {
      const res = await fetch(url, { headers, signal: AbortSignal.timeout(timeoutMs) });
      if (res.ok) return await res.json();
      lastErr = new Error(`${label} HTTP ${res.status}`);
      // 4xx (other than rate limiting) won't get better by retrying.
      if (res.status < 500 && res.status !== 429) throw lastErr;
    } catch (err) {
      lastErr = err.cause ? new Error(`${err.message} (${err.cause.code ?? err.cause.message})`) : err;
      if (/HTTP 4(?!29)/.test(lastErr.message)) throw lastErr;
    }
    if (i < attempts) {
      console.error(`${label}: attempt ${i} failed (${lastErr.message}), retrying`);
      await sleep(2000 * i);
    }
  }
  throw lastErr;
}
