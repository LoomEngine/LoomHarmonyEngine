# LoomEngine (HarmonyOS)

`LoomEngine` 是一款专为 HarmonyOS 打造的高性能 React Native 容器框架。它在 `react-native-openharmony` (RNOH) 的基础上，通过自研的 **Host 实例缓冲池** 和 **智能回收机制**，解决了跨端框架在鸿蒙端启动慢、资源开销大的痛点。

## 核心能力

- **⚡️ 极速启动**: 内置 `DynamicLoomEngineHostManager`，支持后台预热 RN 实例。页面跳转时直接从池中提取已 Ready 的 Host，实现“秒开”体验。
- **♻️ 智能实例管理**: 
    - **引用计数**: 自动追踪 Host 使用情况，确保资源在无人使用时准确释放。
    - **自动补充**: 每次消费实例后，引擎会自动在后台补充新的 Ready 实例，保持缓冲池水位。
    - **脏缓存复用**: 针对相同 Bundle 的多次访问，支持缓存复用逻辑，提升二次进入速度。
- **🧩 声明式组件**: 提供 `LoomEnginePage` (基于 ArkUI `ComponentV2`)，无缝集成到鸿蒙原生页面布局中。
- **🛠️ 调试友好**: 内置 `DevLoomEngineHost`，支持断点调试、热更新、实时加载进度展示。
- **📡 原生通信能力**: 
    - 预置 `loom-bundle-changed` 设备事件，方便 Bundle 动态切换。
    - 完善的 `EnvironmentCallback` 适配，支持字体缩放、内存水位监听。

## 快速集成

### 1. 配置依赖
在 `oh-package.json5` 中添加：

```json5
"dependencies": {
  "loomengine": "file:../LoomEngine",
  "@rnoh/react-native-openharmony": "file:../node_modules/@react-native-oh/react-native-harmony/react_native_openharmony.har"
}
```

### 2. 引擎初始化
在您的 `EntryAbility` 中全局初始化引擎：

```typescript
import { LoomEngineBuilder } from 'loomengine';

export default class EntryAbility extends UIAbility {
  private loomEngine: LoomEngine | null = null;

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.loomEngine = new LoomEngineBuilder(this.context, this.customComponentBuilder)
      .setJSMainModuleName("index")
      .setCommonSource("common.harmony.bundle") // 公共包
      .setEnableEngineLog(true) // 开启日志
      .build();

    this.loomEngine.onAppSetup(windowStage);
    this.loomEngine.initEngine(); // 启动预热池
  }

  @Builder
  customComponentBuilder(ctx: any) {
    // 注册您的自定义组件
  }
}
```

### 3. 页面渲染
直接在 ArkTS 页面中使用 `LoomEnginePage`：

```typescript
import { LoomEnginePage, RNBundle, ScriptType } from 'loomengine';

@Entry
@ComponentV2
struct RNContainer {
  @Local engine: LoomEngine = GlobalContext.getEngine(); // 假设您存放在全局

  build() {
    Column() {
      LoomEnginePage({
        loomEngine: this.engine,
        rnBundle: {
          appName: "SampleApp",
          scriptType: ScriptType.FILE,
          scriptSource: "/data/storage/el2/base/files/index.bundle"
        },
        devSupport: false, // 生产环境关闭开发模式以使用实例池
        initialProps: { "theme": "dark" }
      })
    }
    .width('100%')
    .height('100%')
  }
}
```

## 技术详解

### 实例池生命周期
1. **Prepare**: `LoomEngine.initEngine()` 启动后，会自动创建一个 `DynamicLoomEngineHost` 并将其置入池中。
2. **Pull**: `LoomEnginePage` 在 `aboutToAppear` 时从池中获取实例。若池空，则同步创建。
3. **Dirty**: 被领取的实例标记为 `DIRTY`。
4. **Release**: 页面销毁时调用 `releaseHost`，管理器根据引用计数决定将其 `clear()` 还是归还池中。

## API 概览

| 组件/类 | 说明 |
| :--- | :--- |
| `LoomEngine` | 引擎核心管理器，负责 RN 实例调度。 |
| `LoomEngineBuilder` | 链式构建器，用于配置引擎环境。 |
| `LoomEnginePage` | 鸿蒙端展示 RN 内容的 UI 容器组件。 |
| `RNBundle` | 描述 Bundle 信息的接口（支持 `ASSETS`, `FILE`, `NETWORK`）。 |

---
*注：本项目基于 HarmonyOS NEXT 开发，UI 渲染层已适配 `ComponentV2`。*
