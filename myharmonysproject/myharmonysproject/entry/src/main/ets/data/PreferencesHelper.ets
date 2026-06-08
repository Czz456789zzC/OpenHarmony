import preferences from '@ohos.data.preferences';
import { DeviceInfo, DeviceType, DeviceStatus } from '../model/DeviceModel';

const STORE_NAME = 'harmonys_prefs';

export interface CloudAccountInfo {
  accountName: string;
  iamUserName: string;
}

export interface AKSKInfo {
  ak: string;
  sk: string;
}

export class PreferencesHelper {
  private static instance: PreferencesHelper;
  private prefs: preferences.Preferences | null = null;
  private context: Context | null = null;

  static getInstance(): PreferencesHelper {
    if (!PreferencesHelper.instance) {
      PreferencesHelper.instance = new PreferencesHelper();
    }
    return PreferencesHelper.instance;
  }

  async init(context: Context): Promise<void> {
    this.context = context;
    this.prefs = await preferences.getPreferences(context, STORE_NAME);
  }

  // 保存用户登录状态
  async saveLoginState(token: string): Promise<void> {
    if (this.prefs) {
      await this.prefs.put('login_token', token);
      await this.prefs.put('is_logged_in', true);
      await this.prefs.flush();
    }
  }

  async saveSecureBackendToken(token: string): Promise<void> {
    if (this.prefs) {
      await this.prefs.put('secure_backend_token', token);
      await this.prefs.put('is_logged_in', true);
      await this.prefs.flush();
    }
  }

  async getSecureBackendToken(): Promise<string> {
    if (this.prefs) {
      return await this.prefs.get('secure_backend_token', '') as string;
    }
    return '';
  }

  async clearSecureBackendToken(): Promise<void> {
    if (this.prefs) {
      await this.prefs.delete('secure_backend_token');
      await this.prefs.delete('is_logged_in');
      await this.prefs.flush();
    }
  }

  // 获取登录状态
  async getLoginState(): Promise<boolean> {
    if (this.prefs) {
      return await this.prefs.get('is_logged_in', false) as boolean;
    }
    return false;
  }
  
  // 保存登录状态（简化版）
  async saveIsLoggedIn(isLoggedIn: boolean): Promise<void> {
    if (this.prefs) {
      await this.prefs.put('is_logged_in', isLoggedIn);
      await this.prefs.flush();
    }
  }
  
  // 获取登录状态（简化版）
  async getIsLoggedIn(): Promise<boolean> {
    if (this.prefs) {
      return await this.prefs.get('is_logged_in', false) as boolean;
    }
    return false;
  }
  
  // 保存华为云Token及登录信息
  async saveCloudToken(token: string, accountName: string, iamUserName: string): Promise<void> {
    if (this.prefs) {
      await this.prefs.put('cloud_token', token);
      await this.prefs.put('cloud_account_name', accountName);
      await this.prefs.put('cloud_iam_user_name', iamUserName);
      await this.prefs.put('cloud_token_time', Date.now());
      await this.prefs.flush();
    }
  }
  
  // 获取华为云Token
  async getCloudToken(): Promise<string> {
    if (this.prefs) {
      return await this.prefs.get('cloud_token', '') as string;
    }
    return '';
  }
  
  // 获取华为云账号信息
  async getCloudAccountInfo(): Promise<CloudAccountInfo> {
    if (this.prefs) {
      const accountName = await this.prefs.get('cloud_account_name', '') as string;
      const iamUserName = await this.prefs.get('cloud_iam_user_name', '') as string;
      const result: CloudAccountInfo = { accountName, iamUserName };
      return result;
    }
    const emptyResult: CloudAccountInfo = { accountName: '', iamUserName: '' };
    return emptyResult;
  }
  
  // 清除华为云登录状态
  async clearCloudLoginState(): Promise<void> {
    if (this.prefs) {
      await this.prefs.delete('cloud_token');
      await this.prefs.delete('cloud_account_name');
      await this.prefs.delete('cloud_iam_user_name');
      await this.prefs.delete('cloud_token_time');
      await this.prefs.delete('is_logged_in');
      await this.prefs.delete('login_token');
      await this.prefs.flush();
    }
  }
  
  // 保存AK/SK认证信息
  async saveAKSK(ak: string, sk: string): Promise<void> {
    if (this.prefs) {
      await this.prefs.put('cloud_ak', ak);
      await this.prefs.put('cloud_sk', sk);
      await this.prefs.put('is_logged_in', true);
      await this.prefs.flush();
    }
  }
  
  // 获取AK/SK认证信息
  async getAKSK(): Promise<AKSKInfo> {
    if (this.prefs) {
      const ak = await this.prefs.get('cloud_ak', '') as string;
      const sk = await this.prefs.get('cloud_sk', '') as string;
      const result: AKSKInfo = { ak, sk };
      return result;
    }
    const emptyResult: AKSKInfo = { ak: '', sk: '' };
    return emptyResult;
  }
  
  // 清除AK/SK认证信息
  async clearAKSK(): Promise<void> {
    if (this.prefs) {
      await this.prefs.delete('cloud_ak');
      await this.prefs.delete('cloud_sk');
      await this.prefs.delete('is_logged_in');
      await this.prefs.flush();
    }
  }

  // 保存设备列表
  async saveDeviceList(devices: DeviceInfo[]): Promise<void> {
    if (this.prefs) {
      let jsonStr = JSON.stringify(devices);
      await this.prefs.put('device_list', jsonStr);
      await this.prefs.flush();
    }
  }

  // 获取设备列表
  async getDeviceList(): Promise<DeviceInfo[]> {
    if (this.prefs) {
      let jsonStr = await this.prefs.get('device_list', '[]') as string;
      return JSON.parse(jsonStr) as DeviceInfo[];
    }
    return [];
  }

  // 保存场景配置
  async saveSceneConfig(sceneId: string, config: string): Promise<void> {
    if (this.prefs) {
      await this.prefs.put('scene_' + sceneId, config);
      await this.prefs.flush();
    }
  }

  // 获取场景配置
  async getSceneConfig(sceneId: string): Promise<string> {
    if (this.prefs) {
      return await this.prefs.get('scene_' + sceneId, '') as string;
    }
    return '';
  }

  // 保存用户设置
  async saveSetting(key: string, value: string): Promise<void> {
    if (this.prefs) {
      await this.prefs.put('setting_' + key, value);
      await this.prefs.flush();
    }
  }

  // 获取用户设置
  async getSetting(key: string, defaultValue: string): Promise<string> {
    if (this.prefs) {
      return await this.prefs.get('setting_' + key, defaultValue) as string;
    }
    return defaultValue;
  }

  // 获取默认设备列表（首次启动用）
  getDefaultDevices(): DeviceInfo[] {
    return [
      { id: 'light_living', name: '客厅主灯', type: DeviceType.LIGHT, room: '客厅', status: DeviceStatus.ONLINE, isOn: true, icon: 'light', value: 80, unit: '%', brand: '', model: '', createTime: Date.now() },
      { id: 'light_bedroom', name: '主卧顶灯', type: DeviceType.LIGHT, room: '主卧', status: DeviceStatus.ONLINE, isOn: true, icon: 'light', value: 50, unit: '%', brand: '', model: '', createTime: Date.now() },
      { id: 'light_kitchen', name: '厨房灯', type: DeviceType.LIGHT, room: '厨房', status: DeviceStatus.ONLINE, isOn: true, icon: 'light', value: 90, unit: '%', brand: '', model: '', createTime: Date.now() },
      { id: 'light_corridor', name: '走廊灯', type: DeviceType.LIGHT, room: '走廊', status: DeviceStatus.ONLINE, isOn: true, icon: 'light', value: 40, unit: '%', brand: '', model: '', createTime: Date.now() },
      { id: 'ac_living', name: '客厅空调', type: DeviceType.AC, room: '客厅', status: DeviceStatus.ONLINE, isOn: false, icon: 'ac', value: 25, unit: '°C', brand: 'gree', model: '', createTime: Date.now() },
      { id: 'ac_bedroom', name: '主卧空调', type: DeviceType.AC, room: '主卧', status: DeviceStatus.ONLINE, isOn: false, icon: 'ac', value: 24, unit: '°C', brand: 'midea', model: '', createTime: Date.now() },
      { id: 'door_main', name: '入户门禁', type: DeviceType.DOOR_LOCK, room: '入户门', status: DeviceStatus.ONLINE, isOn: true, icon: 'door', value: 1, unit: '', brand: '', model: '', createTime: Date.now() },
      { id: 'sensor_temp', name: '温湿度传感器', type: DeviceType.TEMP_SENSOR, room: '客厅', status: DeviceStatus.ONLINE, isOn: true, icon: 'sensor', value: 26.5, unit: '°C', brand: '', model: '', createTime: Date.now() },
      { id: 'sensor_human', name: '人体感应器', type: DeviceType.HUMAN_SENSOR, room: '走廊', status: DeviceStatus.ONLINE, isOn: true, icon: 'sensor', value: 0, unit: '', brand: '', model: '', createTime: Date.now() },
      { id: 'curtain_living', name: '客厅窗帘', type: DeviceType.CURTAIN, room: '客厅', status: DeviceStatus.OFFLINE, isOn: false, icon: 'curtain', value: 0, unit: '', brand: '', model: '', createTime: Date.now() },
      { id: 'outlet_tv', name: '电视插座', type: DeviceType.OUTLET, room: '客厅', status: DeviceStatus.OFFLINE, isOn: false, icon: 'outlet', value: 0, unit: '', brand: '', model: '', createTime: Date.now() },
      { id: 'camera_door', name: '门口摄像头', type: DeviceType.CAMERA, room: '入户门', status: DeviceStatus.OFFLINE, isOn: false, icon: 'camera', value: 0, unit: '', brand: '', model: '', createTime: Date.now() },
    ];
  }
}
