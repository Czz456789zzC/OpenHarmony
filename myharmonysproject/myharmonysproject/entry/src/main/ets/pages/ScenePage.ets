import router from '@ohos.router';
import { SceneMode, SceneAction } from '../model/SceneModel';
import { PreferencesHelper } from '../data/PreferencesHelper';
import { Colors } from '../utils/Constants';

@Entry
@Component
struct ScenePage {
  @State activeScene: string = '';
  @State showConfirm: boolean = false;
  @State pendingScene: string = '';
  @State pendingSceneName: string = '';
  private prefsHelper: PreferencesHelper = PreferencesHelper.getInstance();

  async aboutToAppear(): Promise<void> {
    await this.prefsHelper.init(getContext(this));
    let saved = await this.prefsHelper.getSceneConfig('active');
    if (saved !== '') {
      this.activeScene = saved;
    }
  }

  async activateScene(sceneId: string): Promise<void> {
    this.activeScene = sceneId;
    await this.prefsHelper.saveSceneConfig('active', sceneId);
  }

  getSceneItems(): Array<[string, string, string, string, string[]]> {
    return [
      ['home', '居家模式', '🏠', '开启所有常用设备，营造舒适居家环境', ['开客厅灯 80%', '开走廊灯 40%', '空调设为25°C', '门禁保持上锁']],
      ['away', '离家模式', '🚪', '关闭所有设备，开启安防监控', ['关闭所有灯光', '关闭所有空调', '门禁自动上锁', '安防摄像头开启']],
      ['sleep', '睡眠模式', '🌙', '关闭大部分设备，保留夜灯', ['关闭客厅灯', '关闭厨房灯', '走廊灯调至10%', '空调设为睡眠模式']],
      ['energy_save', '节能模式', '🌿', '优化设备运行，减少能源消耗', ['灯光亮度降至60%', '空调温度调至26°C', '关闭不必要的电器', '窗帘关闭隔热']],
      ['party', '聚会模式', '🎉', '营造明亮热闹的氛围', ['所有灯光开至100%', '空调设为24°C', '打开背景音乐', '门禁保持解锁']],
      ['security', '安防模式', '🛡', '增强安全监控级别', ['所有门禁上锁', '摄像头全部开启', '人体传感器全启用', '异常推送告警']]
    ];
  }

  build() {
    Stack() {
      Column() {
        this.HeaderSection()

        Scroll() {
          Column() {
            Text('选择场景模式')
              .fontSize(14)
              .fontWeight(600)
              .fontColor(Colors.TEXT_PRIMARY)
              .width('100%')
              .margin({ top: 14, bottom: 10 })

            ForEach(this.getSceneItems(), (item: Array<string | string[]>) => {
              this.SceneCard(
                item[0] as string,
                item[1] as string,
                item[2] as string,
                item[3] as string,
                item[4] as string[]
              )
            }, (item: Array<string | string[]>) => item[0] as string)

            Blank().height(20)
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

      Text('场景模式')
        .fontSize(20)
        .fontWeight(600)
        .fontColor(Colors.TEXT_PRIMARY)
        .margin({ left: 12 })

      Blank()

      Text('设备联动控制')
        .fontSize(12)
        .fontColor(Colors.TEXT_HINT)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 48, bottom: 14 })
    .backgroundColor(Colors.CARD_BG)
  }

  @Builder
  SceneCard(sceneId: string, name: string, icon: string, desc: string, actions: string[]) {
    Column() {
      Row() {
        Text(icon)
          .fontSize(36)
        Column() {
          Text(name)
            .fontSize(16)
            .fontWeight(600)
            .fontColor(Colors.TEXT_PRIMARY)
          Text(desc)
            .fontSize(12)
            .fontColor(Colors.TEXT_HINT)
            .margin({ top: 2 })
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 14 })
        .layoutWeight(1)

        // 激活状态标签
        if (this.activeScene === sceneId) {
          Text('运行中')
            .fontSize(11)
            .fontColor('#FFFFFF')
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(10)
            .backgroundColor(Colors.SUCCESS)
        } else {
          Text('一键执行')
            .fontSize(11)
            .fontColor(Colors.PRIMARY)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(10)
            .backgroundColor(Colors.PRIMARY_LIGHT)
            .onClick(() => {
              this.pendingScene = sceneId;
              this.pendingSceneName = name;
              this.showConfirm = true;
            })
        }
      }
      .width('100%')

      // 场景动作列表
      if (this.activeScene === sceneId) {
        Column() {
          ForEach(actions, (action: string) => {
            Row() {
              Circle({ width: 6, height: 6 })
                .fill(Colors.SUCCESS)
                .margin({ right: 8 })
              Text(action)
                .fontSize(12)
                .fontColor(Colors.TEXT_SECONDARY)
            }
            .width('100%')
            .padding({ top: 4, bottom: 4 })
          }, (action: string, index: number) => index.toString())
        }
        .width('100%')
        .padding({ top: 12, left: 50 })
        .margin({ top: 8 })
        .border({ width: { top: 0.5 }, color: Colors.DIVIDER })
      }
    }
    .width('100%')
    .padding(16)
    .borderRadius(14)
    .backgroundColor(this.activeScene === sceneId ? '#F0FDF4' : Colors.CARD_BG)
    .margin({ bottom: 10 })
    .border({
      width: this.activeScene === sceneId ? 1.5 : 0,
      color: this.activeScene === sceneId ? Colors.SUCCESS : 'transparent'
    })
    .shadow({ radius: 4, color: '#08000000', offsetY: 1 })
  }

  @Builder
  ConfirmDialog() {
    Column() {
      Column() {
        Text('切换场景模式')
          .fontSize(18)
          .fontWeight(600)
          .fontColor(Colors.TEXT_PRIMARY)
          .margin({ bottom: 6 })
        Text('即将切换到「' + this.pendingSceneName + '」')
          .fontSize(14)
          .fontColor(Colors.TEXT_HINT)
          .margin({ bottom: 6 })
        Text('相关设备将自动联动调整')
          .fontSize(12)
          .fontColor(Colors.PRIMARY)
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
            .onClick(() => { this.showConfirm = false; })
          Blank().width(12)
          Text('确认切换')
            .fontSize(15)
            .fontWeight(600)
            .fontColor('#FFFFFF')
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(22)
            .backgroundColor(Colors.SCENE_ACCENT)
            .onClick(() => {
              this.activateScene(this.pendingScene);
              this.showConfirm = false;
            })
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
    .onClick(() => { this.showConfirm = false; })
  }
}
