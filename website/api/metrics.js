/**
 * Vercel Serverless Function: /api/metrics
 * Private, password-protected endpoint to view live download stats.
 * Only the owner with the secret key can access this data.
 * Compatible with both Vercel (req, res) and Netlify/AWS Lambda (event, context).
 */

const DEFAULT_SECRET = 'synapse2026';

module.exports = async function handler(req, res) {
  if (res && typeof res.status === 'function') {
    return handleVercel(req, res);
  } else {
    return handleLambda(req, res);
  }
};

async function handleVercel(req, res) {
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  let queryKey = '';
  try {
    const parsedUrl = new URL(req.url, `https://${req.headers['host'] || 'localhost'}`);
    queryKey = parsedUrl.searchParams.get('key') || '';
  } catch (err) {
    queryKey = req.query?.key || '';
  }

  const authHeader = (req.headers['authorization'] || '').replace('Bearer ', '');
  const providedKey = queryKey || authHeader;
  const validKey = process.env.METRICS_SECRET_KEY || DEFAULT_SECRET;

  if (providedKey !== validKey) {
    return res.status(401).json({ error: 'Unauthorized: Invalid metrics access key' });
  }

  let totalDownloads = 0;

  // Query global counter API
  try {
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 2000);
    const counterRes = await fetch('https://countapi.mileshilliard.com/api/v1/get/synapse_downloads_preetham', {
      signal: controller.signal
    });
    clearTimeout(timeoutId);
    if (counterRes.ok) {
      const data = await counterRes.json();
      totalDownloads = typeof data.value === 'number' ? data.value : (data.count || 0);
    }
  } catch (e) {
    // Graceful fallback
  }

  return res.status(200).json({
    app: 'Synapse for macOS',
    status: 'active',
    totalDownloads,
    lastQueried: new Date().toISOString()
  });
}

async function handleLambda(event, context) {
  const headers = {
    'Content-Type': 'application/json',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Access-Control-Allow-Methods': 'GET, OPTIONS'
  };

  if (event.httpMethod === 'OPTIONS') {
    return { statusCode: 200, headers, body: '' };
  }

  const queryKey = event.queryStringParameters?.key || '';
  const authHeader = (event.headers['authorization'] || '').replace('Bearer ', '');
  const providedKey = queryKey || authHeader;
  const validKey = process.env.METRICS_SECRET_KEY || DEFAULT_SECRET;

  if (providedKey !== validKey) {
    return {
      statusCode: 401,
      headers,
      body: JSON.stringify({ error: 'Unauthorized: Invalid metrics access key' })
    };
  }

  let totalDownloads = 0;
  try {
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 2000);
    const counterRes = await fetch('https://countapi.mileshilliard.com/api/v1/get/synapse_downloads_preetham', {
      signal: controller.signal
    });
    clearTimeout(timeoutId);
    if (counterRes.ok) {
      const data = await counterRes.json();
      totalDownloads = typeof data.value === 'number' ? data.value : (data.count || 0);
    }
  } catch (e) {}

  return {
    statusCode: 200,
    headers,
    body: JSON.stringify({
      app: 'Synapse for macOS',
      status: 'active',
      totalDownloads,
      lastQueried: new Date().toISOString()
    })
  };
}
