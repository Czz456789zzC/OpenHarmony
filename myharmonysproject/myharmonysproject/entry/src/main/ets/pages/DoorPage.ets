import router from '@ohos.router';
import prompt from '@ohos.prompt';
import { AccessLog } from '../model/DeviceModel';
import { DatabaseHelper } from '../data/DatabaseHelper';
import { PreferencesHelper } from '../data/PreferencesHelper';
import { Colors } from '../utils/Constants';
import { SecureBackendApi, DashboardStatus } from '../utils/SecureBackendApi';

@Entry
@Component
struct DoorPage {
  @State isLocked: boolean = true;
  @State autoLockEnabled: boolean = true;
  @State autoLockDelay: number = 30;
  @State showConfirm: boolean = false;
  @State pendingAction: string = '';
  @State accessLogs: AccessLog[] = [];
  @State cloudConnected: boolean = false;
  private dbHelper: DatabaseHelper = DatabaseHelper.getInstance();
  private prefsHelper: PreferencesHelper = PreferencesHelper.getInstance();
  private api: SecureBackendApi = SecureBackendApi.getInstance();

  async aboutToAppear(): Promise<void> {
    await this.prefsHelper.init(getContext(this));
    await this.dbHelper.init(getContext(this));
    this.accessLogs = await this.dbHelper.getAccessLogs(20);

    // 从持久化恢复门禁状态
    let savedLocked = await this.prefsHelper.getSetting('door_locked', 'true');
    this.isLocked = savedLocked === 'true';
    let savedAutoLock = await this.prefsHelper.getSetting('auto_lock', 'true');
    this.autoLockEnabled = savedAutoLock === 'true';
    let savedDelay = await this.prefsHelper.getSetting('auto_lock_delay', '30');
    this.autoLockDelay = parseInt(savedDelay);
    await this.refreshCloudState();
  }

  async refreshCloudState(): Promise<void> {
    try {
      const status: DashboardStatus = await this.api.getDashboardStatus();
      this.cloudConnected = status.connection.device;
      this.isLocked = status.door.status !== 'UNLOCKED';
      this.autoLockEnabled = status.door.autoLock;
      await this.saveLockState();
    } catch (err) {
      this.cloudConnected = false;
    }
  }

  async saveLockState(): Promise<void> {
    await this.prefsHelper.saveSetting('door_locked', this.isLocked ? 'true' : 'false');
  }

  async saveAutoLockSettings(): Promise<void> {
    await this.prefsHelper.saveSetting('auto_lock', this.autoLockEnabled ? 'true' : 'false');
    await this.prefsHelper.saveSetting('auto_lock_delay', this.autoLockDelay.toString());
  }

  toggleLock(): void {
    this.pendingAction = this.isLocked ? 'unlock' : 'lock';
    this.showConfirm = true;
  }

  async confirmAction(): Promise<void> {
    try {
      await this.api.setDoor(this.pendingAction === 'unlock' ? 'UNLOCKED' : 'LOCKED');
    } catch (err) {
      const error = err as Error;
      await this.addLog('门禁控制失败', '安全后端', 'failed');
      prompt.showToast({ message: `控制失败: ${error.message}` });
      this.showConfirm = false;
      this.pendingAction = '';
      return;
    }

    if (this.pendingAction === 'unlock') {
      this.isLocked = false;
      await this.saveLockState();
      await this.addLog('门禁已解锁', 'APP远程', 'success');
    } else {
      this.isLocked = true;
      await this.saveLockState();
      await this.addLog('门禁已上锁', 'APP远程', 'success');
    }
    this.showConfirm = false;
    this.pendingAction = '';
  }

  cancelAction(): void {
    this.showConfirm = false;
    this.pendingAction = '';
  }

  toggleAutoLock(): void {
    this.autoLockEnabled = !this.autoLockEnabled;
    this.saveAutoLockSettings();
  }

  onAutoLockDelayChange(value: number): void {
    this.autoLockDelay = value;
    this.saveAutoLockSettings();
  }

  async addLog(action: string, method: string, status: string): Promise<void> {
    let now = new Date();
    let timeStr = '今天 ' +
      now.getHours().toString().padStart(2, '0') + ':' +
      now.getMinutes().toString().padStart(2, '0');

    let log: AccessLog = {
      id: 0, time: timeStr, action: action, method: method, status: status
    };
    await this.dbHelper.insertAccessLog(log);

    let newLogs: AccessLog[] = [log];
    for (let l of this.accessLogs) {
      newLogs.push(l);
    }
    this.accessLogs = newLogs.slice(0, 20);
  }

  build() {
    Stack() {
      Column() {
        this.HeaderSection()

        Scroll() {
          Column() {
            this.LockStatusCard()
            this.QuickControls()
            this.AutoLockSetting()
            this.UnlockMethods()
            this.AccessLogSection()
            Blank().height(16)
          }
          .padding({ left: 14, right: 14 })
        }
        .scrollBar(BarState.Off)
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Colors.BACKGROUND)

      if (this.showConfirm) {
        this.ConfirmDialog()
      }
    }
  }

  @Builder
  HeaderSection() {
    Row() {
      Row() {
        Text('‹').fontSize(24).fontColor(Colors.TEXT_PRIMARY)
      }
      .width(36).height(36).borderRadius(18).backgroundColor(Colors.CARD_BG)
      .justifyContent(FlexAlign.Center)
      .onClick(() => { router.back(); })

      Text('智能门禁')
        .fontSize(20).fontWeight(600).fontColor(Colors.TEXT_PRIMARY)
        .margin({ left: 12 })
      Blank()

      Row() {
        Circle({ width: 8, height: 8 })
          .fill(this.isLocked ? Colors.DOOR_ACCENT : Colors.DANGER)
          .margin({ right: 4 })
        Text(this.isLocked ? '已上锁' : '已解锁')
          .fontSize(13)
          .fontColor(this.isLocked ? Colors.DOOR_ACCENT : Colors.DANGER)
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 48, bottom: 14 })
    .backgroundColor(Colors.CARD_BG)
  }

  @Builder
  LockStatusCard() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Circle({ width: 120, height: 120 })
          .fill(this.isLocked ? '#EDE9FE' : '#FFE4E6')
        Circle({ width: 150, height: 150 })
          .fillOpacity(0)
          .stroke(this.isLocked ? Colors.DOOR_ACCENT : Colors.DANGER)
          .strokeWidth(1.5)
          .opacity(0.3)
        Text(this.isLocked ? '🔒' : '🔓')
          .fontSize(48)
      }

      Text(this.isLocked ? '门禁已安全上锁' : '门禁已解锁')
        .fontSize(20).fontWeight(600).fontColor(Colors.TEXT_PRIMARY)
        .margin({ top: 16 })

      Text(this.isLocked ? '家用设备已安全保护' : '请注意及时上锁保障安全')
        .fontSize(13).fontColor(Colors.TEXT_HINT)
        .margin({ top: 4 })

      Button(this.isLocked ? '🔓 点击解锁门禁' : '🔒 点击上锁门禁')
        .fontSize(15).fontWeight(600).fontColor('#FFFFFF')
        .width('80%').height(46).borderRadius(23)
        .backgroundColor(this.isLocked ? Colors.DANGER : Colors.DOOR_ACCENT)
        .margin({ top: 18 })
        .onClick(() => { this.toggleLock(); })
    }
    .width('100%')
    .padding({ top: 22, bottom: 22 })
    .borderRadius(16)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 14 })
    .shadow({ radius: 6, color: '#10000000', offsetY: 2 })
  }

  @Builder
  QuickControls() {
    Row() {
      // 自动上锁
      Column() {
        Text('⏱').fontSize(24)
        Text('自动上锁').fontSize(12).fontWeight(500).fontColor(Colors.TEXT_PRIMARY).margin({ top: 8 })
        Text(this.autoLockEnabled ? '已启用' : '已禁用')
          .fontSize(11)
          .fontColor(this.autoLockEnabled ? Colors.SUCCESS : Colors.TEXT_HINT)
          .margin({ top: 4 })
      }
      .layoutWeight(1).height(100)
      .borderRadius(14).backgroundColor(this.autoLockEnabled ? '#E8F0FE' : Colors.CARD_BG)
      .justifyContent(FlexAlign.Center)
      .shadow({ radius: 4, color: '#08000000', offsetY: 1 })
      .onClick(() => { this.toggleAutoLock(); })

      Blank().width(8)

      // 远程控制
      Column() {
        Text('📶').fontSize(24)
        Text('远程控制').fontSize(12).fontWeight(500).fontColor(Colors.TEXT_PRIMARY).margin({ top: 8 })
        Text(this.cloudConnected ? '已连接' : '未连接')
          .fontSize(11).fontColor(this.cloudConnected ? Colors.SUCCESS : Colors.WARNING).margin({ top: 4 })
      }
      .layoutWeight(1).height(100)
      .borderRadius(14).backgroundColor(this.cloudConnected ? '#F0FDF4' : Colors.CARD_BG)
      .justifyContent(FlexAlign.Center)
      .shadow({ radius: 4, color: '#08000000', offsetY: 1 })

      Blank().width(8)

      // 安全状态
      Column() {
        Text('🛡').fontSize(24)
        Text('安全状态').fontSize(12).fontWeight(500).fontColor(Colors.TEXT_PRIMARY).margin({ top: 8 })
        Text(this.isLocked ? '正常' : '注意')
          .fontSize(11)
          .fontColor(this.isLocked ? Colors.SUCCESS : Colors.DANGER)
          .margin({ top: 4 })
      }
      .layoutWeight(1).height(100)
      .borderRadius(14).backgroundColor(this.isLocked ? '#F0FDF4' : '#FFE4E6')
      .justifyContent(FlexAlign.Center)
      .shadow({ radius: 4, color: '#08000000', offsetY: 1 })
    }
    .width('100%')
    .margin({ top: 12 })
  }

  @Builder
  AutoLockSetting() {
    Column() {
      Row() {
        Text('自动上锁设置')
          .fontSize(14).fontWeight(500).fontColor(Colors.TEXT_PRIMARY)
        Blank()
        // 自定义开关替代 Toggle
        Row() {
        }
        .width(46).height(28)
        .borderRadius(14)
        .backgroundColor(this.autoLockEnabled ? Colors.PRIMARY : '#CCCCCC')
        .justifyContent(this.autoLockEnabled ? FlexAlign.End : FlexAlign.Start)
        .padding({ left: 2, right: 2 })
        .onClick(() => { this.toggleAutoLock(); })
      }
      .width('100%')
      .margin({ bottom: 8 })

      Row() {
        Text('延迟: ' + this.autoLockDelay.toFixed(0) + '秒')
          .fontSize(13).fontColor(this.autoLockEnabled ? Colors.TEXT_SECONDARY : Colors.TEXT_HINT)
        Slider({
          value: this.autoLockDelay,
          min: 15, max: 120, step: 5,
          style: SliderStyle.InSet
        })
          .blockColor(this.autoLockEnabled ? Colors.PRIMARY : Colors.OFFLINE)
          .trackColor('#E0E8F0')
          .selectedColor(this.autoLockEnabled ? Colors.PRIMARY : Colors.OFFLINE)
          .layoutWeight(1)
          .margin({ left: 8, right: 8 })
          .enabled(this.autoLockEnabled)
          .onChange((value: number) => { this.onAutoLockDelayChange(value); })
        Text('120s').fontSize(11).fontColor(Colors.TEXT_HINT)
      }
      .width('100%')
    }
    .width('100%')
    .padding(18)
    .borderRadius(16)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 6, color: '#10000000', offsetY: 2 })
  }

  @Builder
  UnlockMethods() {
    Column() {
      Text('开锁方式')
        .fontSize(14).fontWeight(500).fontColor(Colors.TEXT_PRIMARY)
        .width('100%').margin({ bottom: 12 })
      Row() {
        this.MethodItem('指纹', Colors.DOOR_ACCENT)
        this.MethodItem('密码', Colors.CLIMATE_ACCENT)
        this.MethodItem('NFC', Colors.SUCCESS)
        this.MethodItem('远程', Colors.LIGHT_ACCENT)
      }
      .width('100%')
    }
    .width('100%')
    .padding(18)
    .borderRadius(16)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 6, color: '#10000000', offsetY: 2 })
  }

  @Builder
  MethodItem(label: string, color: string) {
    Column() {
      Circle({ width: 36, height: 36 })
        .fill(color + '20')
        .margin({ bottom: 6 })
      Text(label).fontSize(12).fontColor(Colors.TEXT_SECONDARY)
    }
    .layoutWeight(1).alignItems(HorizontalAlign.Center)
  }

  @Builder
  AccessLogSection() {
    Column() {
      Row() {
        Text('门禁记录')
          .fontSize(14).fontWeight(500).fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text('最近20条').fontSize(11).fontColor(Colors.TEXT_HINT)
      }
      .width('100%').margin({ bottom: 10 })

      ForEach(this.accessLogs.slice(0, 10), (log: AccessLog, index: number) => {
        Row() {
          Circle({ width: 8, height: 8 })
            .fill(log.status === 'success' ? Colors.SUCCESS : Colors.DANGER)
            .margin({ right: 10 })
          Column() {
            Text(log.action).fontSize(13).fontWeight(500).fontColor(Colors.TEXT_PRIMARY)
            Text(log.method).fontSize(11).fontColor(Colors.TEXT_HINT).margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Text(log.time).fontSize(11).fontColor(Colors.TEXT_HINT)
        }
        .width('100%')
        .padding({ top: 10, bottom: 10 })
        .border({ width: { bottom: 0.5 }, color: Colors.DIVIDER })
      }, (log: AccessLog, index: number) => index.toString())
    }
    .width('100%')
    .padding(18)
    .borderRadius(16)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 6, color: '#10000000', offsetY: 2 })
  }

  @Builder
  ConfirmDialog() {
    Column() {
      Column() {
        Text(this.pendingAction === 'unlock' ? '确认解锁门禁？' : '确认上锁门禁？')
          .fontSize(18).fontWeight(600).fontColor(Colors.TEXT_PRIMARY).margin({ bottom: 6 })
        Text(this.pendingAction === 'unlock' ? '解锁后门禁将处于开启状态' : '上锁后需通过验证才能进入')
          .fontSize(13).fontColor(Colors.TEXT_HINT).margin({ bottom: 20 })

        Row() {
          Text('取消')
            .fontSize(15).fontColor(Colors.TEXT_SECONDARY)
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .borderRadius(22).backgroundColor('#F5F5F5')
            .onClick(() => { this.cancelAction(); })
          Blank().width(12)
          Text('确认' + (this.pendingAction === 'unlock' ? '解锁' : '上锁'))
            .fontSize(15).fontWeight(600).fontColor('#FFFFFF')
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .borderRadius(22)
            .backgroundColor(this.pendingAction === 'unlock' ? Colors.DANGER : Colors.DOOR_ACCENT)
            .onClick(() => { this.confirmAction(); })
        }
        .width('100%')
      }
      .width('80%').padding(24).borderRadius(18)
      .backgroundColor(Colors.CARD_BG)
      .shadow({ radius: 20, color: '#40000000', offsetY: 6 })
    }
    .width('100%').height('100%')
    .backgroundColor('#60000000')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.cancelAction(); })
  }
}
