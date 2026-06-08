import http from '@ohos.net.http';

export class SecureBackendConfig {
  static BASE_URL: string = 'http://127.0.0.1:8787';
  static TOKEN_KEY: string = 'secure_backend_token';
  static CONNECT_TIMEOUT: number = 10000;
  static READ_TIMEOUT: number = 10000;
}

export interface BackendResponse {
  ok: boolean;
  token?: string;
  expiresIn?: number;
  data?: Object;
  error?: string;
}

export class DashboardBackendResponse {
  ok: boolean = false;
  data: DashboardStatus = new DashboardStatus();
  error: string = '';
}

export class DashboardConnection {
  backend: boolean = false;
  iotda: boolean = false;
  device: boolean = false;
  summary: string = '';
  checkedAt: string = '';
}

export class DashboardDevice {
  id: string = '';
  name: string = '';
  status: string = '';
  productName: string = '';
  onlineDevices: number = 0;
  totalDevices: number = 0;
}

export class DashboardEnvironment {
  temperature: number = 26.5;
  humidity: number = 55;
  humanDetected: boolean = true;
}

export class DashboardLight {
  status: string = 'OFF';
  room: string = '客厅';
  humanSensorEnabled: boolean = true;
}

export class DashboardAC {
  power: string = 'OFF';
  mode: string = 'COOL';
  temperature: number = 24;
  humidityTarget: number = 55;
  brand: string = 'Gree';
}

export class DashboardDoor {
  status: string = 'LOCKED';
  autoLock: boolean = true;
}

export class DashboardStatus {
  connection: DashboardConnection = new DashboardConnection();
  device: DashboardDevice = new DashboardDevice();
  environment: DashboardEnvironment = new DashboardEnvironment();
  light: DashboardLight = new DashboardLight();
  ac: DashboardAC = new DashboardAC();
  door: DashboardDoor = new DashboardDoor();
}

export class JsonBody {
}

export class LoginRequestBody extends JsonBody {
  username: string;
  password: string;

  constructor(username: string, password: string) {
    super();
    this.username = username;
    this.password = password;
  }
}

export class StatusRequestBody extends JsonBody {
  status: string;

  constructor(status: string) {
    super();
    this.status = status;
  }
}

export class SceneRequestBody extends JsonBody {
  scene: string;

  constructor(scene: string) {
    super();
    this.scene = scene;
  }
}

export class BackendRequestHeaders {
  'Content-Type': string = 'application/json';
  XClientTime: string = '';
  'Authorization'?: string;

  constructor(clientTime: string, authorization?: string) {
    this.XClientTime = clientTime;
    if (authorization) {
      this.Authorization = authorization;
    }
  }
}

export class ACControlParams extends JsonBody {
  power: string;
  mode: string;
  temperature: number;
  humidityTarget: number;
  brand: string;

  constructor(power: string, mode: string, temperature: number, humidityTarget: number = 55, brand: string = 'Gree') {
    super();
    this.power = power;
    this.mode = mode;
    this.temperature = temperature;
    this.humidityTarget = humidityTarget;
    this.brand = brand;
  }
}

export class EmptyBackendData {
}

export class SecureBackendApi {
  private static instance: SecureBackendApi;
  private token: string = '';

  static getInstance(): SecureBackendApi {
    if (!SecureBackendApi.instance) {
      SecureBackendApi.instance = new SecureBackendApi();
    }
    return SecureBackendApi.instance;
  }

  setToken(token: string): void {
    this.token = token;
  }

  getToken(): string {
    return this.token;
  }

  isLoggedIn(): boolean {
    return this.token.length > 0;
  }

  clearToken(): void {
    this.token = '';
  }

  async login(username: string, password: string): Promise<string> {
    const body: LoginRequestBody = new LoginRequestBody(username, password);
    const result = await this.request('/login', 'POST', body, false);
    if (!result.token) {
      throw new Error('Backend token missing');
    }
    this.token = result.token;
    return result.token;
  }

  async listDevices(): Promise<Object> {
    const result = await this.request('/devices', 'GET');
    return result.data || new EmptyBackendData();
  }

  async getShadow(deviceId: string): Promise<Object> {
    const result = await this.request(`/devices/${deviceId}/shadow`, 'GET');
    return result.data || new EmptyBackendData();
  }

  async setLight(status: string): Promise<Object> {
    const body: StatusRequestBody = new StatusRequestBody(status);
    const result = await this.request('/light/set', 'POST', body);
    return result.data || new EmptyBackendData();
  }

  async setDoor(status: string): Promise<Object> {
    const body: StatusRequestBody = new StatusRequestBody(status);
    const result = await this.request('/door/set', 'POST', body);
    return result.data || new EmptyBackendData();
  }

  async setAC(params: ACControlParams): Promise<Object> {
    const result = await this.request('/ac/set', 'POST', params);
    return result.data || new EmptyBackendData();
  }

  async applyScene(scene: string): Promise<Object> {
    const body: SceneRequestBody = new SceneRequestBody(scene);
    const result = await this.request('/scene/apply', 'POST', body);
    return result.data || new EmptyBackendData();
  }

  async getAudit(): Promise<Object> {
    const result = await this.request('/security/audit', 'GET');
    return result.data || new EmptyBackendData();
  }

  async getDashboardStatus(): Promise<DashboardStatus> {
    const raw = await this.requestRaw('/dashboard/status', 'GET');
    const parsed = JSON.parse(raw) as DashboardBackendResponse;
    if (!parsed.ok) {
      throw new Error(parsed.error || '后端状态接口返回失败');
    }
    return this.toDashboardStatus(parsed.data);
  }

  async checkBackend(): Promise<boolean> {
    try {
      await this.request('/health/backend', 'GET', undefined, false);
      return true;
    } catch (err) {
      return false;
    }
  }

  async checkIoTDA(): Promise<boolean> {
    try {
      await this.request('/health/iotda', 'GET');
      return true;
    } catch (err) {
      return false;
    }
  }

  async checkDevice(): Promise<boolean> {
    try {
      await this.request('/health/device', 'GET');
      return true;
    } catch (err) {
      return false;
    }
  }

  private async requestRaw(path: string, method: string, body?: JsonBody, requireAuth: boolean = true): Promise<string> {
    const httpRequest = http.createHttp();
    try {
      let authorization: string | undefined = undefined;
      if (requireAuth) {
        if (!this.token) {
          throw new Error('未登录安全后端');
        }
        authorization = `Bearer ${this.token}`;
      }
      const headers: BackendRequestHeaders = new BackendRequestHeaders(Date.now().toString(), authorization);

      const options: http.HttpRequestOptions = {
        method: method === 'GET' ? http.RequestMethod.GET : http.RequestMethod.POST,
        header: headers,
        connectTimeout: SecureBackendConfig.CONNECT_TIMEOUT,
        readTimeout: SecureBackendConfig.READ_TIMEOUT,
        expectDataType: http.HttpDataType.STRING
      };

      if (body && method !== 'GET') {
        options.extraData = JSON.stringify(body);
      }

      const response = await httpRequest.request(`${SecureBackendConfig.BASE_URL}${path}`, options);
      const raw = response.result as string;
      console.info('[Harmonys后端] ' + method + ' ' + path + ' HTTP=' + response.responseCode.toString() + ' BODY=' + raw.substring(0, 220));
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(`HTTP ${response.responseCode}: ${raw}`);
      }
      return raw;
    } finally {
      httpRequest.destroy();
    }
  }

  private async request(path: string, method: string, body?: JsonBody, requireAuth: boolean = true): Promise<BackendResponse> {
    const raw = await this.requestRaw(path, method, body, requireAuth);
      let parsed: BackendResponse = JSON.parse(raw) as BackendResponse;
      if (!parsed.ok) {
        throw new Error(parsed.error || `后端接口返回失败: ${raw}`);
      }
      return parsed;
  }

  private toDashboardStatus(parsed: DashboardStatus): DashboardStatus {
    const status: DashboardStatus = new DashboardStatus();

    status.connection.backend = parsed.connection.backend;
    status.connection.iotda = parsed.connection.iotda;
    status.connection.device = parsed.connection.device;
    status.connection.summary = parsed.connection.summary;
    status.connection.checkedAt = parsed.connection.checkedAt;

    status.device.id = parsed.device.id;
    status.device.name = parsed.device.name;
    status.device.status = parsed.device.status;
    status.device.productName = parsed.device.productName;
    status.device.onlineDevices = parsed.device.onlineDevices;
    status.device.totalDevices = parsed.device.totalDevices;

    status.environment.temperature = parsed.environment.temperature;
    status.environment.humidity = parsed.environment.humidity;
    status.environment.humanDetected = parsed.environment.humanDetected;

    status.light.status = parsed.light.status;
    status.light.room = parsed.light.room;
    status.light.humanSensorEnabled = parsed.light.humanSensorEnabled;

    status.ac.power = parsed.ac.power;
    status.ac.mode = parsed.ac.mode;
    status.ac.temperature = parsed.ac.temperature;
    status.ac.humidityTarget = parsed.ac.humidityTarget;
    status.ac.brand = parsed.ac.brand;

    status.door.status = parsed.door.status;
    status.door.autoLock = parsed.door.autoLock;

    return status;
  }
}
