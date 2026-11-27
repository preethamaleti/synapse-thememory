/**
 * Netlify Serverless Function: /api/metrics
 * Private, password-protected endpoint to view download stats.
 * Only the owner with the secret key can access this data.
 */

const DEFAULT_SECRET = 'synapse2026';

exports.handler = async function (event, context) {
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
  let recentEvents = [];

  // 1. Fetch from Netlify Blobs if available
  try {
    const { getStore } = await import('@netlify/blobs');
    const store = getStore({ name: 'synapse-metrics' });
    const stats = await store.get('stats', { type: 'json' });
    if (stats) {
      totalDownloads = stats.total || 0;
      recentEvents = stats.events || [];
    }
  } catch (err) {
    // Fallback if blobs aren't connected yet
  }

  // 2. Also check global counter API to ensure accurate total count
  try {
    const res = await fetch('https://api.counterapi.dev/v1/synapse-mac-app-preetham/downloads');
    if (res.ok) {
      const data = await res.json();
      if (data.count && data.count > totalDownloads) {
        totalDownloads = data.count;
      }
    }
  } catch (e) {}

  return {
    statusCode: 200,
    headers,
    body: JSON.stringify({
      app: 'Synapse for macOS',
      status: 'active',
      totalDownloads,
      lastQueried: new Date().toISOString(),
      recentEvents: recentEvents.slice(0, 50)
    })
  };
};
