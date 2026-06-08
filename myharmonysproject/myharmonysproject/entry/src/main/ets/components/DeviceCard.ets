import { DeviceInfo, DeviceType, DeviceStatus } from '../model/DeviceModel';
import { Colors, DeviceIcons } from '../utils/Constants';

@Component
export struct DeviceCard {
  @Prop device: DeviceInfo = new DeviceInfo();
  onToggle?: (device: DeviceInfo) => void;
  onLongPress?: (device: DeviceInfo) => void;

  build() {
    Row() {
      // 设备图标
      Row() {
        Text(this.getDeviceIcon())
          .fontSize(28)
      }
      .width(48)
      .height(48)
      .borderRadius(14)
      .backgroundColor(this.getBgColor())
      .justifyContent(FlexAlign.Center)

      // 设备信息
      Column() {
        Text(this.device.name)
          .fontSize(15)
          .fontWeight(500)
          .fontColor(Colors.TEXT_PRIMARY)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row() {
          Text(this.device.room)
            .fontSize(12)
            .fontColor(Colors.TEXT_HINT)
          Text(' · ')
            .fontSize(12)
            .fontColor(Colors.DIVIDER)
          Circle({ width: 6, height: 6 })
            .fill(this.device.status === DeviceStatus.ONLINE ? Colors.SUCCESS : Colors.OFFLINE)
            .margin({ right: 2 })
          Text(this.device.status === DeviceStatus.ONLINE ? '在线' : '离线')
            .fontSize(12)
            .fontColor(this.device.status === DeviceStatus.ONLINE ? Colors.SUCCESS : Colors.OFFLINE)
        }
        .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
      .layoutWeight(1)

      // 状态值
      if (this.device.type === DeviceType.TEMP_SENSOR || this.device.type === DeviceType.HUMIDITY_SENSOR) {
        Column() {
          Text(this.device.value.toFixed(1))
            .fontSize(22)
            .fontWeight(600)
            .fontColor(this.getAccentColor())
          Text(this.device.unit)
            .fontSize(11)
            .fontColor(Colors.TEXT_HINT)
        }
        .alignItems(HorizontalAlign.Center)
        .margin({ right: 8 })
      }

      // 开关（灯光、空调、插座）- 自定义开关替代Toggle确保状态同步
      if (this.isToggleable()) {
        Row() {
        }
        .width(46).height(28)
        .borderRadius(14)
        .backgroundColor(this.device.isOn ? this.getAccentColor() : '#CCCCCC')
        .justifyContent(this.device.isOn ? FlexAlign.End : FlexAlign.Start)
        .padding({ left: 2, right: 2 })
        .margin({ right: 4 })
        .onClick(() => {
          if (this.onToggle) {
            this.device.isOn = !this.device.isOn;
            this.onToggle(this.device);
          }
        })
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ bottom: 10 })
    .shadow({
      radius: 4,
      color: '#08000000',
      offsetY: 1
    })
    .gesture(
      LongPressGesture().onAction(() => {
        if (this.onLongPress) {
          this.onLongPress(this.device);
        }
      })
    )
  }

  getDeviceIcon(): string {
    switch (this.device.type) {
      case DeviceType.LIGHT:
        return this.device.isOn ? DeviceIcons.LIGHT_ON : DeviceIcons.LIGHT_OFF;
      case DeviceType.AC:
        return DeviceIcons.AC;
      case DeviceType.DOOR_LOCK:
        return this.device.isOn ? DeviceIcons.DOOR_LOCKED : DeviceIcons.DOOR_UNLOCKED;
      case DeviceType.TEMP_SENSOR:
      case DeviceType.HUMIDITY_SENSOR:
        return DeviceIcons.SENSOR;
      case DeviceType.CURTAIN:
        return DeviceIcons.CURTAIN;
      case DeviceType.OUTLET:
        return DeviceIcons.OUTLET;
      case DeviceType.CAMERA:
        return DeviceIcons.CAMERA;
      case DeviceType.HUMAN_SENSOR:
        return DeviceIcons.HUMAN;
      default:
        return DeviceIcons.SENSOR;
    }
  }

  getBgColor(): string {
    if (this.device.status !== DeviceStatus.ONLINE) return '#F5F5F5';
    switch (this.device.type) {
      case DeviceType.LIGHT: return '#FEF3C7';
      case DeviceType.AC: return '#CFFAFE';
      case DeviceType.DOOR_LOCK: return '#EDE9FE';
      case DeviceType.TEMP_SENSOR:
      case DeviceType.HUMIDITY_SENSOR: return '#DCFCE7';
      case DeviceType.CURTAIN: return '#FCE7F3';
      case DeviceType.OUTLET: return '#E0F2FE';
      case DeviceType.CAMERA: return '#F3E8FF';
      default: return Colors.PRIMARY_LIGHT;
    }
  }

  getAccentColor(): string {
    switch (this.device.type) {
      case DeviceType.LIGHT: return Colors.LIGHT_ACCENT;
      case DeviceType.AC: return Colors.CLIMATE_ACCENT;
      case DeviceType.DOOR_LOCK: return Colors.DOOR_ACCENT;
      case DeviceType.TEMP_SENSOR:
      case DeviceType.HUMIDITY_SENSOR: return Colors.SUCCESS;
      default: return Colors.PRIMARY;
    }
  }

  isToggleable(): boolean {
    return this.device.type === DeviceType.LIGHT ||
      this.device.type === DeviceType.AC ||
      this.device.type === DeviceType.OUTLET ||
      this.device.type === DeviceType.CURTAIN;
  }
}
