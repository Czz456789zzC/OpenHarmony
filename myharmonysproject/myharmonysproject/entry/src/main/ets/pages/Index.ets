import router from '@ohos.router';
import prompt from '@ohos.prompt';
import { DeviceInfo, DeviceType, DeviceStatus, SensorRecord } from '../model/DeviceModel';
import { PreferencesHelper } from '../data/PreferencesHelper';
import { DatabaseHelper } from '../data/DatabaseHelper';
import { DeviceCard } from '../components/DeviceCard';
import { Colors, DeviceIcons, IoTDAEnums } from '../utils/Constants';
import { SecureBackendApi, DashboardStatus } from '../utils/SecureBackendApi';

@Entry
@Component
struct Index {
  @State devices: DeviceInfo[] = [];
  @State currentTemp: number = 26.5;
  @State currentHumidity: number = 55;
  @State onlineCount: number = 0;
  @State currentTime: string = '';
  @State scrolled: number = 0;
  @State dashboardSynced: boolean = false;
  @State dashboardRefreshing: boolean = false;
  @State checkingConnection: boolean = false;
  @State backendStatus: string = '未检测';
  @State iotdaStatus: string = '未检测';
  @State deviceStatus: string = '未检测';
  @State connectionSummary: string = '点击开始检测';
  @State connectionCheckTime: string = '';
  @State syncDetail: string = '等待同步';
  @State cloudDeviceId: string = '';
  @State cloudProductName: string = '';
  @State totalDeviceCount: number = 0;
  @State cloudDeviceName: string = 'IoTDA设备';
  @State cloudDeviceStatus: string = '未同步';
  @State lightCloudStatus: string = '未同步';
  @State acCloudPower: string = '未同步';
  @State acCloudMode: string = '未同步';
  @State acCloudBrand: string = '未同步';
  @State acCloudTemp: number = 0;
  @State acCloudHumidityTarget: number = 0;
  @State doorCloudStatus: string = '未同步';
  @State doorAutoLock: boolean = false;
  @State lightHumanSensorEnabled: boolean = false;
  @State humanDetected: boolean = false;
  @State displayOnlineCount: string = '未同步';
  @State displayOnlineRatio: string = '未同步';
  @State displayHumanState: string = '未同步';
  @State displayDoorState: string = '未同步';
  @State displayLightState: string = '未同步';
  @State displayAcState: string = '未同步';
  @State displayAcSubtitle: string = '空调未同步';
  @State displayAcRunState: string = '未同步';
  @State displayAcCardState: string = '空调未同步';
  @State displayTemperature: string = '未同步';
  @State displayHumidity: string = '未同步';
  @State displayTemperatureHero: string = '--';
  @State displayHumidityHero: string = '-- RH';
  @State displayCloudDeviceId: string = '未同步';
  @State displayCloudProductName: string = '未同步';
  @State displayCloudDeviceStatus: string = '未同步';
  @State homeActionLoading: boolean = false;
  @State applyingScene: string = '';
  private prefsHelper: PreferencesHelper = PreferencesHelper.getInstance();
  private dbHelper: DatabaseHelper = DatabaseHelper.getInstance();
  private backendApi: SecureBackendApi = SecureBackendApi.getInstance();
  private refreshTimer: number = 0;

  async aboutToAppear(): Promise<void> {
    let context = getContext(this);
    await this.prefsHelper.init(context);

    let isLoggedIn = await this.prefsHelper.getLoginState();
    const secureToken = await this.prefsHelper.getSecureBackendToken();
    if (!isLoggedIn || !secureToken) {
      await this.prefsHelper.clearSecureBackendToken();
      router.replaceUrl({ url: 'pages/LoginPage' });
      return;
    }
    this.backendApi.setToken(secureToken);

    await this.dbHelper.init(context);

    let savedDevices = await this.prefsHelper.getDeviceList();
    if (savedDevices.length === 0) {
      this.devices = this.prefsHelper.getDefaultDevices();
      await this.prefsHelper.saveDeviceList(this.devices);
    } else {
      this.devices = savedDevices;
    }

    this.updateOnlineCount();
    this.updateTime();
    await this.refreshDashboard(false);

    this.refreshTimer = setInterval(() => {
      this.updateTime();
      if (!this.dashboardRefreshing && !this.checkingConnection) {
        this.refreshDashboard(false);
      }
    }, 1000);
  }

  aboutToDisappear(): void {
    if (this.refreshTimer) {
      clearInterval(this.refreshTimer);
    }
  }

  updateTime(): void {
    let now = new Date();
    let hours = now.getHours().toString().padStart(2, '0');
    let mins = now.getMinutes().toString().padStart(2, '0');
    let secs = now.getSeconds().toString().padStart(2, '0');
    this.currentTime = hours + ':' + mins + ':' + secs;
  }

  updateOnlineCount(): void {
    let count = 0;
    for (let d of this.devices) {
      if (d.status === DeviceStatus.ONLINE) count++;
    }
    this.onlineCount = count;
  }

  async refreshDashboard(showToast: boolean): Promise<void> {
    if (this.dashboardRefreshing) {
      return;
    }
    this.dashboardRefreshing = true;
    try {
      const status: DashboardStatus = await this.backendApi.getDashboardStatus();
      this.applyDashboardStatus(status);
      if (showToast) {
        prompt.showToast({ message: this.isConnectionNormal(status) ? '连接正常' : '连接异常' });
      }
    } catch (err) {
      const firstError = err as Error;
      this.syncDetail = '首次同步失败: ' + firstError.message;
      try {
        const token = await this.backendApi.login('admin', 'admin');
        await this.prefsHelper.saveSecureBackendToken(token);
        const retryStatus: DashboardStatus = await this.backendApi.getDashboardStatus();
        this.applyDashboardStatus(retryStatus);
        if (showToast) {
          prompt.showToast({ message: this.isConnectionNormal(retryStatus) ? '连接正常' : '连接异常' });
        }
      } catch (retryErr) {
        const secondError = retryErr as Error;
        this.syncDetail = '同步失败: ' + secondError.message;
        this.markDashboardFailed();
        if (showToast) {
          prompt.showToast({ message: '连接异常' });
        }
      }
    } finally {
      this.dashboardRefreshing = false;
    }
  }

  applyDashboardStatus(status: DashboardStatus): void {
    this.backendStatus = status.connection.backend ? '正常' : '异常';
    this.iotdaStatus = status.connection.iotda ? '正常' : '异常';
    this.deviceStatus = status.connection.device ? '正常' : '异常';
    this.connectionSummary = this.isConnectionNormal(status) ? '连接正常' : '连接异常';
    this.connectionCheckTime = this.currentTime;
    this.syncDetail = '已同步 ' + this.currentTime + ' · ' + status.device.status + ' · ' + status.device.id;
    this.cloudDeviceId = status.device.id;
    this.cloudProductName = status.device.productName;
    this.cloudDeviceName = status.device.name || 'IoTDA设备';
    this.cloudDeviceStatus = status.device.status || 'UNKNOWN';
    this.onlineCount = status.device.onlineDevices;
    this.totalDeviceCount = status.device.totalDevices;
    this.currentTemp = status.environment.temperature;
    this.currentHumidity = status.environment.humidity;
    this.humanDetected = status.environment.humanDetected;
    this.lightCloudStatus = status.light.status;
    this.lightHumanSensorEnabled = status.light.humanSensorEnabled;
    this.acCloudPower = status.ac.power;
    this.acCloudMode = status.ac.mode;
    this.acCloudBrand = this.formatBrand(status.ac.brand);
    this.acCloudTemp = status.ac.temperature;
    this.acCloudHumidityTarget = status.ac.humidityTarget;
    this.doorCloudStatus = status.door.status;
    this.doorAutoLock = status.door.autoLock;
    this.displayOnlineCount = status.device.onlineDevices.toString();
    this.displayOnlineRatio = status.device.onlineDevices.toString() + '/' + status.device.totalDevices.toString();
    this.displayHumanState = status.environment.humanDetected ? '有人' : '无人';
    this.displayDoorState = status.door.status === 'LOCKED' ? '已锁' : (status.door.status === 'UNLOCKED' ? '已开' : '未同步');
    this.displayLightState = status.light.status === 'ON' ? '已开启' : (status.light.status === 'OFF' ? '已关闭' : '未同步');
    this.displayAcRunState = status.ac.power === 'ON' ? '运行' : '关闭';
    this.displayAcState = status.ac.power + ' / ' + this.formatMode(status.ac.mode) + ' / ' + status.ac.temperature.toFixed(0) + '°C / ' + status.ac.humidityTarget.toFixed(0) + '% / ' + this.formatBrand(status.ac.brand);
    this.displayAcSubtitle = this.formatBrand(status.ac.brand) + '空调 · ' + this.formatMode(status.ac.mode) + ' · ' + status.ac.temperature.toFixed(0) + '°C';
    this.displayAcCardState = status.ac.power === 'ON' ? '目标湿度 ' + status.ac.humidityTarget.toFixed(0) + '%' : '空调已关闭';
    this.displayTemperature = status.environment.temperature.toFixed(1) + '°C';
    this.displayHumidity = status.environment.humidity.toFixed(0) + '%';
    this.displayTemperatureHero = status.environment.temperature.toFixed(1) + '°';
    this.displayHumidityHero = status.environment.humidity.toFixed(0) + '% RH';
    this.displayCloudDeviceId = status.device.id.length > 0 ? status.device.id : '未返回';
    this.displayCloudProductName = status.device.productName.length > 0 ? status.device.productName : '未返回';
    this.displayCloudDeviceStatus = status.device.status.length > 0 ? status.device.status : 'UNKNOWN';
    this.dashboardSynced = true;
  }

  markDashboardFailed(): void {
    this.dashboardSynced = false;
    this.backendStatus = '异常';
    this.iotdaStatus = '异常';
    this.deviceStatus = '异常';
    this.connectionSummary = '后端或网络不可达';
    this.connectionCheckTime = this.currentTime;
    this.cloudDeviceId = '未同步';
    this.cloudProductName = '未同步';
    this.cloudDeviceName = 'IoTDA设备';
    this.cloudDeviceStatus = '未同步';
    this.onlineCount = 0;
    this.totalDeviceCount = 0;
    this.currentTemp = 0;
    this.currentHumidity = 0;
    this.humanDetected = false;
    this.lightCloudStatus = '未同步';
    this.lightHumanSensorEnabled = false;
    this.acCloudPower = '未同步';
    this.acCloudMode = '未同步';
    this.acCloudBrand = '未同步';
    this.acCloudTemp = 0;
    this.acCloudHumidityTarget = 0;
    this.doorCloudStatus = '未同步';
    this.doorAutoLock = false;
    this.displayOnlineCount = '未同步';
    this.displayOnlineRatio = '未同步';
    this.displayHumanState = '未同步';
    this.displayDoorState = '未同步';
    this.displayLightState = '未同步';
    this.displayAcState = '未同步';
    this.displayAcSubtitle = '空调未同步';
    this.displayAcRunState = '未同步';
    this.displayAcCardState = '空调未同步';
    this.displayTemperature = '未同步';
    this.displayHumidity = '未同步';
    this.displayTemperatureHero = '--';
    this.displayHumidityHero = '-- RH';
    this.displayCloudDeviceId = '未同步';
    this.displayCloudProductName = '未同步';
    this.displayCloudDeviceStatus = '未同步';
  }

  isConnectionNormal(status: DashboardStatus): boolean {
    return status.connection.backend && status.connection.iotda && status.connection.device;
  }

  handleDeviceToggle(device: DeviceInfo): void {
    let newDevices: DeviceInfo[] = [];
    for (let d of this.devices) {
      if (d.id === device.id) {
        d.isOn = device.isOn;
        d.status = DeviceStatus.RUNNING;
      }
      newDevices.push(d);
    }
    this.devices = newDevices;
    this.prefsHelper.saveDeviceList(this.devices);
  }

  async checkConnections(): Promise<void> {
    if (this.checkingConnection || this.dashboardRefreshing) {
      return;
    }
    this.checkingConnection = true;
    this.backendStatus = '检测中';
    this.iotdaStatus = '检测中';
    this.deviceStatus = '检测中';
    this.connectionSummary = '正在检测链路...';
    this.connectionCheckTime = this.currentTime;

    await this.refreshDashboard(true);
    this.connectionCheckTime = this.currentTime;
    this.checkingConnection = false;
  }

  navigateTo(page: string): void {
    router.pushUrl({ url: page });
  }

  async logout(): Promise<void> {
    await this.prefsHelper.clearSecureBackendToken();
    await this.prefsHelper.clearCloudLoginState();
    this.backendApi.clearToken();
    router.replaceUrl({ url: 'pages/LoginPage' });
  }

  getFilteredDevicesByType(type: DeviceType): DeviceInfo[] {
    let result: DeviceInfo[] = [];
    for (let d of this.devices) {
      if (d.type === type) result.push(d);
    }
    return result;
  }

  formatBrand(brand: string): string {
    if (brand === 'Gree' || brand === 'gree') return '格力';
    if (brand === 'Haier' || brand === 'haier') return '海尔';
    if (brand === 'Midea' || brand === 'midea') return '美的';
    return brand || '格力';
  }

  statusText(status: string): string {
    if (status === '正常') return '正常';
    if (status === '检测中') return '检测中';
    return '异常';
  }

  formatMode(mode: string): string {
    if (mode === 'COOL') return '制冷';
    if (mode === 'HEAT') return '制热';
    if (mode === 'FAN') return '送风';
    if (mode === 'DRY') return '除湿';
    if (mode === 'AUTO') return '自动';
    if (mode === '未同步') return '未同步';
    return '自动';
  }

  formatLightState(): string {
    if (!this.dashboardSynced) return '未同步';
    if (this.lightCloudStatus === 'ON') return 'ON 已开启';
    if (this.lightCloudStatus === 'OFF') return 'OFF 已关闭';
    return '未同步';
  }

  formatDoorState(): string {
    if (!this.dashboardSynced) return '未同步';
    if (this.doorCloudStatus === 'LOCKED') return 'LOCKED 已上锁';
    if (this.doorCloudStatus === 'UNLOCKED') return 'UNLOCKED 已解锁';
    return '未同步';
  }

  formatAcState(): string {
    if (!this.dashboardSynced || this.acCloudPower === '未同步') return '未同步';
    return this.acCloudPower + ' / ' + this.formatMode(this.acCloudMode) + ' / ' + this.acCloudTemp.toFixed(0) + '°C / ' + this.acCloudHumidityTarget.toFixed(0) + '% / ' + this.acCloudBrand;
  }

  formatTemperature(): string {
    return this.dashboardSynced ? this.currentTemp.toFixed(1) + '°C' : '未同步';
  }

  formatHumidity(): string {
    return this.dashboardSynced ? this.currentHumidity.toFixed(0) + '%' : '未同步';
  }

  formatTemperatureHero(): string {
    return this.dashboardSynced ? this.currentTemp.toFixed(1) + '°' : '--';
  }

  formatHumidityHero(): string {
    return this.dashboardSynced ? this.currentHumidity.toFixed(0) + '% RH' : '-- RH';
  }

  formatHumanState(): string {
    if (!this.dashboardSynced) return '未同步';
    return this.humanDetected ? '有人' : '无人';
  }

  formatHumanLinkageState(): string {
    if (!this.dashboardSynced) return '人体感应未同步';
    if (!this.lightHumanSensorEnabled) return '人体感应关闭';
    return this.humanDetected ? '人体感应联动中' : '人体感应待机';
  }

  formatAcRunState(): string {
    if (!this.dashboardSynced) return '未同步';
    return this.acCloudPower === 'ON' ? '运行' : '关闭';
  }

  formatAcCardState(): string {
    if (!this.dashboardSynced) return '空调未同步';
    return this.acCloudPower === 'ON' ? '目标湿度 ' + this.acCloudHumidityTarget.toFixed(0) + '%' : '空调已关闭';
  }

  formatAcSubtitle(): string {
    if (!this.dashboardSynced) return '空调未同步';
    return this.acCloudBrand + '空调 · ' + this.formatMode(this.acCloudMode) + ' · ' + this.acCloudTemp.toFixed(0) + '°C';
  }

  formatAcGridTitle(): string {
    if (!this.dashboardSynced) return '空调未同步';
    return this.acCloudBrand + ' · ' + this.formatMode(this.acCloudMode) + ' · ' + this.acCloudTemp.toFixed(0) + '°C';
  }

  formatOnlineCount(): string {
    return this.dashboardSynced ? this.onlineCount.toString() : '未同步';
  }

  formatOnlineRatio(): string {
    return this.dashboardSynced ? this.onlineCount.toString() + '/' + this.totalDeviceCount.toString() : '未同步';
  }

  formatCloudDeviceId(): string {
    return this.dashboardSynced && this.cloudDeviceId.length > 0 ? this.cloudDeviceId : '未同步';
  }

  formatCloudProductName(): string {
    return this.dashboardSynced && this.cloudProductName.length > 0 ? this.cloudProductName : '未同步';
  }

  formatCloudDeviceStatus(): string {
    return this.dashboardSynced ? this.cloudDeviceStatus : '未同步';
  }

  getCloudDeviceStatusColor(): string {
    if (!this.dashboardSynced) return Colors.TEXT_HINT;
    return this.cloudDeviceStatus === 'ONLINE' ? Colors.SUCCESS : Colors.DANGER;
  }

  getOnlineRatioColor(): string {
    return this.dashboardSynced && this.onlineCount > 0 ? Colors.SUCCESS : Colors.TEXT_HINT;
  }

  async toggleHomeLight(): Promise<void> {
    if (this.homeActionLoading) {
      return;
    }
    this.homeActionLoading = true;
    const nextStatus = this.lightCloudStatus === IoTDAEnums.LIGHT_STATUS_ON ? IoTDAEnums.LIGHT_STATUS_OFF : IoTDAEnums.LIGHT_STATUS_ON;
    try {
      await this.backendApi.setLight(nextStatus);
      this.lightCloudStatus = nextStatus;
      prompt.showToast({ message: nextStatus === IoTDAEnums.LIGHT_STATUS_ON ? '照明已开启' : '照明已关闭' });
      await this.refreshDashboard(false);
    } catch (err) {
      prompt.showToast({ message: '照明控制失败' });
    } finally {
      this.homeActionLoading = false;
    }
  }

  async toggleHomeDoor(): Promise<void> {
    if (this.homeActionLoading) {
      return;
    }
    this.homeActionLoading = true;
    const nextStatus = this.doorCloudStatus === IoTDAEnums.DOOR_STATUS_LOCKED ? IoTDAEnums.DOOR_STATUS_UNLOCKED : IoTDAEnums.DOOR_STATUS_LOCKED;
    try {
      await this.backendApi.setDoor(nextStatus);
      this.doorCloudStatus = nextStatus;
      prompt.showToast({ message: nextStatus === IoTDAEnums.DOOR_STATUS_LOCKED ? '门禁已上锁' : '门禁已解锁' });
      await this.refreshDashboard(false);
    } catch (err) {
      prompt.showToast({ message: '门禁控制失败' });
    } finally {
      this.homeActionLoading = false;
    }
  }

  async applyHomeScene(scene: string): Promise<void> {
    if (this.applyingScene.length > 0) {
      return;
    }
    this.applyingScene = scene;
    try {
      await this.backendApi.applyScene(scene);
      await this.refreshDashboard(false);
      prompt.showToast({ message: '场景已下发' });
    } catch (err) {
      prompt.showToast({ message: '场景下发失败' });
    } finally {
      this.applyingScene = '';
    }
  }

  build() {
    Column() {
      this.TopBar()

      Scroll() {
        Column() {
          this.HomeHero()
          this.EnvironmentCard()
          this.DirectControlPanel()
          this.SceneControlPanel()
          this.ConnectionCheckCard()
          this.CloudStatePanel()
          this.CoreControlGrid()
          this.LinkagePanel()
          Blank().height(20)
        }
        .padding({ left: 14, right: 14 })
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .onScroll((xOffset: number, yOffset: number) => {
        this.scrolled = yOffset;
      })

      this.BottomNavBar()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BACKGROUND)
  }

  @Builder
  TopBar() {
    Row() {
      Column() {
        Text('Harmonys')
          .fontSize(20)
          .fontWeight(700)
          .fontColor(Colors.TEXT_PRIMARY)
        Text('全屋智能控制台 · ' + this.currentTime)
          .fontSize(12)
          .fontColor(Colors.TEXT_HINT)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)

      Blank()

      Row() {
        Text('⏻')
          .fontSize(18)
          .fontColor(Colors.PRIMARY)
      }
      .width(36)
      .height(36)
      .borderRadius(18)
      .backgroundColor(Colors.PRIMARY_LIGHT)
      .justifyContent(FlexAlign.Center)
      .onClick(() => { this.logout(); })
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 48, bottom: 12 })
    .backgroundColor(this.scrolled > 20 ? '#FFFFFF' : 'transparent')
    .shadow(this.scrolled > 20 ? { radius: 4, color: '#10000000', offsetY: 2 } : { radius: 0, color: 'transparent', offsetY: 0 })
  }

  @Builder
  HomeHero() {
    Column() {
      Row() {
        Column() {
          Text(this.cloudDeviceName)
            .fontSize(18)
            .fontWeight(700)
            .fontColor('#FFFFFF')
          Text(this.cloudDeviceStatus === 'ONLINE' ? '设备在线 · 华为云IoTDA' : (this.cloudDeviceStatus === '未同步' ? '状态未同步 · 请刷新' : '设备离线 · 请检查网关'))
            .fontSize(12)
            .fontColor('#DDF7FF')
            .margin({ top: 5 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column() {
          Text(this.displayTemperatureHero)
            .fontSize(34)
            .fontWeight(700)
            .fontColor('#FFFFFF')
          Text(this.displayHumidityHero)
            .fontSize(12)
            .fontColor('#DDF7FF')
        }
      }
      .width('100%')

      Row() {
        this.HeroMetric('在线设备', this.displayOnlineCount, this.displayOnlineCount === '未同步' ? '' : '台')
        this.HeroMetric('人体感应', this.displayHumanState, '')
        this.HeroMetric('门禁', this.displayDoorState, '')
      }
      .width('100%')
      .margin({ top: 18 })
    }
    .width('100%')
    .padding(18)
    .borderRadius(18)
    .backgroundColor('#1976D2')
    .margin({ top: 10 })
    .shadow({ radius: 10, color: '#202876D2', offsetY: 4 })
  }

  @Builder
  HeroMetric(label: string, value: string, unit: string) {
    Column() {
      Text(value + unit)
        .fontSize(16)
        .fontWeight(700)
        .fontColor('#FFFFFF')
      Text(label)
        .fontSize(11)
        .fontColor('#DDF7FF')
        .margin({ top: 3 })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  EnvironmentCard() {
    Row() {
      Column() {
        Text('室内温度')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
        Text(this.displayTemperature)
          .fontSize(24)
          .fontWeight(600)
          .fontColor('#F97316')
          .margin({ top: 4 })
      }
      .layoutWeight(1)

      Divider().vertical(true).height(44).color(Colors.DIVIDER)

      Column() {
        Text('室内湿度')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
        Text(this.displayHumidity)
          .fontSize(24)
          .fontWeight(600)
          .fontColor(Colors.CLIMATE_ACCENT)
          .margin({ top: 4 })
      }
      .layoutWeight(1)

      Divider().vertical(true).height(44).color(Colors.DIVIDER)

      Column() {
        Text('灯光状态')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
        Text(this.displayLightState)
          .fontSize(22)
          .fontWeight(600)
          .fontColor(this.lightCloudStatus === 'ON' ? Colors.SUCCESS : Colors.TEXT_HINT)
          .margin({ top: 4 })
      }
      .layoutWeight(1)
    }
    .width('100%')
    .padding({ top: 18, bottom: 18, left: 8, right: 8 })
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 8, color: '#10000000', offsetY: 2 })
  }

  getStatusColor(status: string): string {
    if (status === '正常') return Colors.SUCCESS;
    if (status === '异常') return Colors.DANGER;
    if (status === '检测中') return Colors.WARNING;
    return Colors.TEXT_HINT;
  }

  @Builder
  DirectControlPanel() {
    Column() {
      Row() {
        Text('全屋直控')
          .fontSize(16)
          .fontWeight(700)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text(this.homeActionLoading ? '下发中' : '实时命令')
          .fontSize(11)
          .fontColor(this.homeActionLoading ? Colors.WARNING : Colors.TEXT_HINT)
      }
      .width('100%')

      Row() {
        this.DirectActionCard(
          '照明中心',
          this.displayLightState === '未同步' ? '灯光未同步' : '客厅灯光' + this.displayLightState,
          this.formatHumanLinkageState(),
          this.lightCloudStatus === 'ON' ? '关闭' : '开启',
          '💡',
          '#FFF7E6',
          Colors.LIGHT_ACCENT,
          () => { this.toggleHomeLight(); }
        )
        Blank().width(10)
        this.DirectActionCard(
          '智能门禁',
          this.displayDoorState === '未同步' ? '门禁未同步' : '门禁' + this.displayDoorState,
          '远程控制已接入',
          this.doorCloudStatus === 'LOCKED' ? '解锁' : '上锁',
          '🔒',
          '#F3F0FF',
          Colors.DOOR_ACCENT,
          () => { this.toggleHomeDoor(); }
        )
      }
      .width('100%')
      .margin({ top: 12 })

      Row() {
        Column() {
          Row() {
            Text('❄')
              .fontSize(24)
            Column() {
              Text('温湿度中心')
                .fontSize(14)
                .fontWeight(700)
                .fontColor(Colors.TEXT_PRIMARY)
              Text(this.displayAcSubtitle)
                .fontSize(11)
                .fontColor(Colors.TEXT_HINT)
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 10 })
            .layoutWeight(1)
            Text(this.displayAcRunState)
              .fontSize(12)
              .fontWeight(600)
              .fontColor(this.acCloudPower === 'ON' ? Colors.CLIMATE_ACCENT : Colors.TEXT_HINT)
          }
          .width('100%')

          Row() {
            this.SmallMetric('室温', this.displayTemperature, '#F97316')
            this.SmallMetric('湿度', this.displayHumidity, Colors.CLIMATE_ACCENT)
            this.SmallMetric('人体', this.displayHumanState, this.humanDetected ? Colors.SUCCESS : Colors.TEXT_HINT)
          }
          .width('100%')
          .margin({ top: 12 })
        }
        .layoutWeight(1)
        .padding(14)
        .borderRadius(14)
        .backgroundColor('#E6F7FF')
        .onClick(() => { this.navigateTo('pages/ClimatePage'); })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .padding(16)
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 8, color: '#10000000', offsetY: 2 })
  }

  @Builder
  DirectActionCard(title: string, stateText: string, subText: string, actionText: string, icon: string, bgColor: string, accentColor: string, onClick: () => void) {
    Column() {
      Row() {
        Text(icon)
          .fontSize(24)
        Blank()
        Text(actionText)
          .fontSize(12)
          .fontWeight(600)
          .fontColor(accentColor)
      }
      .width('100%')

      Text(title)
        .fontSize(14)
        .fontWeight(700)
        .fontColor(Colors.TEXT_PRIMARY)
        .margin({ top: 10 })
      Text(stateText)
        .fontSize(12)
        .fontColor(accentColor)
        .margin({ top: 5 })
      Text(subText)
        .fontSize(11)
        .fontColor(Colors.TEXT_HINT)
        .margin({ top: 4 })
    }
    .layoutWeight(1)
    .height(116)
    .padding(14)
    .borderRadius(14)
    .backgroundColor(bgColor)
    .alignItems(HorizontalAlign.Start)
    .onClick(onClick)
  }

  @Builder
  SmallMetric(label: string, value: string, color: string) {
    Column() {
      Text(value)
        .fontSize(15)
        .fontWeight(700)
        .fontColor(color)
      Text(label)
        .fontSize(10)
        .fontColor(Colors.TEXT_HINT)
        .margin({ top: 2 })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  SceneControlPanel() {
    Column() {
      Row() {
        Text('联动场景')
          .fontSize(16)
          .fontWeight(700)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text('一键下发多设备命令')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
      }
      .width('100%')

      Row() {
        this.SceneChip('舒适', 'COMFORT', '照明+空调', Colors.CLIMATE_ACCENT)
        Blank().width(8)
        this.SceneChip('离家', 'AWAY', '关灯+锁门', Colors.DOOR_ACCENT)
        Blank().width(8)
        this.SceneChip('睡眠', 'SLEEP', '低功耗', Colors.PRIMARY)
      }
      .width('100%')
      .margin({ top: 12 })
    }
    .width('100%')
    .padding(16)
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 8, color: '#10000000', offsetY: 2 })
  }

  @Builder
  SceneChip(label: string, scene: string, detail: string, color: string) {
    Column() {
      Text(this.applyingScene === scene ? '下发中' : label)
        .fontSize(13)
        .fontWeight(700)
        .fontColor(this.applyingScene === scene ? '#FFFFFF' : color)
      Text(detail)
        .fontSize(10)
        .fontColor(this.applyingScene === scene ? '#FFFFFF' : Colors.TEXT_HINT)
        .margin({ top: 3 })
    }
    .layoutWeight(1)
    .height(58)
    .borderRadius(12)
    .backgroundColor(this.applyingScene === scene ? color : '#F6F7F9')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.applyHomeScene(scene); })
  }

  @Builder
  ConnectionCheckCard() {
    Column() {
      Row() {
        Column() {
          Text('云端链路')
            .fontSize(15)
            .fontWeight(700)
            .fontColor(Colors.TEXT_PRIMARY)
        Text(this.connectionSummary + (this.connectionCheckTime ? ' · ' + this.connectionCheckTime : ''))
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
          .margin({ top: 3 })
        Text(this.syncDetail)
          .fontSize(10)
          .fontColor(this.dashboardSynced ? Colors.SUCCESS : Colors.DANGER)
          .margin({ top: 3 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button(this.checkingConnection ? '检测中' : '刷新')
          .fontSize(12)
          .fontColor('#FFFFFF')
          .height(32)
          .borderRadius(16)
          .backgroundColor(this.checkingConnection ? Colors.TEXT_HINT : Colors.PRIMARY)
          .enabled(!this.checkingConnection)
          .onClick(() => {
            this.checkConnections();
          })
      }
      .width('100%')
      .margin({ bottom: 12 })

      Row() {
        this.ConnectionPill('App后端', this.backendStatus)
        Blank().width(8)
        this.ConnectionPill('IoTDA', this.iotdaStatus)
        Blank().width(8)
        this.ConnectionPill('设备', this.deviceStatus)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 8, color: '#10000000', offsetY: 2 })
  }

  @Builder
  ConnectionPill(label: string, status: string) {
    Column() {
      Circle({ width: 9, height: 9 })
        .fill(this.getStatusColor(status))
      Text(label)
        .fontSize(11)
        .fontColor(Colors.TEXT_HINT)
        .margin({ top: 5 })
      Text(status)
        .fontSize(12)
        .fontWeight(500)
        .fontColor(this.getStatusColor(status))
        .margin({ top: 2 })
    }
    .layoutWeight(1)
    .height(70)
    .borderRadius(12)
    .backgroundColor(status === '正常' ? '#F0FDF4' : (status === '异常' ? '#FFF1F2' : '#FFF7E6'))
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  CloudStatePanel() {
    Column() {
      Row() {
        Text('云端状态详情')
          .fontSize(16)
          .fontWeight(700)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text('后端返回一致')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
      }
      .width('100%')

      this.StateLine('设备ID', this.displayCloudDeviceId, Colors.PRIMARY)
      this.StateLine('产品模型', this.displayCloudProductName, Colors.PRIMARY)
      this.StateLine('设备状态', this.displayCloudDeviceStatus, this.displayCloudDeviceStatus === 'ONLINE' ? Colors.SUCCESS : Colors.DANGER)
      this.StateLine('在线设备', this.displayOnlineRatio, this.displayOnlineRatio === '未同步' ? Colors.TEXT_HINT : Colors.SUCCESS)
      this.StateLine('温湿度', this.displayTemperature + ' / ' + this.displayHumidity, Colors.CLIMATE_ACCENT)
      this.StateLine('人体感应', this.displayHumanState, this.humanDetected ? Colors.SUCCESS : Colors.TEXT_HINT)
      this.StateLine('灯光', this.displayLightState, this.lightCloudStatus === 'ON' ? Colors.LIGHT_ACCENT : Colors.TEXT_HINT)
      this.StateLine('空调', this.displayAcState, Colors.CLIMATE_ACCENT)
      this.StateLine('门禁', this.displayDoorState, this.doorCloudStatus === 'LOCKED' ? Colors.DOOR_ACCENT : (this.doorCloudStatus === 'UNLOCKED' ? Colors.DANGER : Colors.TEXT_HINT))
      this.StateLine('自动上锁', this.doorAutoLock ? '开启' : '关闭', this.doorAutoLock ? Colors.SUCCESS : Colors.TEXT_HINT)
    }
    .width('100%')
    .padding(16)
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 12 })
    .shadow({ radius: 8, color: '#10000000', offsetY: 2 })
  }

  @Builder
  StateLine(label: string, value: string, color: string) {
    Row() {
      Text(label)
        .fontSize(12)
        .fontColor(Colors.TEXT_HINT)
        .width(72)
      Text(value)
        .fontSize(12)
        .fontWeight(500)
        .fontColor(color)
        .layoutWeight(1)
        .maxLines(2)
    }
    .width('100%')
    .padding({ top: 7, bottom: 7 })
    .border({ width: { bottom: 0.5 }, color: Colors.DIVIDER })
  }

  @Builder
  CoreControlGrid() {
    Column() {
      Row() {
        Text('核心控制')
          .fontSize(16)
          .fontWeight(700)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text('高效接入 · 可扩展')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
      }
      .width('100%')
      .margin({ top: 16, bottom: 10 })

      Row() {
        this.ControlCenterCard('照明中心', '远程开关 · 人体感应', this.displayLightState === '未同步' ? '灯光未同步' : '灯光' + this.displayLightState, '💡', '#FFF7E6', Colors.LIGHT_ACCENT, 'pages/LightingPage')
        Blank().width(10)
        this.ControlCenterCard('温湿度中心', this.displayAcSubtitle, this.displayAcCardState, '❄', '#E6F7FF', Colors.CLIMATE_ACCENT, 'pages/ClimatePage')
      }
      .width('100%')

      Row() {
        this.ControlCenterCard('智能门禁', '远程控制 · 自动上锁', this.displayDoorState === '未同步' ? '门禁未同步' : '门禁' + this.displayDoorState, '🔒', '#F3F0FF', Colors.DOOR_ACCENT, 'pages/DoorPage')
        Blank().width(10)
        this.ControlCenterCard('设备管理', '更多设备 · 扩展接入', this.displayOnlineCount === '未同步' ? '云端未同步' : this.displayOnlineCount + '台在线', '⚙', '#EEF2F7', Colors.PRIMARY, 'pages/DeviceManagePage')
      }
      .width('100%')
      .margin({ top: 10 })
    }
  }

  @Builder
  ControlCenterCard(title: string, subtitle: string, stateText: string, icon: string, bgColor: string, accentColor: string, page: string) {
    Column() {
      Row() {
        Text(icon)
          .fontSize(28)
        Blank()
        Circle({ width: 8, height: 8 })
          .fill(accentColor)
      }
      .width('100%')

      Text(title)
        .fontSize(15)
        .fontWeight(700)
        .fontColor(Colors.TEXT_PRIMARY)
        .margin({ top: 12 })
      Text(subtitle)
        .fontSize(11)
        .fontColor(Colors.TEXT_HINT)
        .margin({ top: 4 })
      Text(stateText)
        .fontSize(12)
        .fontWeight(500)
        .fontColor(accentColor)
        .margin({ top: 10 })
    }
    .layoutWeight(1)
    .height(138)
    .padding(14)
    .borderRadius(14)
    .backgroundColor(bgColor)
    .alignItems(HorizontalAlign.Start)
    .onClick(() => { this.navigateTo(page); })
  }

  @Builder
  LinkagePanel() {
    Column() {
      Row() {
        Text('智能联动')
          .fontSize(16)
          .fontWeight(700)
          .fontColor(Colors.TEXT_PRIMARY)
        Blank()
        Text('比赛功能覆盖')
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
      }
      .width('100%')

      this.LinkageRow('人体感应开灯', this.displayHumanState === '未同步' ? '等待云端同步人体感应状态' : (this.humanDetected ? '检测到人体，照明保持可用' : '未检测到人体，节能待机'), Colors.LIGHT_ACCENT)
      this.LinkageRow('多品牌空调兼容', '格力 / 海尔 / 美的控制参数统一下发', Colors.CLIMATE_ACCENT)
      this.LinkageRow('门禁远程安全', 'APP确认后下发门禁开关命令，后端审计留痕', Colors.DOOR_ACCENT)
    }
    .width('100%')
    .padding(16)
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 16 })
    .shadow({ radius: 8, color: '#10000000', offsetY: 2 })
  }

  @Builder
  LinkageRow(title: string, detail: string, color: string) {
    Row() {
      Circle({ width: 8, height: 8 })
        .fill(color)
        .margin({ right: 10 })
      Column() {
        Text(title)
          .fontSize(13)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
        Text(detail)
          .fontSize(11)
          .fontColor(Colors.TEXT_HINT)
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .margin({ top: 12 })
  }

  @Builder
  QuickDeviceRow() {
    Row() {
      this.QuickEntry('照明中心', '💡', '#FEF3C7', '#F59E0B', 'pages/LightingPage')
      Blank().width(10)
      this.QuickEntry('温湿度', '❄', '#CFFAFE', '#06B6D4', 'pages/ClimatePage')
      Blank().width(10)
      this.QuickEntry('门禁', '🔒', '#EDE9FE', '#8B5CF6', 'pages/DoorPage')
      Blank().width(10)
      this.QuickEntry('管理', '⚙', '#F3E8FF', '#A855F7', 'pages/DeviceManagePage')
    }
    .width('100%')
    .margin({ top: 14 })
  }

  @Builder
  QuickEntry(title: string, icon: string, bgColor: string, accentColor: string, page: string) {
    Column() {
      Text(icon)
        .fontSize(28)
      Text(title)
        .fontSize(11)
        .fontColor(Colors.TEXT_SECONDARY)
        .margin({ top: 6 })
    }
    .layoutWeight(1)
    .height(76)
    .borderRadius(14)
    .backgroundColor(bgColor)
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.navigateTo(page); })
  }

  @Builder
  SceneBanner() {
    Row() {
      Text('🎬')
        .fontSize(24)
      Column() {
        Text('场景模式')
          .fontSize(14)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
        Text('一键切换离家/睡眠/节能模式')
          .fontSize(12)
          .fontColor(Colors.TEXT_HINT)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10 })
      .layoutWeight(1)

      Row() {
        Text('使用场景')
          .fontSize(13)
          .fontColor(Colors.SCENE_ACCENT)
        Text(' ›')
          .fontSize(16)
          .fontColor(Colors.SCENE_ACCENT)
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(14)
    .backgroundColor('#ECFDF5')
    .margin({ top: 14 })
    .onClick(() => { this.navigateTo('pages/ScenePage'); })
  }

  @Builder
  DeviceSection(title: string, deviceList: DeviceInfo[], morePage: string) {
    if (deviceList.length === 0) {
      // 空状态不显示
    } else {
      Column() {
        Row() {
          Text(title)
            .fontSize(15)
            .fontWeight(600)
            .fontColor(Colors.TEXT_PRIMARY)
          Blank()
          Text('查看全部 ›')
            .fontSize(12)
            .fontColor(Colors.PRIMARY)
            .onClick(() => { this.navigateTo(morePage); })
        }
        .width('100%')
        .margin({ top: 18, bottom: 8 })

        ForEach(deviceList.slice(0, 3), (device: DeviceInfo, index: number) => {
          DeviceCard({
            device: device,
            onToggle: (d: DeviceInfo) => { this.handleDeviceToggle(d); }
          })
        }, (device: DeviceInfo) => device.id)
      }
    }
  }

  @Builder
  ManageEntry() {
    Row() {
      Text('📋')
        .fontSize(24)
      Column() {
        Text('设备管理')
          .fontSize(14)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
        Text('添加/删除设备，查看详细状态')
          .fontSize(12)
          .fontColor(Colors.TEXT_HINT)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10 })
      .layoutWeight(1)
      Text('›')
        .fontSize(18)
        .fontColor(Colors.TEXT_HINT)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(14)
    .backgroundColor(Colors.CARD_BG)
    .margin({ top: 16 })
    .onClick(() => { this.navigateTo('pages/DeviceManagePage'); })
  }

  @Builder
  BottomNavBar() {
    Row() {
      this.NavItem('控制中心', '⌂', true, () => {})
      this.NavItem('照明', '💡', false, () => { this.navigateTo('pages/LightingPage'); })
      this.NavItem('温湿度', '❄', false, () => { this.navigateTo('pages/ClimatePage'); })
      this.NavItem('门禁', '🔒', false, () => { this.navigateTo('pages/DoorPage'); })
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 8, bottom: 24 })
    .backgroundColor(Colors.CARD_BG)
    .shadow({ radius: 10, color: '#15000000', offsetY: -2 })
  }

  @Builder
  NavItem(title: string, icon: string, active: boolean, onClick: () => void) {
    Column() {
      Text(icon)
        .fontSize(22)
      Text(title)
        .fontSize(10)
        .fontColor(active ? Colors.PRIMARY : Colors.TEXT_HINT)
        .margin({ top: 2 })
    }
    .layoutWeight(1)
    .height(56)
    .justifyContent(FlexAlign.Center)
    .borderRadius(12)
    .backgroundColor(active ? Colors.PRIMARY_LIGHT : 'transparent')
    .onClick(onClick)
  }
}
