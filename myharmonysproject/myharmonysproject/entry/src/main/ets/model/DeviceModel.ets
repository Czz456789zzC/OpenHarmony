// 设备类型枚举
export enum DeviceType {
  LIGHT = 'light',
  AC = 'ac',
  DOOR_LOCK = 'door_lock',
  TEMP_SENSOR = 'temp_sensor',
  HUMIDITY_SENSOR = 'humidity_sensor',
  HUMAN_SENSOR = 'human_sensor',
  CURTAIN = 'curtain',
  OUTLET = 'outlet',
  CAMERA = 'camera'
}

// 设备状态
export enum DeviceStatus {
  ONLINE = 'online',
  OFFLINE = 'offline',
  RUNNING = 'running',
  ERROR = 'error'
}

// 空调品牌
export enum AcBrand {
  GREE = 'gree',
  HAIER = 'haier',
  MIDEA = 'midea'
}

// 空调模式
export enum AcMode {
  COOL = 'cool',
  HEAT = 'heat',
  FAN = 'fan',
  AUTO = 'auto',
  DEHUMIDIFY = 'dehumidify'
}

// 设备基类
export class DeviceInfo {
  id: string = '';
  name: string = '';
  type: DeviceType = DeviceType.LIGHT;
  room: string = '';
  status: DeviceStatus = DeviceStatus.OFFLINE;
  isOn: boolean = false;
  icon: string = '';
  value: number = 0;
  unit: string = '';
  brand: string = '';
  model: string = '';
  createTime: number = 0;
}

// 灯光设备
export class LightDevice extends DeviceInfo {
  brightness: number = 50;
  colorTemp: number = 4000;
  humanSensorEnabled: boolean = false;
}

// 空调设备
export class AcDevice extends DeviceInfo {
  targetTemp: number = 25;
  currentTemp: number = 26;
  currentHumidity: number = 55;
  mode: AcMode = AcMode.COOL;
  fanSpeed: number = 2;
  brand: string = AcBrand.GREE;
}

// 门禁设备
export class DoorDevice extends DeviceInfo {
  isLocked: boolean = true;
  autoLockEnabled: boolean = true;
  autoLockDelay: number = 30;
  lastAccessTime: string = '';
}

// 传感器设备
export class SensorDevice extends DeviceInfo {
  currentValue: number = 0;
  minValue: number = 0;
  maxValue: number = 100;
  alertThreshold: number = 0;
}

// 传感器数据记录
export class SensorRecord {
  id: number = 0;
  deviceId: string = '';
  value: number = 0;
  unit: string = '';
  timestamp: number = 0;
}

// 门禁日志
export class AccessLog {
  id: number = 0;
  time: string = '';
  action: string = '';
  method: string = '';
  status: string = '';
}

// 设备联动规则
export class LinkageRule {
  id: string = '';
  name: string = '';
  trigger: string = '';
  condition: string = '';
  action: string = '';
  enabled: boolean = true;
}
