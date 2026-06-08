// 场景动作
export class SceneAction {
  deviceId: string = '';
  deviceType: string = '';
  action: string = '';  // 'on', 'off', 'lock', 'unlock', 'setTemp:25'
  value: number = 0;
}

// 场景模式
export class SceneMode {
  id: string = '';
  name: string = '';
  icon: string = '';
  description: string = '';
  isActive: boolean = false;
  actions: SceneAction[] = [];
}

// 预置场景
export class ScenePresets {
  static AWAY_MODE: string = 'away';
  static SLEEP_MODE: string = 'sleep';
  static HOME_MODE: string = 'home';
  static ENERGY_SAVE: string = 'energy_save';
}
