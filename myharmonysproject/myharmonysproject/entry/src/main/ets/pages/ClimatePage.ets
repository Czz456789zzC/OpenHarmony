import router from '@ohos.router';
import prompt from '@ohos.prompt';
import { SensorRecord } from '../model/DeviceModel';
import { DatabaseHelper } from '../data/DatabaseHelper';
import { Colors, IoTDAEnums } from '../utils/Constants';
import { SecureBackendApi, ACControlParams, DashboardStatus } from '../utils/SecureBackendApi';

@Entry
@Component
struct ClimatePage {
  @State acPower: boolean = false;
  @State targetTemp: number = 25;
  @State currentTemp: number = 28.5;
  @State currentHumidity: number = 62;
  @State acMode: string = 'cool';
  @State acBrand: string = 'gree';
  @State targetHumidity: number = 55;
  @State fanSpeed: number = 2;
  @State showChart: boolean = false;
  @State tempHistory: SensorRecord[] = [];
  @State humHistory: SensorRecord[] = [];
  @State chartTab: number = 0; // 0=温度, 1=湿度
  @State isLoading: boolean = false;
  @State cloudConnected: boolean = false;
  @State deviceId: string = 'ac_living'; // 默认设备ID
  private dbHelper: DatabaseHelper = DatabaseHelper.getInstance();
  private api: SecureBackendApi = SecureBackendApi.getInstance();
  private updateTimer: number = 0;

  async aboutToAppear(): Promise<void> {
    await this.dbHelper.init(getContext(this));
    await this.loadHistory();
    await this.refreshCloudState();

    this.updateTimer = setInterval(() => {
      this.refreshCloudState();
    }, 3000);
  }

  aboutToDisappear(): void {
    if (this.updateTimer) {
      clearInterval(this.updateTimer);
    }
  }

  async loadHistory(): Promise<void> {
    this.tempHistory = await this.dbHelper.getSensorHistory('sensor_temp', 24);
    this.humHistory = await this.dbHelper.getSensorHistory('sensor_humidity', 24);

    // 如果历史数据为空，生成实时模拟数据
    if (this.tempHistory.length === 0) {
      this.tempHistory = this.generateMockData('sensor_temp', 26.5, '°C');
    }
    if (this.humHistory.length === 0) {
      this.humHistory = this.generateMockData('sensor_humidity', 55, '%');
    }
  }

  generateMockData(deviceId: string, baseValue: number, unit: string): SensorRecord[] {
    let records: SensorRecord[] = [];
    let now = Date.now();
    for (let i = 0; i < 24; i++) {
      let timestamp = now - (24 - i) * 3600000 + Math.floor(Math.random() * 600000);
      let variance = unit === '°C' ? (Math.random() - 0.5) * 4 : (Math.random() - 0.5) * 16;
      records.push({
        id: i, deviceId: deviceId, value: baseValue + variance, unit: unit, timestamp: timestamp
      });
    }
    return records;
  }

  simulateData(): void {
    this.currentTemp = this.targetTemp + 2 + (Math.random() - 0.5) * 1.5;
    this.currentHumidity = 55 + (Math.random() - 0.5) * 10;
  }

  async refreshCloudState(): Promise<void> {
    try {
      const status: DashboardStatus = await this.api.getDashboardStatus();
      this.cloudConnected = status.connection.device;
      this.currentTemp = status.environment.temperature;
      this.currentHumidity = status.environment.humidity;
      this.acPower = status.ac.power === IoTDAEnums.AC_POWER_ON;
      this.targetTemp = Math.round(status.ac.temperature);
      this.targetHumidity = Math.round(status.ac.humidityTarget);
      this.acMode = this.fromCloudMode(status.ac.mode);
      this.acBrand = this.fromCloudBrand(status.ac.brand);
    } catch (err) {
      this.cloudConnected = false;
    }
  }

  getACModeEnum(): string {
    switch (this.acMode) {
      case 'cool':
        return IoTDAEnums.AC_MODE_COOL;
      case 'heat':
        return IoTDAEnums.AC_MODE_HEAT;
      case 'fan':
        return IoTDAEnums.AC_MODE_FAN;
      case 'auto':
        return IoTDAEnums.AC_MODE_AUTO;
      case 'dry':
        return IoTDAEnums.AC_MODE_DRY;
      default:
        return IoTDAEnums.AC_MODE_AUTO;
    }
  }

  getACBrandEnum(): string {
    if (this.acBrand === 'haier') return 'Haier';
    if (this.acBrand === 'midea') return 'Midea';
    return 'Gree';
  }

  fromCloudMode(mode: string): string {
    if (mode === IoTDAEnums.AC_MODE_HEAT) return 'heat';
    if (mode === IoTDAEnums.AC_MODE_FAN) return 'fan';
    if (mode === IoTDAEnums.AC_MODE_AUTO) return 'auto';
    if (mode === IoTDAEnums.AC_MODE_DRY) return 'dry';
    return 'cool';
  }

  fromCloudBrand(brand: string): string {
    if (brand === 'Haier' || brand === 'haier') return 'haier';
    if (brand === 'Midea' || brand === 'midea') return 'midea';
    return 'gree';
  }

  async controlAC(): Promise<void> {
    this.isLoading = true;
    try {
      const params: ACControlParams = new ACControlParams(
        this.acPower ? IoTDAEnums.AC_POWER_ON : IoTDAEnums.AC_POWER_OFF,
        this.getACModeEnum(),
        this.targetTemp,
        this.targetHumidity,
        this.getACBrandEnum()
      );
      await this.api.setAC(params);
      prompt.showToast({ message: `已下发到IoTDA: ${this.acPower ? '开启' : '关闭'} ${this.getACModeEnum()} ${this.targetTemp}°C` });
    } catch (err) {
      prompt.showToast({ message: `控制失败: ${err.message}` });
    } finally {
      this.isLoading = false;
    }
  }

  build() {
    Column() {
      this.HeaderSection()

      Scroll() {
        Column() {
          // 实时温湿度双环
          this.DualGauges()

          // AC控制面板
          this.ACControlPanel()

          // 品牌选择
          this.BrandSelector()

          // 模式选择
          this.ModeSelector()

          // 风速
          this.FanSpeedControl()

          // 历史数据
          this.HistorySection()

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

      Text('温湿度中心')
        .fontSize(20)
        .fontWeight(600)
        .fontColor(Colors.TEXT_PRIMARY)
        .margin({ left: 12 })

      Blank()

      Row() {
        Circle({ width: 8, height: 8 })
          .fill(this.cloudConnected ? Colors.SUCCESS : Colors.WARNING)
        Text(this.cloudConnected ? '云端实时' : '待连接')
          .fontSize(12)
          .fontColor(Colors.TEXT_HINT)
          .margin({ left: 4 })
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 48, bottom: 14 })
    .backgroundColor(Colors.CARD_BG)
  }

  @Builder
  DualGauges() {
    Row() {
      // 温度环
      Column() {
        this.GaugeRing(
          '温度',
          this.currentTemp,
          '°C',
          45,
          this.getTempColor(),
          '#E8E8E8'
        )
      }
      .layoutWeight(1)

      // 湿度环
      Column() {
        this.GaugeRing(
          '湿度',
          this.currentHumidity,
          '%',
          100,
          Colors.CLIMATE_ACCENT,
          '#E8E8E8'
        )
      }
      .layoutWeight(1)
    }
    .width('100%')
    .padding(16)
    .borderRadius(16)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 14 })
    .shadow({ radius: 6, color: '#10000000', offsetY: 2 })
  }

  @Builder
  GaugeRing(label: string, value: number, unit: string, maxVal: number, color: ResourceColor, trackColor: ResourceColor) {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Progress({ value: 100, total: 100, type: ProgressType.Ring })
          .width(110)
          .height(110)
          .color(trackColor)
          .style({ strokeWidth: 8 })

        Progress({ value: value / maxVal * 100, total: 100, type: ProgressType.Ring })
          .width(110)
          .height(110)
          .color(color)
          .style({ strokeWidth: 8 })

        Column() {
          Text(value.toFixed(1))
            .fontSize(28)
            .fontWeight(700)
            .fontColor(Colors.TEXT_PRIMARY)
          Text(unit)
            .fontSize(14)
            .fontColor(Colors.TEXT_HINT)
        }
      }

      Text(label)
        .fontSize(13)
        .fontColor(Colors.TEXT_HINT)
        .margin({ top: 8 })
    }
  }

  @Builder
  ACControlPanel() {
    Column() {
      Row() {
        Text('空调控制')
          .fontSize(15)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text(this.acPower ? '运行中' : '已关闭')
          .fontSize(12)
          .fontColor(this.acPower ? Colors.CLIMATE_ACCENT : Colors.TEXT_HINT)
        Row() {
        }
        .width(46).height(28)
        .borderRadius(14)
        .backgroundColor(this.acPower ? Colors.CLIMATE_ACCENT : '#CCCCCC')
        .justifyContent(this.acPower ? FlexAlign.End : FlexAlign.Start)
        .padding({ left: 2, right: 2 })
        .margin({ left: 8 })
        .onClick(() => { this.acPower = !this.acPower; })
      }
      .width('100%')
      .margin({ bottom: 16 })

      // 目标温度
      Row() {
        Text('目标温度')
          .fontSize(14)
          .fontColor(Colors.TEXT_SECONDARY)
        Blank()
        Row() {
          Text('-')
            .fontSize(20)
            .fontWeight(500)
            .fontColor(this.acPower ? Colors.CLIMATE_ACCENT : Colors.OFFLINE)
            .width(36)
            .height(36)
            .textAlign(TextAlign.Center)
            .borderRadius(18)
            .backgroundColor(this.acPower ? '#CFFAFE' : '#F5F5F5')
            .onClick(() => {
              if (this.acPower && this.targetTemp > 16) this.targetTemp--;
            })
          Text(this.targetTemp.toFixed(0) + '°C')
            .fontSize(28)
            .fontWeight(700)
            .fontColor(this.acPower ? Colors.TEXT_PRIMARY : Colors.OFFLINE)
            .margin({ left: 16, right: 16 })
          Text('+')
            .fontSize(20)
            .fontWeight(500)
            .fontColor(this.acPower ? Colors.DANGER : Colors.OFFLINE)
            .width(36)
            .height(36)
            .textAlign(TextAlign.Center)
            .borderRadius(18)
            .backgroundColor(this.acPower ? '#FFE4E6' : '#F5F5F5')
          .onClick(() => {
            if (this.acPower && this.targetTemp < 30) this.targetTemp++;
          })
        }
      }
      .width('100%')

      Row() {
        Text('目标湿度')
          .fontSize(14)
          .fontColor(Colors.TEXT_SECONDARY)
        Blank()
        Text('-')
          .fontSize(20)
          .fontWeight(500)
          .fontColor(this.acPower ? Colors.CLIMATE_ACCENT : Colors.OFFLINE)
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .borderRadius(17)
          .backgroundColor(this.acPower ? '#CFFAFE' : '#F5F5F5')
          .onClick(() => {
            if (this.acPower && this.targetHumidity > 30) this.targetHumidity -= 5;
          })
        Text(this.targetHumidity.toFixed(0) + '%')
          .fontSize(24)
          .fontWeight(700)
          .fontColor(this.acPower ? Colors.TEXT_PRIMARY : Colors.OFFLINE)
          .margin({ left: 14, right: 14 })
        Text('+')
          .fontSize(20)
          .fontWeight(500)
          .fontColor(this.acPower ? Colors.CLIMATE_ACCENT : Colors.OFFLINE)
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .borderRadius(17)
          .backgroundColor(this.acPower ? '#CFFAFE' : '#F5F5F5')
          .onClick(() => {
            if (this.acPower && this.targetHumidity < 80) this.targetHumidity += 5;
          })
      }
      .width('100%')
      .margin({ top: 16 })

      Button(this.isLoading ? '下发中...' : '下发到IoTDA')
        .fontSize(15)
        .fontWeight(600)
        .fontColor('#FFFFFF')
        .width('100%')
        .height(44)
        .borderRadius(22)
        .backgroundColor(this.isLoading ? Colors.TEXT_HINT : Colors.CLIMATE_ACCENT)
        .enabled(!this.isLoading)
        .margin({ top: 18 })
        .onClick(() => { this.controlAC(); })
    }
    .width('100%')
    .padding(18)
    .borderRadius(16)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 6, color: '#10000000', offsetY: 2 })
  }

  @Builder
  BrandSelector() {
    Column() {
      Text('空调品牌')
        .fontSize(14)
        .fontWeight(500)
        .fontColor(Colors.TEXT_PRIMARY)
        .width('100%')
        .margin({ bottom: 10 })

      Row() {
        this.BrandChip('格力', 'gree')
        Blank().width(8)
        this.BrandChip('海尔', 'haier')
        Blank().width(8)
        this.BrandChip('美的', 'midea')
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
  BrandChip(label: string, brand: string) {
    Text(label)
      .fontSize(14)
      .fontWeight(this.acBrand === brand ? 600 : 400)
      .fontColor(this.acBrand === brand ? '#FFFFFF' : Colors.TEXT_SECONDARY)
      .layoutWeight(1)
      .height(42)
      .textAlign(TextAlign.Center)
      .borderRadius(21)
      .backgroundColor(this.acBrand === brand ? Colors.CLIMATE_ACCENT : '#F5F5F5')
      .onClick(() => { this.acBrand = brand; })
  }

  @Builder
  ModeSelector() {
    Column() {
      Text('运行模式')
        .fontSize(14)
        .fontWeight(500)
        .fontColor(Colors.TEXT_PRIMARY)
        .width('100%')
        .margin({ bottom: 10 })

      Row() {
        this.ModeChip('制冷', 'cool', Colors.CLIMATE_ACCENT)
        Blank().width(6)
        this.ModeChip('制热', 'heat', Colors.DANGER)
        Blank().width(6)
        this.ModeChip('送风', 'fan', Colors.SUCCESS)
        Blank().width(6)
        this.ModeChip('自动', 'auto', Colors.DOOR_ACCENT)
        Blank().width(6)
        this.ModeChip('除湿', 'dry', Colors.WARNING)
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
  ModeChip(label: string, mode: string, color: string) {
    Text(label)
      .fontSize(12)
      .fontWeight(this.acMode === mode ? 600 : 400)
      .fontColor(this.acMode === mode ? '#FFFFFF' : Colors.TEXT_SECONDARY)
      .layoutWeight(1)
      .height(38)
      .textAlign(TextAlign.Center)
      .borderRadius(10)
      .backgroundColor(this.acMode === mode ? color : '#F5F5F5')
      .onClick(() => { if (this.acPower) this.acMode = mode; })
  }

  @Builder
  FanSpeedControl() {
    Column() {
      Row() {
        Text('风速调节')
          .fontSize(14)
          .fontWeight(500)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text(this.fanSpeed.toFixed(0) + '档')
          .fontSize(14)
          .fontWeight(600)
          .fontColor(this.acPower ? Colors.CLIMATE_ACCENT : Colors.OFFLINE)
      }
      .width('100%')
      .margin({ bottom: 6 })

      Row() {
        Text('低')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
        Slider({ value: this.fanSpeed, min: 1, max: 5, step: 1, style: SliderStyle.InSet })
          .blockColor(Colors.CLIMATE_ACCENT)
          .trackColor('#E0F2FE')
          .selectedColor(Colors.CLIMATE_ACCENT)
          .layoutWeight(1)
          .margin({ left: 8, right: 8 })
          .enabled(this.acPower)
          .onChange((value: number) => { this.fanSpeed = value; })
        Text('高')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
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
  HistorySection() {
    Column() {
      Row() {
        Text('历史数据')
          .fontSize(15)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text('近24小时')
          .fontSize(12)
          .fontColor(Colors.TEXT_HINT)
      }
      .width('100%')
      .margin({ bottom: 10 })

      // Tab切换
      Row() {
        this.ChartTab('温度曲线', 0)
        Blank().width(8)
        this.ChartTab('湿度曲线', 1)
      }
      .width('100%')
      .margin({ bottom: 12 })

      // 简易图表（用Progress模拟曲线趋势）
      if (this.chartTab === 0) {
        this.SimpleChart('温度 (°C)', this.tempHistory, Colors.DANGER, 15, 35)
      } else {
        this.SimpleChart('湿度 (%)', this.humHistory, Colors.CLIMATE_ACCENT, 20, 90)
      }
    }
    .width('100%')
    .padding(18)
    .borderRadius(16)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 6, color: '#10000000', offsetY: 2 })
  }

  @Builder
  ChartTab(label: string, tabIndex: number) {
    Text(label)
      .fontSize(13)
      .fontWeight(this.chartTab === tabIndex ? 600 : 400)
      .fontColor(this.chartTab === tabIndex ? '#FFFFFF' : Colors.TEXT_SECONDARY)
      .layoutWeight(1)
      .height(34)
      .textAlign(TextAlign.Center)
      .borderRadius(17)
      .backgroundColor(this.chartTab === tabIndex ? Colors.PRIMARY : '#F5F5F5')
      .onClick(() => { this.chartTab = tabIndex; })
  }

  @Builder
  SimpleChart(title: string, data: SensorRecord[], color: string, minVal: number, maxVal: number) {
    Column() {
      Text(title)
        .fontSize(12)
        .fontColor(Colors.TEXT_HINT)
        .width('100%')

      // 柱状图模拟曲线
      Row() {
        ForEach(data.slice(-12), (record: SensorRecord, index: number) => {
          Column() {
            Blank()
            Column() {
            }
            .width(8)
            .height(this.getBarHeight(record.value, minVal, maxVal, 100))
            .borderRadius(2)
            .backgroundColor(color)
            Text(this.formatTime(record.timestamp))
              .fontSize(8)
              .fontColor(Colors.TEXT_HINT)
              .margin({ top: 4 })
          }
          .height(110)
          .justifyContent(FlexAlign.End)
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
        }, (record: SensorRecord, index: number) => index.toString())
      }
      .width('100%')
      .margin({ top: 8 })

      // 范围标注
      Row() {
        Text(maxVal.toFixed(0))
          .fontSize(10)
          .fontColor(Colors.TEXT_HINT)
        Blank()
        Text(((maxVal + minVal) / 2).toFixed(0))
          .fontSize(10)
          .fontColor(Colors.TEXT_HINT)
        Blank()
        Text(minVal.toFixed(0))
          .fontSize(10)
          .fontColor(Colors.TEXT_HINT)
      }
      .width('100%')
    }
  }

  getBarHeight(value: number, minVal: number, maxVal: number, maxHeight: number): number {
    let ratio = (value - minVal) / (maxVal - minVal);
    if (ratio < 0) ratio = 0;
    if (ratio > 1) ratio = 1;
    return 20 + ratio * (maxHeight - 20);
  }

  formatTime(timestamp: number): string {
    let d = new Date(timestamp);
    return d.getHours().toString().padStart(2, '0') + ':' + d.getMinutes().toString().padStart(2, '0');
  }

  getTempColor(): ResourceColor {
    if (this.currentTemp < 20) return Colors.CLIMATE_ACCENT;
    if (this.currentTemp < 28) return Colors.SUCCESS;
    if (this.currentTemp < 32) return Colors.WARNING;
    return Colors.DANGER;
  }
}
