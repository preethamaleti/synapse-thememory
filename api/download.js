/**
 * Vercel Serverless Function: /api/download
 * Tracks each download event, records device/geo telemetry,
 * and seamlessly redirects to the Synapse DMG installer.
 * Compatible with both Vercel (req, res) and Netlify/AWS Lambda (event, context).
 */

module.exports = async function handler(req, res) {
  // Check if called as standard Vercel/Express (req, res) or Lambda (event, context)
  if (res && typeof res.status === 'function') {
    return handleVercel(req, res);
  } else {
    return handleLambda(req, res);
  }
};

async function handleVercel(req, res) {
  const timestamp = new Date().toISOString();
  const headers = req.headers || {};

  const userAgent = headers['user-agent'] || '';
  const country = headers['x-vercel-ip-country'] || headers['x-country'] || 'Global';
  const city = headers['x-vercel-ip-city'] || headers['x-city'] || 'Unknown';

  let platform = 'Mac (Universal)';
  if (userAgent.includes('Intel')) {
    platform = 'Mac Intel (x86_64)';
  } else if (userAgent.includes('Macintosh') || userAgent.includes('Apple')) {
    platform = 'Apple Silicon (ARM64)';
  }

  let query = {};
  try {
    const parsedUrl = new URL(req.url, `https://${req.headers['host'] || 'localhost'}`);
    query = Object.fromEntries(parsedUrl.searchParams.entries());
  } catch (err) {
    query = req.query || {};
  }

  const record = {
    id: 'dl_' + Date.now() + '_' + Math.random().toString(36).substring(2, 7),
    timestamp,
    country,
    city,
    platform,
    source: query.ref || 'website'
  };

  // 1. Asynchronously ping global persistent counter API with 1.5s timeout
  try {
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 1500);
    await fetch('https://countapi.mileshilliard.com/api/v1/hit/synapse_downloads_preetham', {
      signal: controller.signal
    }).catch(() => {});
    clearTimeout(timeoutId);
  } catch (e) {
    // Non-blocking telemetry
  }

  // 2. Direct telemetry ping (e.g. from fetch beacon in client app.js)
  if (query.direct === 'true') {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Content-Type', 'application/json');
    return res.status(200).json({ success: true, countLogged: true, record });
  }

  // 3. 302 Redirect directly to the DMG installer
  res.setHeader('Cache-Control', 'no-cache, no-store, must-revalidate');
  return res.redirect(302, '/downloads/Synapse-1.0.0.dmg');
}

async function handleLambda(event, context) {
  const headers = event.headers || {};
  const userAgent = headers['user-agent'] || '';
  const country = headers['x-country'] || headers['x-nf-geo-country-code'] || 'Global';
  const city = headers['x-city'] || 'Unknown';

  let platform = 'Mac (Universal)';
  if (userAgent.includes('Intel')) {
    platform = 'Mac Intel (x86_64)';
  } else if (userAgent.includes('Macintosh') || userAgent.includes('Apple')) {
    platform = 'Apple Silicon (ARM64)';
  }

  const record = {
    id: 'dl_' + Date.now() + '_' + Math.random().toString(36).substring(2, 7),
    timestamp: new Date().toISOString(),
    country,
    city,
    platform,
    source: event.queryStringParameters?.ref || 'website'
  };

  try {
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 1500);
    await fetch('https://countapi.mileshilliard.com/api/v1/hit/synapse_downloads_preetham', {
      signal: controller.signal
    }).catch(() => {});
    clearTimeout(timeoutId);
  } catch (e) {}

  if (event.queryStringParameters?.direct === 'true') {
    return {
      statusCode: 200,
      headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
      body: JSON.stringify({ success: true, countLogged: true, record })
    };
  }

  return {
    statusCode: 302,
    headers: {
      'Location': '/downloads/Synapse-1.0.0.dmg',
      'Cache-Control': 'no-cache, no-store, must-revalidate'
    },
    body: ''
  };
}
