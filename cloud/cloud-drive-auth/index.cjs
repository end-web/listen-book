const https = require('node:https');

function exchangeToken(parameters) {
  const body = parameters.toString();
  return new Promise((resolve, reject) => {
    const request = https.request('https://oauth-login.cloud.huawei.com/oauth2/v3/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'Accept': 'application/json' }
    }, response => {
      let text = '';
      response.setEncoding('utf8');
      response.on('data', chunk => { text += chunk; });
      response.on('end', () => {
        try { resolve({ status: response.statusCode, data: JSON.parse(text) }); }
        catch { reject(new Error('TOKEN_RESPONSE_INVALID')); }
      });
      response.on('error', reject);
    });
    request.setTimeout(8000, () => request.destroy(new Error('TOKEN_REQUEST_TIMEOUT')));
    request.on('error', reject);
    request.end(body);
  });
}

exports.handler = async (event, context, callback) => {
  const reply = (status, body) => {
    const response = new context.HTTPResponse(body, { 'Cache-Control': 'no-store' }, 'application/json', String(status));
    response.body = body;
    callback(response);
  };
  if (event.httpMethod !== 'POST') return reply(405, { error: 'METHOD_REQUIRED' });
  const env = context.env;
  if (!env.HUAWEI_CLIENT_ID || !env.HUAWEI_CLIENT_SECRET || !env.HUAWEI_REDIRECT_URI) {
    return reply(503, { error: 'AUTH_SERVICE_PENDING' });
  }
  let input;
  try {
    input = JSON.parse(event.isBase64Encoded ? Buffer.from(event.body, 'base64').toString('utf8') : event.body);
  } catch { return reply(400, { error: 'AUTH_REQUEST_INVALID' }); }
  const parameters = new URLSearchParams({
    client_id: env.HUAWEI_CLIENT_ID,
    client_secret: env.HUAWEI_CLIENT_SECRET
  });
  if (input?.grantType === 'authorization_code' && typeof input.code === 'string' && input.code) {
    parameters.set('grant_type', 'authorization_code');
    parameters.set('code', input.code);
    parameters.set('redirect_uri', env.HUAWEI_REDIRECT_URI);
  } else if (input?.grantType === 'refresh_token' && typeof input.refreshToken === 'string' && input.refreshToken) {
    parameters.set('grant_type', 'refresh_token');
    parameters.set('refresh_token', input.refreshToken);
  } else { return reply(400, { error: 'AUTH_REQUEST_INVALID' }); }
  try {
    const response = await exchangeToken(parameters);
    if (response.status !== 200 || !response.data.access_token) {
      return reply(401, { error: 'AUTHORIZATION_REQUIRED' });
    }
    const token = response.data;
    return reply(200, {
      access_token: token.access_token,
      refresh_token: token.refresh_token || input.refreshToken || '',
      expires_in: token.expires_in,
      token_type: token.token_type || 'Bearer'
    });
  } catch { return reply(503, { error: 'AUTH_SERVICE_UNAVAILABLE' }); }
};
