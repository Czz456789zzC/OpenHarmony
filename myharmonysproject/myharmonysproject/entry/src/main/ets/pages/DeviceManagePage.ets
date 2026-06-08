import router from '@ohos.router';
import { DeviceInfo, DeviceType, DeviceStatus } from '../model/DeviceModel';
import { PreferencesHelper } from '../data/PreferencesHelper';
import { Colors } from '../utils/Constants';

@Entry
@Component
struct DeviceManagePage {
  @State devices: DeviceInfo[] = [];
  @State showAddDialog: boolean = false;
  @State selectedType: DeviceType = DeviceType.LIGHT;
  @State newDeviceName: string = '';
  @State newDeviceRoom: string = '';
  @State showDeleteConfirm: boolean = false;
  @State deleteTarget: DeviceInfo | null = null;
  private prefsHelper: PreferencesHelper = PreferencesHelper.getInstance();
  private rooms: string[] = ['客厅', '主卧', '次卧', '厨房', '走廊', '卫生间', '阳台', '入户门', '书房'];
  private deviceTypes: Array<[DeviceType, string, string]> = [
    [DeviceType.LIGHT, '灯光', '💡'],
    [DeviceType.AC, '空调', '❄'],
    [DeviceType.DOOR_LOCK, '门禁', '🔒'],
    [DeviceType.TEMP_SENSOR, '温湿度传感器', '📡'],
    [DeviceType.HUMAN_SENSOR, '人体感应器', '🚶'],
    [DeviceType.CURTAIN, '窗帘', '🪟'],
    [DeviceType.OUTLET, '插座', '🔌'],
    [DeviceType.CAMERA, '摄像头', '📷']
  ];

  async aboutToAppear(): Promise<void> {
    await this.prefsHelper.init(getContext(this));
    this.devices = await this.prefsHelper.getDeviceList();
    if (this.devices.length === 0) {
      this.devices = this.prefsHelper.getDefaultDevices();
    }
  }

  async addDevice(): Promise<void> {
    if (this.newDeviceName.trim() === '') return;
    let newDevice: DeviceInfo = {
      id: this.selectedType + '_' + Date.now().toString(),
      name: this.newDeviceName.trim(),
      type: this.selectedType,
      room: this.newDeviceRoom || '未分配',
      status: DeviceStatus.ONLINE,
      isOn: false,
      icon: '',
      value: 0,
      unit: '',
      brand: '',
      model: '',
      createTime: Date.now()
    };

    let newDevices: DeviceInfo[] = [];
    for (let d of this.devices) {
      newDevices.push(d);
    }
    newDevices.push(newDevice);
    this.devices = newDevices;
    await this.prefsHelper.saveDeviceList(this.devices);

    this.showAddDialog = false;
    this.newDeviceName = '';
    this.newDeviceRoom = '';
  }

  async confirmDelete(): Promise<void> {
    if (!this.deleteTarget) return;
    let newDevices: DeviceInfo[] = [];
    for (let d of this.devices) {
      if (d.id !== this.deleteTarget.id) {
        newDevices.push(d);
      }
    }
    this.devices = newDevices;
    await this.prefsHelper.saveDeviceList(this.devices);
    this.showDeleteConfirm = false;
    this.deleteTarget = null;
  }

  getTypeName(type: DeviceType): string {
    for (let item of this.deviceTypes) {
      if (item[0] === type) return item[1];
    }
    return '未知';
  }

  getTypeIcon(type: DeviceType): string {
    for (let item of this.deviceTypes) {
      if (item[0] === type) return item[2];
    }
    return '📡';
  }

  build() {
    Stack() {
      Column() {
        // Header
        this.HeaderSection()

        // Device list
        Scroll() {
          Column() {
            Text('全部设备 (' + this.devices.length + ')')
              .fontSize(14)
              .fontWeight(600)
              .fontColor(Colors.TEXT_PRIMARY)
              .width('100%')
              .margin({ top: 12, bottom: 8 })

            ForEach(this.devices, (device: DeviceInfo) => {
              this.ManageDeviceItem(device)
            }, (device: DeviceInfo) => device.id)

            // 添加设备按钮
            Row() {
              Text('+')
                .fontSize(22)
                .fontColor(Colors.PRIMARY)
            }
            .width('100%')
            .height(52)
            .borderRadius(14)
            .backgroundColor(Colors.PRIMARY_LIGHT)
            .justifyContent(FlexAlign.Center)
            .margin({ top: 6 })
            .onClick(() => {
              this.showAddDialog = true;
            })

            Blank().height(100)
          }
          .padding({ left: 14, right: 14 })
        }
        .scrollBar(BarState.Off)
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Colors.BACKGROUND)

      // 添加设备弹窗
      if (this.showAddDialog) {
        this.AddDeviceDialog()
      }

      // 删除确认弹窗
      if (this.showDeleteConfirm) {
        this.DeleteConfirmDialog()
      }
    }
  }

  @Builder
  HeaderSection() {
    Row() {
      Row() {
        Text('‹')
          .fontSize(24)
          .fontColor(Colors.TEXT_PRIMARY)
      }
      .width(36)
      .height(36)
      .borderRadius(18)
      .backgroundColor(Colors.CARD_BG)
      .justifyContent(FlexAlign.Center)
      .onClick(() => { router.back(); })

      Text('设备管理')
        .fontSize(20)
        .fontWeight(600)
        .fontColor(Colors.TEXT_PRIMARY)
        .margin({ left: 12 })

      Blank()
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 48, bottom: 14 })
    .backgroundColor(Colors.CARD_BG)
  }

  @Builder
  ManageDeviceItem(device: DeviceInfo) {
    Row() {
      Text(this.getTypeIcon(device.type))
        .fontSize(24)
      Column() {
        Text(device.name)
          .fontSize(14)
          .fontWeight(500)
          .fontColor(Colors.TEXT_PRIMARY)
        Row() {
          Text(this.getTypeName(device.type))
            .fontSize(11)
            .fontColor(Colors.PRIMARY)
            .padding({ left: 6, right: 6, top: 1, bottom: 1 })
            .borderRadius(4)
            .backgroundColor(Colors.PRIMARY_LIGHT)
          Text(' · ' + device.room)
            .fontSize(12)
            .fontColor(Colors.TEXT_HINT)
            .margin({ left: 6 })
        }
        .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
      .layoutWeight(1)

      Text(device.status === DeviceStatus.ONLINE ? '✓' : '✕')
        .fontSize(16)
        .fontColor(device.status === DeviceStatus.ONLINE ? Colors.SUCCESS : Colors.OFFLINE)
        .margin({ right: 6 })

      Text(device.status === DeviceStatus.ONLINE ? '在线' : '离线')
        .fontSize(11)
        .fontColor(device.status === DeviceStatus.ONLINE ? Colors.SUCCESS : Colors.OFFLINE)
        .margin({ right: 10 })

      Text('🗑')
        .fontSize(16)
        .padding({ left: 6, right: 6, top: 4, bottom: 4 })
        .onClick(() => {
          this.deleteTarget = device;
          this.showDeleteConfirm = true;
        })
    }
    .width('100%')
    .padding({ left: 14, right: 10, top: 12, bottom: 12 })
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ bottom: 8 })
  }

  @Builder
  AddDeviceDialog() {
    Column() {
      Column() {
        Text('添加新设备')
          .fontSize(18)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
          .margin({ bottom: 20 })

        // 设备类型选择
        Text('设备类型')
          .fontSize(13)
          .fontColor(Colors.TEXT_HINT)
          .width('100%')
          .margin({ bottom: 8 })

        Grid() {
          ForEach(this.deviceTypes, (item: Array<DeviceType | string | string>) => {
            GridItem() {
              this.TypeChip(item[0] as DeviceType, item[1] as string, item[2] as string)
            }
          }, (item: Array<DeviceType | string | string>) => item[0] as string)
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .columnsGap(8)
        .rowsGap(8)
        .width('100%')
        .height(100)
        .margin({ bottom: 16 })

        // 设备名称
        Row() {
          TextInput({ placeholder: '输入设备名称', text: this.newDeviceName })
            .fontSize(14)
            .placeholderColor(Colors.TEXT_HINT)
            .backgroundColor('#F5F5F5')
            .layoutWeight(1)
            .height(44)
            .borderRadius(10)
            .padding({ left: 12 })
            .onChange((value: string) => { this.newDeviceName = value; })
        }
        .width('100%')
        .margin({ bottom: 12 })

        // 房间选择
        Row() {
          TextInput({ placeholder: '输入房间名称', text: this.newDeviceRoom })
            .fontSize(14)
            .placeholderColor(Colors.TEXT_HINT)
            .backgroundColor('#F5F5F5')
            .layoutWeight(1)
            .height(44)
            .borderRadius(10)
            .padding({ left: 12 })
            .onChange((value: string) => { this.newDeviceRoom = value; })
        }
        .width('100%')

        // 按钮
        Row() {
          Text('取消')
            .fontSize(15)
            .fontColor(Colors.TEXT_SECONDARY)
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(22)
            .backgroundColor('#F5F5F5')
            .onClick(() => { this.showAddDialog = false; })
          Blank().width(12)
          Text('确认添加')
            .fontSize(15)
            .fontWeight(600)
            .fontColor('#FFFFFF')
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(22)
            .backgroundColor(Colors.PRIMARY)
            .onClick(() => { this.addDevice(); })
        }
        .width('100%')
        .margin({ top: 18 })
      }
      .width('85%')
      .padding(22)
      .borderRadius(18)
      .backgroundColor(Colors.CARD_BG)
      .shadow({ radius: 20, color: '#30000000', offsetY: 4 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#60000000')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.showAddDialog = false; })
  }

  @Builder
  TypeChip(type: DeviceType, name: string, icon: string) {
    Column() {
      Text(icon)
        .fontSize(20)
      Text(name)
        .fontSize(10)
        .fontColor(this.selectedType === type ? '#FFFFFF' : Colors.TEXT_SECONDARY)
    }
    .width('100%')
    .height('100%')
    .borderRadius(10)
    .backgroundColor(this.selectedType === type ? Colors.PRIMARY : '#F5F5F5')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.selectedType = type; })
  }

  @Builder
  DeleteConfirmDialog() {
    Column() {
      Column() {
        Text('确认删除设备？')
          .fontSize(18)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
          .margin({ bottom: 6 })
        Text(this.deleteTarget ? this.deleteTarget.name : '')
          .fontSize(14)
          .fontColor(Colors.TEXT_HINT)
          .margin({ bottom: 22 })

        Row() {
          Text('取消')
            .fontSize(15)
            .fontColor(Colors.TEXT_SECONDARY)
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(22)
            .backgroundColor('#F5F5F5')
            .onClick(() => {
              this.showDeleteConfirm = false;
              this.deleteTarget = null;
            })
          Blank().width(12)
          Text('确认删除')
            .fontSize(15)
            .fontWeight(600)
            .fontColor('#FFFFFF')
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(22)
            .backgroundColor(Colors.DANGER)
            .onClick(() => { this.confirmDelete(); })
        }
        .width('100%')
      }
      .width('80%')
      .padding(24)
      .borderRadius(18)
      .backgroundColor(Colors.CARD_BG)
      .shadow({ radius: 20, color: '#40000000', offsetY: 6 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#60000000')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.showDeleteConfirm = false;
      this.deleteTarget = null;
    })
  }
}
