'use strict';

const crypto = require('crypto');
const https = require('https');
const fs = require('fs');
const pathModule = require('path');
const core = require('@huaweicloud/huaweicloud-sdk-core');
const iotda = require('@huaweicloud/huaweicloud-sdk-iotda');

const auditLogs = [];
const logFile = env('BACKEND_LOG_FILE', pathModule.join(process.env.TEMP || process.env.TMP || __dirname, 'harmonys-backend-debug.log'));
let iotdaClient;
let cachedIamToken = '';
let cachedIamTokenExpireAt = 0;
const runtimeState = {
  lightStatus: 'ON',
  doorStatus: 'LOCKED',
  acPower: 'ON',
  acMode: 'COOL',
  acTemperature: 24,
  acHumidityTarget: 55,
  acBrand: 'Gree',
  humanDetected: true
};

const config = {
  region: env('HUAWEI_REGION', 'cn-north-4'),
  projectId: env('HUAWEI_PROJECT_ID', ''),
  appEndpoint: env('IOTDA_APP_ENDPOINT', ''),
  instanceId: env('IOTDA_INSTANCE_ID', ''),
  accessKey: env('HUAWEI_ACCESS_KEY', ''),
  secretKey: env('HUAWEI_SECRET_KEY', ''),
  iamAccountName: env('HUAWEI_ACCOUNT_NAME', ''),
  iamUserName: env('HUAWEI_IAM_USER_NAME', ''),
  iamUserPassword: env('HUAWEI_IAM_USER_PASSWORD', ''),
  allowedDeviceId: env('IOTDA_DEVICE_ID', ''),
  demoUser: env('APP_DEMO_USER', 'admin'),
  demoPassword: env('APP_DEMO_PASSWORD', 'admin'),
  tokenSecret: env('APP_TOKEN_SECRET', ''),
  tokenTtlSeconds: Number(env('APP_TOKEN_TTL_SECONDS', '7200'))
};

exports.handler = async function handler(event, context) {
  const request = normalizeEvent(event);
  try {
    const result = await route(request);
    return response(200, result);
  } catch (error) {
    const statusCode = error.statusCode || 500;
    recordAudit({
      action: 'error',
      path: request.path,
      status: 'failed',
      detail: error.message
    });
    return response(statusCode, {
      ok: false,
      error: error.message
    });
  }
};

exports.handleHttpRequest = async function handleHttpRequest(method, path, headers, body) {
  const request = normalizeEvent({
    path,
    httpMethod: method,
    headers,
    body
  });
  try {
    const result = await route(request);
    return response(200, result);
  } catch (error) {
    const statusCode = error.statusCode || 500;
    recordAudit({
      action: 'error',
      path: request.path,
      status: 'failed',
      detail: error.message
    });
    return response(statusCode, {
      ok: false,
      error: error.message
    });
  }
};

async function route(request) {
  writeDebug(`REQUEST ${request.method} ${request.path}`);
  if (request.method === 'GET' && request.path === '/health/backend') {
    recordAudit({ action: 'health.backend', status: 'success' });
    return {
      ok: true,
      status: 'success',
      message: 'connected'
    };
  }

  if (request.method === 'POST' && request.path === '/login') {
    const body = request.jsonBody;
    if (body.username !== config.demoUser || body.password !== config.demoPassword) {
      throw httpError(401, 'Invalid demo account');
    }
    const token = createSessionToken(body.username);
    recordAudit({ action: 'login', status: 'success', user: body.username });
    return {
      ok: true,
      token,
      expiresIn: config.tokenTtlSeconds
    };
  }

  const user = verifySession(request.headers.authorization);
  validateTimestamp(request);

  if (request.method === 'GET' && request.path === '/health/iotda') {
    await iotdaRequest('GET', `/v5/iot/${config.projectId}/devices`);
    recordAudit({ action: 'health.iotda', status: 'success', user });
    return {
      ok: true,
      status: 'success',
      message: 'connected'
    };
  }

  if (request.method === 'GET' && request.path === '/health/device') {
    const data = await iotdaRequest('GET', `/v5/iot/${config.projectId}/devices`);
    const device = findDevice(data, config.allowedDeviceId);
    if (!device) {
      throw httpError(404, 'device not found');
    }
    if (device.status !== 'ONLINE') {
      throw httpError(503, 'device offline');
    }
    recordAudit({ action: 'health.device', status: 'success', user, deviceId: config.allowedDeviceId });
    return {
      ok: true,
      status: 'success',
      message: 'connected'
    };
  }

  if (request.method === 'GET' && request.path === '/dashboard/status') {
    const data = await buildDashboardStatus();
    recordAudit({ action: 'dashboard.status', status: 'success', user, deviceId: config.allowedDeviceId });
    return { ok: true, data };
  }

  if (request.method === 'GET' && request.path === '/devices') {
    const data = await iotdaRequest('GET', `/v5/iot/${config.projectId}/devices`);
    recordAudit({ action: 'devices.list', status: 'success', user });
    return { ok: true, data };
  }

  if (request.method === 'GET' && request.path === `/devices/${config.allowedDeviceId}/shadow`) {
    const data = await iotdaRequest('GET', `/v5/iot/${config.projectId}/devices/${config.allowedDeviceId}/shadow`);
    recordAudit({ action: 'devices.shadow', status: 'success', user, deviceId: config.allowedDeviceId });
    return { ok: true, data };
  }

  if (request.method === 'POST' && request.path === '/light/set') {
    const status = assertEnum(request.jsonBody.status, ['ON', 'OFF'], 'status');
    const data = await sendCommand('Light', 'SET_LIGHT', { status });
    runtimeState.lightStatus = status;
    recordAudit({ action: 'light.set', status: 'success', user, deviceId: config.allowedDeviceId, detail: status });
    return { ok: true, data };
  }

  if (request.method === 'POST' && request.path === '/door/set') {
    const status = assertEnum(request.jsonBody.status, ['LOCKED', 'UNLOCKED'], 'status');
    const data = await sendCommand('Door', 'SetLock', { status });
    runtimeState.doorStatus = status;
    recordAudit({ action: 'door.set', status: 'success', user, deviceId: config.allowedDeviceId, detail: status });
    return { ok: true, data };
  }

  if (request.method === 'POST' && request.path === '/ac/set') {
    const body = request.jsonBody;
    const power = assertEnum(body.power, ['ON', 'OFF'], 'power');
    const mode = assertEnum(body.mode, ['COOL', 'HEAT', 'FAN', 'AUTO', 'DRY'], 'mode');
    const temperature = Number(body.temperature);
    if (!Number.isInteger(temperature) || temperature < 16 || temperature > 30) {
      throw httpError(400, 'temperature must be an integer from 16 to 30');
    }
    const humidityTarget = normalizeInteger(body.humidityTarget || body.humidity_target, 55, 30, 80);
    const brand = assertEnum(body.brand || 'Gree', ['Gree', 'Haier', 'Midea'], 'brand');
    const data = await sendCommand('AirConditioner', 'SetAC', { power, mode, temperature, humidity_target: humidityTarget, brand });
    runtimeState.acPower = power;
    runtimeState.acMode = mode;
    runtimeState.acTemperature = temperature;
    runtimeState.acHumidityTarget = humidityTarget;
    runtimeState.acBrand = brand;
    recordAudit({
      action: 'ac.set',
      status: 'success',
      user,
      deviceId: config.allowedDeviceId,
      detail: `${brand}/${power}/${mode}/${temperature}/${humidityTarget}`
    });
    return { ok: true, data };
  }

  if (request.method === 'POST' && request.path === '/scene/apply') {
    const scene = assertEnum(request.jsonBody.scene, ['HOME', 'AWAY', 'SLEEP', 'COMFORT'], 'scene');
    const data = await applyScene(scene);
    recordAudit({
      action: 'scene.apply',
      status: 'success',
      user,
      deviceId: config.allowedDeviceId,
      detail: scene
    });
    return { ok: true, data };
  }

  if (request.method === 'GET' && request.path === '/security/audit') {
    return {
      ok: true,
      data: auditLogs.slice(-30).reverse()
    };
  }

  throw httpError(404, 'Route not found');
}

async function buildDashboardStatus() {
  const devicesData = await iotdaRequest('GET', `/v5/iot/${config.projectId}/devices`);
  const device = findDevice(devicesData, config.allowedDeviceId);
  const onlineDevices = countOnlineDevices(devicesData);
  const totalDevices = Array.isArray(devicesData.devices) ? devicesData.devices.length : 0;
  let shadowData = null;
  try {
    shadowData = await iotdaRequest('GET', `/v5/iot/${config.projectId}/devices/${config.allowedDeviceId}/shadow`);
  } catch (error) {
    writeDebug(`DASHBOARD shadow fallback ${error.message}`);
  }

  const light = getReportedProperties(shadowData, 'Light');
  const sensor = getReportedProperties(shadowData, 'Sensor');
  const ac = getReportedProperties(shadowData, 'AirConditioner');
  const door = getReportedProperties(shadowData, 'Door');

  return {
    connection: {
      backend: true,
      iotda: true,
      device: Boolean(device && device.status === 'ONLINE'),
      summary: device && device.status === 'ONLINE' ? 'online' : 'offline',
      checkedAt: new Date().toISOString()
    },
    device: {
      id: config.allowedDeviceId,
      name: device ? (device.device_name || device.node_id || 'IoTDA Device') : 'IoTDA Device',
      status: device ? device.status : 'UNKNOWN',
      productName: device ? (device.product_name || 'SmartHomeController') : 'SmartHomeController',
      onlineDevices,
      totalDevices
    },
    environment: {
      temperature: numberValue(sensor.temperature, 26.5),
      humidity: numberValue(sensor.humidity, 55),
      humanDetected: booleanValue(sensor.human_detected, runtimeState.humanDetected)
    },
    light: {
      status: runtimeState.lightStatus,
      room: '客厅',
      humanSensorEnabled: true
    },
    ac: {
      power: runtimeState.acPower,
      mode: runtimeState.acMode,
      temperature: runtimeState.acTemperature,
      humidityTarget: runtimeState.acHumidityTarget,
      brand: runtimeState.acBrand
    },
    door: {
      status: runtimeState.doorStatus,
      autoLock: true
    },
    capabilities: [
      'LIGHT_REMOTE_CONTROL',
      'HUMAN_SENSOR_LINKAGE',
      'TEMP_HUMIDITY_MONITOR',
      'MULTI_BRAND_AC',
      'REMOTE_DOOR_ACCESS',
      'EXTENSIBLE_DEVICE_ACCESS'
    ]
  };
}

async function applyScene(scene) {
  if (scene === 'AWAY') {
    await sendCommand('Light', 'SET_LIGHT', { status: 'OFF' });
    await sendCommand('Door', 'SetLock', { status: 'LOCKED' });
    await sendCommand('AirConditioner', 'SetAC', {
      power: 'OFF',
      mode: runtimeState.acMode,
      temperature: runtimeState.acTemperature,
      humidity_target: runtimeState.acHumidityTarget,
      brand: runtimeState.acBrand
    });
    runtimeState.lightStatus = 'OFF';
    runtimeState.doorStatus = 'LOCKED';
    runtimeState.acPower = 'OFF';
  } else if (scene === 'SLEEP') {
    await sendCommand('Light', 'SET_LIGHT', { status: 'OFF' });
    await sendCommand('Door', 'SetLock', { status: 'LOCKED' });
    await sendCommand('AirConditioner', 'SetAC', {
      power: 'ON',
      mode: 'AUTO',
      temperature: 26,
      humidity_target: 55,
      brand: runtimeState.acBrand
    });
    runtimeState.lightStatus = 'OFF';
    runtimeState.doorStatus = 'LOCKED';
    runtimeState.acPower = 'ON';
    runtimeState.acMode = 'AUTO';
    runtimeState.acTemperature = 26;
    runtimeState.acHumidityTarget = 55;
  } else if (scene === 'COMFORT') {
    await sendCommand('Light', 'SET_LIGHT', { status: 'ON' });
    await sendCommand('AirConditioner', 'SetAC', {
      power: 'ON',
      mode: 'COOL',
      temperature: 24,
      humidity_target: 50,
      brand: runtimeState.acBrand
    });
    runtimeState.lightStatus = 'ON';
    runtimeState.acPower = 'ON';
    runtimeState.acMode = 'COOL';
    runtimeState.acTemperature = 24;
    runtimeState.acHumidityTarget = 50;
  } else {
    await sendCommand('Light', 'SET_LIGHT', { status: 'ON' });
    await sendCommand('AirConditioner', 'SetAC', {
      power: 'ON',
      mode: 'AUTO',
      temperature: 25,
      humidity_target: 55,
      brand: runtimeState.acBrand
    });
    runtimeState.lightStatus = 'ON';
    runtimeState.acPower = 'ON';
    runtimeState.acMode = 'AUTO';
    runtimeState.acTemperature = 25;
    runtimeState.acHumidityTarget = 55;
  }
  return {
    scene,
    light: runtimeState.lightStatus,
    door: runtimeState.doorStatus,
    acPower: runtimeState.acPower,
    acMode: runtimeState.acMode,
    acTemperature: runtimeState.acTemperature,
    acHumidityTarget: runtimeState.acHumidityTarget
  };
}

function countOnlineDevices(data) {
  if (!data || !Array.isArray(data.devices)) {
    return 0;
  }
  let count = 0;
  for (const item of data.devices) {
    if (item.status === 'ONLINE') {
      count++;
    }
  }
  return count;
}

function getReportedProperties(shadowData, serviceId) {
  if (!shadowData || !Array.isArray(shadowData.shadow)) {
    return {};
  }
  for (const item of shadowData.shadow) {
    if (item.service_id === serviceId && item.reported && item.reported.properties) {
      return item.reported.properties;
    }
  }
  return {};
}

function stringValue(value, fallback) {
  return typeof value === 'string' && value.length > 0 ? value : fallback;
}

function numberValue(value, fallback) {
  const next = Number(value);
  return Number.isFinite(next) ? next : fallback;
}

function normalizeInteger(value, fallback, min, max) {
  const next = value === undefined || value === null || value === '' ? fallback : Number(value);
  if (!Number.isInteger(next) || next < min || next > max) {
    throw httpError(400, `value must be an integer from ${min} to ${max}`);
  }
  return next;
}

function booleanValue(value, fallback) {
  return typeof value === 'boolean' ? value : fallback;
}

function findDevice(data, deviceId) {
  if (!data || !Array.isArray(data.devices)) {
    return null;
  }
  for (const item of data.devices) {
    if (item.device_id === deviceId) {
      return item;
    }
  }
  return null;
}

async function sendCommand(serviceId, commandName, paras) {
  if (canUseIamPasswordAuth()) {
    return iotdaTokenRequest(
      'POST',
      `/v5/iot/${config.projectId}/devices/${config.allowedDeviceId}/commands`,
      {
        service_id: serviceId,
        command_name: commandName,
        paras
      }
    );
  }
  const request = new iotda.CreateCommandRequest();
  request.deviceId = config.allowedDeviceId;
  request.instanceId = config.instanceId || undefined;
  request.body = {
    service_id: serviceId,
    command_name: commandName,
    paras
  };
  return sdkResult(await getIotdaClient().createCommand(request));
}

async function iotdaRequest(method, path, body) {
  if (canUseIamPasswordAuth()) {
    return iotdaTokenRequest(method, path, body);
  }
  if (method === 'GET' && path.endsWith('/devices')) {
    const request = new iotda.ListDevicesRequest();
    request.instanceId = config.instanceId || undefined;
    return sdkResult(await getIotdaClient().listDevices(request));
  }
  if (method === 'GET' && path.endsWith(`/devices/${config.allowedDeviceId}/shadow`)) {
    const request = new iotda.ShowDeviceShadowRequest();
    request.deviceId = config.allowedDeviceId;
    request.instanceId = config.instanceId || undefined;
    return sdkResult(await getIotdaClient().showDeviceShadow(request));
  }

  ensureCloudConfig();
  const bodyText = body ? JSON.stringify(body) : '';
  const host = config.appEndpoint.replace(/^https?:\/\//, '').replace(/\/$/, '');
  const headers = signRequest(method, host, path, '', bodyText);
  if (config.instanceId) {
    headers['Instance-Id'] = config.instanceId;
  }
  return httpsRequest({
    method,
    hostname: host,
    path,
    headers
  }, bodyText);
}

function getIotdaClient() {
  ensureCloudConfig();
  if (!iotdaClient) {
    const endpoint = `https://${config.appEndpoint.replace(/^https?:\/\//, '').replace(/\/$/, '')}`;
    const credentials = new core.BasicCredentials()
      .withAk(config.accessKey)
      .withSk(config.secretKey)
      .withProjectId(config.projectId);
    iotdaClient = iotda.IoTDAClient.newBuilder()
      .withCredential(credentials)
      .withEndpoint(endpoint)
      .build();
  }
  return iotdaClient;
}

function sdkResult(value) {
  return JSON.parse(JSON.stringify(value));
}

async function iotdaTokenRequest(method, path, body) {
  const token = await getIamToken();
  const host = config.appEndpoint.replace(/^https?:\/\//, '').replace(/\/$/, '');
  const headers = {
    'Content-Type': 'application/json',
    'X-Auth-Token': token
  };
  if (config.instanceId) {
    headers['Instance-Id'] = config.instanceId;
  }
  return httpsRequest({
    method,
    hostname: host,
    path,
    headers
  }, body ? JSON.stringify(body) : '');
}

async function getIamToken() {
  if (cachedIamToken && cachedIamTokenExpireAt > Date.now() + 5 * 60 * 1000) {
    return cachedIamToken;
  }
  const body = JSON.stringify({
    auth: {
      identity: {
        methods: ['password'],
        password: {
          user: {
            name: config.iamUserName,
            password: config.iamUserPassword,
            domain: {
              name: config.iamAccountName
            }
          }
        }
      },
      scope: {
        project: {
          id: config.projectId
        }
      }
    }
  });
  const result = await httpsRequestRaw({
    method: 'POST',
    hostname: `iam.${config.region}.myhuaweicloud.com`,
    path: '/v3/auth/tokens',
    headers: {
      'Content-Type': 'application/json'
    }
  }, body);
  const token = result.headers['x-subject-token'];
  if (!token) {
    throw httpError(500, 'IAM token missing in response');
  }
  cachedIamToken = token;
  cachedIamTokenExpireAt = Date.now() + 20 * 60 * 60 * 1000;
  return cachedIamToken;
}

function canUseIamPasswordAuth() {
  return Boolean(config.iamAccountName && config.iamUserName && config.iamUserPassword);
}

function signRequest(method, host, path, query, bodyText) {
  const now = new Date();
  const date = formatUtc(now);
  const shortDate = date.slice(0, 8);
  const headers = {
    host,
    'x-sdk-date': date,
    'content-type': 'application/json'
  };
  const signedHeaders = Object.keys(headers).sort().join(';');
  const canonicalHeaders = Object.keys(headers).sort().map((key) => `${key}:${headers[key]}\n`).join('');
  const bodyHash = sha256Hex(bodyText || '');
  const canonicalPath = path.endsWith('/') ? path : `${path}/`;
  const canonicalRequest = [
    method.toUpperCase(),
    canonicalPath,
    query || '',
    canonicalHeaders,
    signedHeaders,
    bodyHash
  ].join('\n');
  const algorithm = 'V11-HMAC-SHA256';
  const info = `${shortDate}/${config.region}/iotda`;
  const stringToSign = [
    algorithm,
    date,
    info,
    sha256Hex(canonicalRequest)
  ].join('\n');
  const derivedKey = deriveKey(config.accessKey, config.secretKey, info);
  const signature = crypto.createHmac('sha256', derivedKey).update(stringToSign, 'utf8').digest('hex');
  headers.authorization = `${algorithm} Credential=${config.accessKey}/${info}, SignedHeaders=${signedHeaders}, Signature=${signature}`;
  return headers;
}

function deriveKey(accessKey, secretKey, info) {
  const prk = crypto.createHmac('sha256', Buffer.from(accessKey, 'utf8')).update(Buffer.from(secretKey, 'utf8')).digest();
  return crypto.createHmac('sha256', prk).update(Buffer.concat([Buffer.from(info, 'utf8'), Buffer.from([0x01])])).digest();
}

function httpsRequest(options, bodyText) {
  return httpsRequestRaw(options, bodyText).then((result) => result.parsed);
}

function httpsRequestRaw(options, bodyText) {
  return new Promise((resolve, reject) => {
    const req = https.request(options, (res) => {
      let data = '';
      res.setEncoding('utf8');
      res.on('data', (chunk) => { data += chunk; });
      res.on('end', () => {
        let parsed = data;
        if (data) {
          try {
            parsed = JSON.parse(data);
          } catch (_) {
            parsed = data;
          }
        }
        if (res.statusCode < 200 || res.statusCode >= 300) {
          reject(httpError(res.statusCode, `IoTDA HTTP ${res.statusCode}: ${typeof parsed === 'string' ? parsed : JSON.stringify(parsed)}`));
          return;
        }
        resolve({ parsed, headers: res.headers, statusCode: res.statusCode });
      });
    });
    req.on('error', reject);
    if (bodyText) {
      req.write(bodyText);
    }
    req.end();
  });
}

function createSessionToken(username) {
  if (!config.tokenSecret || config.tokenSecret.length < 16) {
    throw httpError(500, 'APP_TOKEN_SECRET must be configured and at least 16 chars');
  }
  const payload = {
    sub: username,
    exp: Math.floor(Date.now() / 1000) + config.tokenTtlSeconds,
    iat: Math.floor(Date.now() / 1000)
  };
  const body = base64Url(JSON.stringify(payload));
  const sig = hmacBase64Url(config.tokenSecret, body);
  return `${body}.${sig}`;
}

function verifySession(authHeader) {
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    throw httpError(401, 'Missing bearer token');
  }
  const token = authHeader.slice('Bearer '.length);
  const parts = token.split('.');
  if (parts.length !== 2) {
    throw httpError(401, 'Invalid bearer token');
  }
  const expected = hmacBase64Url(config.tokenSecret, parts[0]);
  if (!timingSafeEqual(expected, parts[1])) {
    throw httpError(401, 'Invalid token signature');
  }
  const payload = JSON.parse(Buffer.from(parts[0].replace(/-/g, '+').replace(/_/g, '/'), 'base64').toString('utf8'));
  if (!payload.exp || payload.exp < Math.floor(Date.now() / 1000)) {
    throw httpError(401, 'Token expired');
  }
  return payload.sub || 'unknown';
}

function validateTimestamp(request) {
  const raw = request.headers['x-client-time'] || request.headers.xclienttime;
  if (!raw) {
    return;
  }
  const clientTime = Number(raw);
  const skew = Math.abs(Date.now() - clientTime);
  if (!Number.isFinite(clientTime) || skew > 5 * 60 * 1000) {
    throw httpError(400, 'Request timestamp is outside the allowed window');
  }
}

function normalizeEvent(event) {
  const raw = typeof event === 'string' ? JSON.parse(event) : (event || {});
  const path = raw.path || raw.rawPath || raw.requestContext?.path || '/';
  const method = (raw.httpMethod || raw.requestContext?.http?.method || raw.method || 'GET').toUpperCase();
  const headers = normalizeHeaders(raw.headers || {});
  const bodyText = raw.body ? (raw.isBase64Encoded ? Buffer.from(raw.body, 'base64').toString('utf8') : raw.body) : '';
  let jsonBody = {};
  if (bodyText) {
    try {
      jsonBody = JSON.parse(bodyText);
    } catch (_) {
      throw httpError(400, 'Request body must be JSON');
    }
  }
  return { path, method, headers, bodyText, jsonBody };
}

function normalizeHeaders(headers) {
  const result = {};
  for (const key of Object.keys(headers)) {
    result[key.toLowerCase()] = headers[key];
  }
  return result;
}

function response(statusCode, body) {
  return {
    statusCode,
    headers: {
      'Content-Type': 'application/json'
    },
    body: JSON.stringify(body)
  };
}

function assertEnum(value, allowed, field) {
  if (!allowed.includes(value)) {
    throw httpError(400, `${field} must be one of ${allowed.join(', ')}`);
  }
  return value;
}

function ensureCloudConfig() {
  const required = ['projectId', 'appEndpoint', 'accessKey', 'secretKey', 'allowedDeviceId'];
  for (const key of required) {
    if (!config[key]) {
      throw httpError(500, `${key} is not configured`);
    }
  }
}

function recordAudit(entry) {
  auditLogs.push({
    time: new Date().toISOString(),
    ...entry
  });
  if (auditLogs.length > 100) {
    auditLogs.splice(0, auditLogs.length - 100);
  }
  writeDebug(`AUDIT ${entry.action || ''} ${entry.status || ''} ${entry.deviceId || ''} ${entry.detail || ''}`);
}

function writeDebug(message) {
  const line = `[${new Date().toISOString()}] ${message}\n`;
  try {
    fs.appendFileSync(logFile, line);
  } catch (_) {
  }
}

function env(name, fallback) {
  return process.env[name] || fallback;
}

function formatUtc(date) {
  const pad = (value) => String(value).padStart(2, '0');
  return `${date.getUTCFullYear()}${pad(date.getUTCMonth() + 1)}${pad(date.getUTCDate())}T${pad(date.getUTCHours())}${pad(date.getUTCMinutes())}${pad(date.getUTCSeconds())}Z`;
}

function sha256Hex(text) {
  return crypto.createHash('sha256').update(text, 'utf8').digest('hex');
}

function hmacBase64Url(secret, text) {
  return base64Url(crypto.createHmac('sha256', secret).update(text, 'utf8').digest());
}

function base64Url(value) {
  const buf = Buffer.isBuffer(value) ? value : Buffer.from(value, 'utf8');
  return buf.toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function timingSafeEqual(a, b) {
  const left = Buffer.from(a);
  const right = Buffer.from(b);
  return left.length === right.length && crypto.timingSafeEqual(left, right);
}

function httpError(statusCode, message) {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
}
