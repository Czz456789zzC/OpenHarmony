export class Colors {
  static PRIMARY: string = '#4A90D9';
  static PRIMARY_LIGHT: string = '#E8F0FE';
  static BACKGROUND: string = '#F0F2F5';
  static CARD_BG: string = '#FFFFFF';
  static TEXT_PRIMARY: string = '#1A1A2E';
  static TEXT_SECONDARY: string = '#666666';
  static TEXT_HINT: string = '#999999';
  static SUCCESS: string = '#52C41A';
  static WARNING: string = '#FAAD14';
  static DANGER: string = '#E94560';
  static LIGHT_ACCENT: string = '#F59E0B';
  static CLIMATE_ACCENT: string = '#06B6D4';
  static DOOR_ACCENT: string = '#8B5CF6';
  static SCENE_ACCENT: string = '#10B981';
  static DIVIDER: string = '#E8E8E8';
  static OFFLINE: string = '#CCCCCC';
}

export class DeviceIcons {
  static LIGHT_ON: string = 'ON';
  static LIGHT_OFF: string = 'OFF';
  static AC: string = 'AC';
  static DOOR_LOCKED: string = 'LOCK';
  static DOOR_UNLOCKED: string = 'OPEN';
  static SENSOR: string = 'SENSOR';
  static CURTAIN: string = 'CURTAIN';
  static OUTLET: string = 'OUTLET';
  static CAMERA: string = 'CAMERA';
  static HUMAN: string = 'HUMAN';
  static BACK: string = '<';
  static FORWARD: string = '>';
  static HOME: string = 'HOME';
  static SUN: string = 'SUN';
  static MOON: string = 'MOON';
  static LOCK: string = 'LOCK';
  static SHIELD: string = 'SAFE';
  static WIFI: string = 'NET';
  static TIMER: string = 'TIME';
  static ADD: string = '+';
  static DELETE: string = 'X';
  static SETTINGS: string = 'SET';
}

export class BrandNames {
  static GREE: string = 'Gree';
  static HAIER: string = 'Haier';
  static MIDEA: string = 'Midea';
}

export class Rooms {
  static ALL: string[] = ['客厅', '主卧', '次卧', '厨房', '走廊', '卫生间', '阳台', '入户门', '书房'];
}

export class IoTDAEnums {
  static LIGHT_STATUS_ON: string = 'ON';
  static LIGHT_STATUS_OFF: string = 'OFF';

  static DOOR_STATUS_LOCKED: string = 'LOCKED';
  static DOOR_STATUS_UNLOCKED: string = 'UNLOCKED';

  static AC_MODE_COOL: string = 'COOL';
  static AC_MODE_HEAT: string = 'HEAT';
  static AC_MODE_FAN: string = 'FAN';
  static AC_MODE_AUTO: string = 'AUTO';
  static AC_MODE_DRY: string = 'DRY';

  static AC_POWER_ON: string = 'ON';
  static AC_POWER_OFF: string = 'OFF';

  static AC_TEMP_MIN: number = 16;
  static AC_TEMP_MAX: number = 30;

  static SENSOR_HUMIDITY_MIN: number = 0;
  static SENSOR_HUMIDITY_MAX: number = 100;

  static SENSOR_TEMP_MIN: number = -40;
  static SENSOR_TEMP_MAX: number = 100;
}
