/**
 * Netlify Serverless Function: /api/download
 * Tracks each download event, records device/geo telemetry,
 * and securely redirects to the DMG installer.
 */

// In-memory buffer for the function instance
let localLog = [];

exports.handler = async function (event, context) {
  const timestamp = new Date().toISOString();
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
    timestamp,
    country,
    city,
    platform,
    source: event.queryStringParameters?.ref || 'website'
  };

  // 1. Try Netlify Blobs if configured
  try {
    const { getStore } = await import('@netlify/blobs');
    const store = getStore({ name: 'synapse-metrics' });
    
    let metrics = await store.get('stats', { type: 'json' });
    if (!metrics) {
      metrics = { total: 0, events: [] };
    }
    metrics.total += 1;
    metrics.events.unshift(record);
    if (metrics.events.length > 500) metrics.events = metrics.events.slice(0, 500); // keep last 500
    
    await store.setJSON('stats', metrics);
  } catch (err) {
    // Netlify Blobs not available in local test mode; use memory buffer
    localLog.unshift(record);
  }

  // 2. Also ping global reliable counter API as persistent cloud fallback
  try {
    await fetch('https://api.counterapi.dev/v1/synapse-mac-app-preetham/downloads/up').catch(() => {});
  } catch (e) {}

  // 3. Return 302 Redirect to the DMG file
  const isDirect = event.queryStringParameters?.direct === 'true';
  if (isDirect) {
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
};
