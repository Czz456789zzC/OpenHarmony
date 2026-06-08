import router from '@ohos.router';
import prompt from '@ohos.prompt';
import { PreferencesHelper } from '../data/PreferencesHelper';
import { Colors } from '../utils/Constants';
import { SecureBackendApi } from '../utils/SecureBackendApi';

@Entry
@Component
struct LoginPage {
  @State username: string = '';
  @State password: string = '';
  @State showPassword: boolean = false;
  @State isLoading: boolean = false;
  @State errorMsg: string = '';
  private prefsHelper: PreferencesHelper = PreferencesHelper.getInstance();
  private backendApi: SecureBackendApi = SecureBackendApi.getInstance();
  private context: Context = getContext(this);

  async aboutToAppear(): Promise<void> {
    await this.prefsHelper.init(this.context);
    
    const isLoggedIn = await this.prefsHelper.getIsLoggedIn();
    if (isLoggedIn) {
      const token = await this.prefsHelper.getSecureBackendToken();
      if (token) {
        this.backendApi.setToken(token);
        router.replaceUrl({ url: 'pages/Index' });
      }
    }
  }

  async handleLogin(): Promise<void> {
    if (this.username.trim() === '') {
      this.errorMsg = '请输入用户名';
      return;
    }
    if (this.password.trim() === '') {
      this.errorMsg = '请输入密码';
      return;
    }

    this.isLoading = true;
    this.errorMsg = '';

    try {
      const token = await this.backendApi.login(this.username.trim(), this.password.trim());
      await this.prefsHelper.saveSecureBackendToken(token);
      this.isLoading = false;
      prompt.showToast({ message: '登录成功！' });
      router.replaceUrl({ url: 'pages/Index' });
    } catch (err) {
      this.isLoading = false;
      const error = err as Error;
      this.errorMsg = `登录失败: ${error.message}`;
      prompt.showToast({ message: this.errorMsg });
    }
  }

  build() {
    Column() {
      Column() {
        Row() {
          Text('H')
            .fontSize(36)
            .fontWeight(700)
            .fontColor('#FFFFFF')
        }
        .width(72)
        .height(72)
        .borderRadius(20)
        .backgroundColor(Colors.PRIMARY)
        .justifyContent(FlexAlign.Center)
        .shadow({
          radius: 12,
          color: '#404A90D9',
          offsetY: 4
        })

        Text('Harmonys 智能家居')
          .fontSize(24)
          .fontWeight(700)
          .fontColor(Colors.TEXT_PRIMARY)
          .margin({ top: 20 })

        Text('华为云IoTDA智能家居控制系统')
          .fontSize(14)
          .fontColor(Colors.TEXT_HINT)
          .margin({ top: 6 })
      }
      .margin({ top: 80 })

      Column() {
        Row() {
          Text('👤')
            .fontSize(18)
            .margin({ right: 10 })
          TextInput({ placeholder: '请输入用户名', text: this.username })
            .fontSize(15)
            .placeholderColor(Colors.TEXT_HINT)
            .backgroundColor('transparent')
            .layoutWeight(1)
            .onChange((value: string) => {
              this.username = value;
              this.errorMsg = '';
            })
        }
        .width('100%')
        .height(50)
        .padding({ left: 16, right: 16 })
        .borderRadius(12)
        .backgroundColor('#F5F5F5')
        .margin({ bottom: 16 })

        Row() {
          Text('🔑')
            .fontSize(18)
            .margin({ right: 10 })
          TextInput({ placeholder: '请输入密码', text: this.password })
            .fontSize(15)
            .placeholderColor(Colors.TEXT_HINT)
            .type(this.showPassword ? InputType.Normal : InputType.Password)
            .backgroundColor('transparent')
            .layoutWeight(1)
            .onChange((value: string) => {
              this.password = value;
              this.errorMsg = '';
            })
          Text(this.showPassword ? '👁' : '👁‍🗨')
            .fontSize(18)
            .margin({ left: 10 })
            .onClick(() => {
              this.showPassword = !this.showPassword;
            })
        }
        .width('100%')
        .height(50)
        .padding({ left: 16, right: 16 })
        .borderRadius(12)
        .backgroundColor('#F5F5F5')

        if (this.errorMsg !== '') {
          Text(this.errorMsg)
            .fontSize(13)
            .fontColor(Colors.DANGER)
            .margin({ top: 12 })
            .width('100%')
        }

        Button(this.isLoading ? '登录中...' : '登 录')
          .fontSize(16)
          .fontWeight(600)
          .fontColor('#FFFFFF')
          .width('100%')
          .height(50)
          .borderRadius(12)
          .backgroundColor(this.isLoading ? Colors.PRIMARY_LIGHT : Colors.PRIMARY)
          .margin({ top: 24 })
          .enabled(!this.isLoading)
          .onClick(() => {
            this.handleLogin();
          })

        Row() {
          Text('🛡')
            .fontSize(14)
          Text(' 安全云函数中转，App零云密钥')
            .fontSize(12)
            .fontColor(Colors.TEXT_HINT)
        }
        .margin({ top: 16 })
        .justifyContent(FlexAlign.Center)
        
        Column() {
          Text('默认账号：')
            .fontSize(12)
            .fontColor(Colors.TEXT_SECONDARY)
            .width('100%')
            .margin({ bottom: 4 })
          
          Text('用户名: admin')
            .fontSize(11)
            .fontColor(Colors.TEXT_HINT)
            .width('100%')
            .margin({ bottom: 2 })
          
          Text('密码: admin')
            .fontSize(11)
            .fontColor(Colors.TEXT_HINT)
            .width('100%')
            .margin({ bottom: 2 })
          
          Text('华为云AK/SK仅保存在云函数环境变量')
            .fontSize(11)
            .fontColor(Colors.TEXT_HINT)
            .width('100%')
            .margin({ top: 8 })
        }
        .width('100%')
        .padding(12)
        .borderRadius(8)
        .backgroundColor('#F0F8FF')
        .margin({ top: 16 })
      }
      .width('100%')
      .padding({ left: 24, right: 24 })
      .margin({ top: 48 })

      Blank()

      Text('苏州未来网络研究院有限公司')
        .fontSize(12)
        .fontColor(Colors.TEXT_HINT)
        .margin({ bottom: 16 })
      Text('第十五届中国软件杯大赛参赛作品')
        .fontSize(12)
        .fontColor(Colors.TEXT_HINT)
        .margin({ bottom: 32 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BACKGROUND)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
