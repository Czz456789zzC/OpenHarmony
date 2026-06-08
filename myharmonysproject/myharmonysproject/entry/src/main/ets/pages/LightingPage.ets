import router from '@ohos.router';
import prompt from '@ohos.prompt';
import { DeviceInfo, DeviceType, DeviceStatus } from '../model/DeviceModel';
import { PreferencesHelper } from '../data/PreferencesHelper';
import { Colors, IoTDAEnums } from '../utils/Constants';
import { SecureBackendApi, DashboardStatus } from '../utils/SecureBackendApi';

class LightItem {
  id: string = '';
  name: string = '';
  room: string = '';
  isOn: boolean = false;
  brightness: number = 50;
  humanSensorEnabled: boolean = false;
}

@Entry
@Component
struct LightingPage {
  @State lights: LightItem[] = [];
  @State allLightsOn: boolean = true;
  @State sensorActiveCount: number = 0;
  @State pressedToggleIndex: number = -1;
  @State isLoading: boolean = false;
  @State cloudConnected: boolean = false;
  private prefsHelper: PreferencesHelper = PreferencesHelper.getInstance();
  private api: SecureBackendApi = SecureBackendApi.getInstance();

  async aboutToAppear(): Promise<void> {
    await this.prefsHelper.init(getContext(this));
    let devices = await this.prefsHelper.getDeviceList();
    if (devices.length === 0) {
      devices = this.prefsHelper.getDefaultDevices();
    }

    let lightItems: LightItem[] = [];
    for (let d of devices) {
      if (d.type === DeviceType.LIGHT) {
        let item: LightItem = {
          id: d.id, name: d.name, room: d.room,
          isOn: d.isOn,
          brightness: d.value > 0 ? d.value : 50,
          humanSensorEnabled: (d.room === '客厅' || d.room === '走廊' || d.room === '主卧')
        };
        lightItems.push(item);
      }
    }
    if (lightItems.length === 0) {
      lightItems = this.getDefaultLights();
    }
    this.lights = lightItems;
    this.syncAllState();
    await this.refreshCloudState();
  }

  async refreshCloudState(): Promise<void> {
    try {
      const status: DashboardStatus = await this.api.getDashboardStatus();
      this.cloudConnected = status.connection.device;
      const cloudLightOn = status.light.status === IoTDAEnums.LIGHT_STATUS_ON;
      let newList: LightItem[] = [];
      for (let l of this.lights) {
        newList.push({
          id: l.id,
          name: l.name,
          room: l.room,
          isOn: cloudLightOn,
          brightness: cloudLightOn ? (l.brightness > 0 ? l.brightness : 50) : 0,
          humanSensorEnabled: status.light.humanSensorEnabled
        });
      }
      this.lights = newList;
      this.syncAllState();
    } catch (err) {
      this.cloudConnected = false;
    }
  }

  getDefaultLights(): LightItem[] {
    return [
      { id: 'light_1', name: '客厅主灯', room: '客厅', isOn: true, brightness: 80, humanSensorEnabled: true },
      { id: 'light_2', name: '客厅射灯', room: '客厅', isOn: false, brightness: 60, humanSensorEnabled: false },
      { id: 'light_3', name: '主卧顶灯', room: '主卧', isOn: true, brightness: 50, humanSensorEnabled: true },
      { id: 'light_4', name: '次卧顶灯', room: '次卧', isOn: false, brightness: 0, humanSensorEnabled: false },
      { id: 'light_5', name: '厨房灯', room: '厨房', isOn: true, brightness: 90, humanSensorEnabled: true },
      { id: 'light_6', name: '走廊灯', room: '走廊', isOn: true, brightness: 40, humanSensorEnabled: true },
      { id: 'light_7', name: '卫生间灯', room: '卫生间', isOn: false, brightness: 0, humanSensorEnabled: true },
      { id: 'light_8', name: '阳台灯', room: '阳台', isOn: false, brightness: 0, humanSensorEnabled: false }
    ];
  }

  syncAllState(): void {
    let sensorCount = 0;
    let anyOn = false;
    for (let l of this.lights) {
      if (l.humanSensorEnabled) sensorCount++;
      if (l.isOn) anyOn = true;
    }
    this.sensorActiveCount = sensorCount;
    this.allLightsOn = anyOn;
  }

  async toggleLight(index: number): Promise<void> {
    const light = this.lights[index];
    const newIsOn = !light.isOn;
    
    try {
      await this.api.setLight(newIsOn ? IoTDAEnums.LIGHT_STATUS_ON : IoTDAEnums.LIGHT_STATUS_OFF);
      
      let newList: LightItem[] = [];
      for (let i = 0; i < this.lights.length; i++) {
        if (i === index) {
          newList.push({
            id: this.lights[i].id, name: this.lights[i].name, room: this.lights[i].room,
            isOn: newIsOn,
            brightness: newIsOn ? 50 : 0,
            humanSensorEnabled: this.lights[i].humanSensorEnabled
          });
        } else {
          newList.push(this.lights[i]);
        }
      }
      this.lights = newList;
      this.syncAllState();
      
      prompt.showToast({ message: `${light.name}已${newIsOn ? '开启' : '关闭'}` });
    } catch (err) {
      prompt.showToast({ message: `控制失败: ${err.message}` });
    }
  }

  async toggleAllLights(): Promise<void> {
    let target = !this.allLightsOn;
    try {
      await this.api.setLight(target ? IoTDAEnums.LIGHT_STATUS_ON : IoTDAEnums.LIGHT_STATUS_OFF);
    } catch (err) {
      const error = err as Error;
      prompt.showToast({ message: `控制失败: ${error.message}` });
      return;
    }
    let newList: LightItem[] = [];
    for (let l of this.lights) {
      newList.push({
        id: l.id, name: l.name, room: l.room,
        isOn: target,
        brightness: target ? 50 : 0,
        humanSensorEnabled: l.humanSensorEnabled
      });
    }
    this.lights = newList;
    this.allLightsOn = target;
    this.syncAllState();
  }

  setBrightness(index: number, newValue: number): void {
    let newList: LightItem[] = [];
    for (let i = 0; i < this.lights.length; i++) {
      if (i === index) {
        newList.push({
          id: this.lights[i].id, name: this.lights[i].name, room: this.lights[i].room,
          isOn: newValue > 0,
          brightness: newValue,
          humanSensorEnabled: this.lights[i].humanSensorEnabled
        });
      } else {
        newList.push(this.lights[i]);
      }
    }
    this.lights = newList;
    this.syncAllState();
  }

  toggleSensor(index: number): void {
    let newList: LightItem[] = [];
    for (let i = 0; i < this.lights.length; i++) {
      if (i === index) {
        newList.push({
          id: this.lights[i].id, name: this.lights[i].name, room: this.lights[i].room,
          isOn: this.lights[i].isOn,
          brightness: this.lights[i].brightness,
          humanSensorEnabled: !this.lights[i].humanSensorEnabled
        });
      } else {
        newList.push(this.lights[i]);
      }
    }
    this.lights = newList;
    this.syncAllState();
  }

  activateNightMode(): void {
    let newList: LightItem[] = [];
    for (let l of this.lights) {
      newList.push({
        id: l.id, name: l.name, room: l.room,
        isOn: l.room === '走廊' || l.room === '卫生间',
        brightness: l.room === '走廊' ? 10 : (l.room === '卫生间' ? 20 : 0),
        humanSensorEnabled: l.room === '走廊' || l.room === '卫生间'
      });
    }
    this.lights = newList;
    this.syncAllState();
  }

  activeCount(): number {
    let count = 0;
    for (let l of this.lights) { if (l.isOn) count++; }
    return count;
  }

  build() {
    Column() {
      this.HeaderSection()
      this.SceneBar()

      Scroll() {
        Column() {
          ForEach(this.lights, (light: LightItem, index: number) => {
            this.LightCard(light, index)
          }, (light: LightItem, index: number) => `${light.id}_${light.isOn}_${light.brightness}_${light.humanSensorEnabled}`)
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

      Text('照明中心')
        .fontSize(20).fontWeight(600).fontColor(Colors.TEXT_PRIMARY)
        .margin({ left: 12 })
      Blank()
      Text(this.activeCount().toString() + '盏亮着')
        .fontSize(13).fontColor(this.cloudConnected ? Colors.SUCCESS : Colors.TEXT_HINT)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 48, bottom: 14 })
    .backgroundColor(Colors.CARD_BG)
  }

  @Builder
  SceneBar() {
    Row() {
      // 全部开启/关闭按钮
      Row() {
        Text(this.allLightsOn ? '☀' : '☾')
          .fontSize(20)
          .fontColor(this.allLightsOn ? Colors.LIGHT_ACCENT : Colors.TEXT_HINT)
        Text(' ')
          .fontSize(8)
        Text(this.allLightsOn ? '全部关闭' : '全部开启')
          .fontSize(12)
          .fontColor(this.allLightsOn ? '#B45309' : Colors.TEXT_SECONDARY)
      }
      .layoutWeight(1).height(44)
      .borderRadius(12)
      .backgroundColor(this.allLightsOn ? '#FEF3C7' : '#F0F0F0')
      .justifyContent(FlexAlign.Center)
      .onClick(() => { this.toggleAllLights(); })

      Blank().width(8)

      // 人体感应状态
      Row() {
        Text('🚶').fontSize(16)
        Text(' 感应×' + this.sensorActiveCount.toString())
          .fontSize(12)
          .fontColor(Colors.TEXT_SECONDARY)
      }
      .layoutWeight(1).height(44)
      .borderRadius(12)
      .backgroundColor(this.sensorActiveCount > 0 ? '#E8F0FE' : '#F0F0F0')
      .justifyContent(FlexAlign.Center)

      Blank().width(8)

      // 夜间模式
      Row() {
        Text('🌙').fontSize(16)
        Text(' 夜间')
          .fontSize(12)
          .fontColor(Colors.TEXT_SECONDARY)
      }
      .layoutWeight(1).height(44)
      .borderRadius(12)
      .backgroundColor('#EDE9FE')
      .justifyContent(FlexAlign.Center)
      .onClick(() => { this.activateNightMode(); })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 10, bottom: 4 })
  }

  @Builder
  LightCard(light: LightItem, index: number) {
    Column() {
      Row() {
        // 灯图标
        Text(light.isOn ? '💡' : '○')
          .fontSize(22)
          .fontColor(light.isOn ? Colors.LIGHT_ACCENT : Colors.OFFLINE)

        // 名称和房间
        Column() {
          Text(light.name)
            .fontSize(14).fontWeight(500).fontColor(Colors.TEXT_PRIMARY)
          Row() {
            Text(light.room)
              .fontSize(11).fontColor(Colors.TEXT_HINT)
            if (light.humanSensorEnabled) {
              Text(' · 人体感应')
                .fontSize(11).fontColor(Colors.PRIMARY)
            }
          }.margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 12 })
        .layoutWeight(1)

        // 人体感应开关
        Row() {
          Text('🚶')
            .fontSize(14)
            .fontColor(light.humanSensorEnabled ? '#FFFFFF' : Colors.TEXT_HINT)
        }
        .width(30).height(30).borderRadius(15)
        .backgroundColor(light.humanSensorEnabled ? Colors.PRIMARY : '#E8E8E8')
        .justifyContent(FlexAlign.Center)
        .margin({ right: 8 })
        .onClick(() => { this.toggleSensor(index); })

        // 自定义开关
        Row() {
          Row() {
          }
          .width(22).height(22)
          .borderRadius(11)
          .backgroundColor('#FFFFFF')
          .shadow({ radius: 2, color: '#40000000', offsetY: 1 })
        }
        .width(46).height(28)
        .borderRadius(14)
        .backgroundColor(light.isOn ? Colors.LIGHT_ACCENT : '#D1D5DB')
        .justifyContent(light.isOn ? FlexAlign.End : FlexAlign.Start)
        .alignItems(VerticalAlign.Center)
        .padding({ left: 3, right: 3 })
        .scale({ x: this.pressedToggleIndex === index ? 0.92 : 1.0, y: this.pressedToggleIndex === index ? 0.92 : 1.0 })
        .onClick(() => {
          this.pressedToggleIndex = index;
          this.toggleLight(index);
          setTimeout(() => { this.pressedToggleIndex = -1; }, 150);
        })
        .animation({ duration: 200, curve: Curve.EaseInOut })
      }
      .width('100%')

      // 亮度条（仅在开启时显示）
      if (light.isOn) {
        Row() {
          Text('○').fontSize(12).fontColor(Colors.TEXT_HINT)
          Slider({
            value: light.brightness,
            min: 1, max: 100, step: 1,
            style: SliderStyle.InSet
          })
            .blockColor(Colors.LIGHT_ACCENT)
            .trackColor('#FDE68A')
            .selectedColor(Colors.LIGHT_ACCENT)
            .layoutWeight(1)
            .margin({ left: 8, right: 8 })
            .onChange((value: number) => { this.setBrightness(index, value); })
          Text('☀').fontSize(12).fontColor(Colors.TEXT_HINT)
          Text(light.brightness.toFixed(0) + '%')
            .fontSize(12).fontColor(Colors.TEXT_SECONDARY).width(36).textAlign(TextAlign.End)
        }
        .width('100%')
        .margin({ top: 12, left: 34 })
      }
    }
    .width('100%')
    .padding({ left: 14, right: 10, top: 12, bottom: 12 })
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 8 })
    .shadow({ radius: 4, color: '#08000000', offsetY: 1 })
  }
}
