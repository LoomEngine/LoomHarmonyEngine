import { common, EnvironmentCallback } from '@kit.AbilityKit';
import {
  RNOHPackage, RNInstancesCoordinator, RNOHLogger, StandardRNOHLogger, RNOHCoreContext, RNPackageContext
} from '@rnoh/react-native-openharmony';
import { WrappedCustomRNComponentBuilder } from '@rnoh/react-native-openharmony/src/main/ets/RNOH';
import { BusinessError } from "@kit.BasicServicesKit";
import { DefaultHttpClient, HttpClient } from "@rnoh/react-native-openharmony/src/main/ets/HttpClient";
import { window } from '@kit.ArkUI';
import { DynamicLoomEngineHostManager } from './host/DynamicLoomEngineHostManager';
import { DynamicLoomEngineHost } from './host/DynamicLoomEngineHost';

export class LoomEngine {
  context: common.UIAbilityContext
  commonSource: string
  getPackages: (ctx: RNPackageContext) => Array<RNOHPackage>
  jsMainModuleName: string
  RNOHWorkerScriptUrl: string | undefined
  customComponentBuilder: WrappedCustomRNComponentBuilder
  defaultBackPressHandler: () => void
  arkTsComponentNames: Array<string> = []
  constructor(
    context: common.UIAbilityContext,
    commonSource: string,
    getPackages: (ctx: RNPackageContext) => Array<RNOHPackage>,
    jsMainModuleName: string,
    RNOHWorkerScriptUrl: string | undefined,
    customComponentBuilder: WrappedCustomRNComponentBuilder,
    defaultBackPressHandler: () => void,
    arkTsComponentNames: Array<string> = []
  ) {
    this.context = context
    this.commonSource = commonSource
    this.getPackages = getPackages
    this.jsMainModuleName = jsMainModuleName
    this.customComponentBuilder = customComponentBuilder
    this.RNOHWorkerScriptUrl = RNOHWorkerScriptUrl
    this.defaultBackPressHandler = defaultBackPressHandler
    this.arkTsComponentNames = arkTsComponentNames

    let envCallback: EnvironmentCallback = {
      onConfigurationUpdated(config) {
        let fontSizeScale = config.fontSizeScale;
        AppStorage.setOrCreate('fontSizeScale', fontSizeScale);
      },
      onMemoryLevel(level) {
        console.log(`onMemoryLevel level: ${level}`);
      }
    };
    try {
      let applicationContext = this.context.getApplicationContext();
      let callbackId = applicationContext.on('environment', envCallback);
      console.log(`callbackId: ${callbackId}`);
    } catch (paramError) {
      console.error(`error: ${(paramError as BusinessError).code}, ${(paramError as BusinessError).message}`);
    }
    this.logger = this.createLogger()
    try {
      this.rnInstancesCoordinator = RNInstancesCoordinator.create({
        logger: this.logger,
        uiAbilityContext: this.context,
        defaultBackPressHandler: this.defaultBackPressHandler,
        rnohWorkerScriptUrl: this.RNOHWorkerScriptUrl,

      }, {
        disableCleaningRNInstances: this.onShouldDisableCleaningRNInstances(),
        launchURI: undefined,
        onGetPackagerClientConfig: (buildMode) => buildMode === "DEBUG" ? {
          host: "localhost",
          port: 8081
        } : undefined,
        defaultHttpClient: this.onCreateDefaultHttpClient(),
      })
    } catch (e) {
      console.error(e)
    }

    this.rnCoreContext = this.rnInstancesCoordinator?.getRNOHCoreContext()
  }

  private enableEngineLog: boolean = false

  private rnInstancesCoordinator?: RNInstancesCoordinator;
  private rnCoreContext?: RNOHCoreContext

  private logger?: RNOHLogger


  setEnableEngineLog(enableEngineLog: boolean) {
    this.enableEngineLog = enableEngineLog
  }

  initEngine() {


    DynamicLoomEngineHostManager.getInstance().setLogEnable(this.enableEngineLog)
    new DynamicLoomEngineHost(this).prepareHostSync((host) => {
      try {
        DynamicLoomEngineHostManager.getInstance().addReadyHostToPool(host)
      } catch (error) {
      }
    })
  }
  /**
   * @returns HttpClient shared by RNInstances
   */
  private onCreateDefaultHttpClient(): undefined | HttpClient {
    return new DefaultHttpClient({ logger: this.logger });
  }

  private createLogger(): RNOHLogger {
    return new StandardRNOHLogger();
  }

  private onShouldDisableCleaningRNInstances(): boolean {
    return true;
  }

  getRNCoreContext() {
    return this.rnCoreContext
  }

  getRNInstancesCoordinator() {
    return this.rnInstancesCoordinator
  }

  getLogger() {
    return this.logger
  }

  /**
   * @throws
   */
  async onAppSetup(windowStage: window.WindowStage) {
    const mainWindow = await windowStage.getMainWindow();
    const onWindowSizeChange = (windowSize: window.Size) => {
      this.rnInstancesCoordinator?.onWindowSizeChange(windowSize);
    }
    mainWindow.on('windowSizeChange', onWindowSizeChange);
  }

}

export class LoomEngineBuilder {
  private context: common.UIAbilityContext;
  private commonSource: string = "common.harmony.bundle"
  private jsMainModuleName: string = ""
  private getPackages: (ctx: RNPackageContext) => Array<RNOHPackage> = (ctx) => []
  private enableEngineLog: boolean = false
  private RNOHWorkerScriptUrl: string | undefined
  private customComponentBuilder: WrappedCustomRNComponentBuilder
  private arkTsComponentNames: Array<string> = []

  private defaultBackPressHandler: () => void = () => {
    // do nothing
  }

  constructor(context: common.UIAbilityContext, customComponentBuilder: WrappedCustomRNComponentBuilder) {
    this.context = context
    this.customComponentBuilder = customComponentBuilder
  }

  setCommonSource(commonSource: string): LoomEngineBuilder {
    this.commonSource = commonSource
    return this
  }

  setGetPackages(getPackages: (ctx: RNPackageContext) => Array<RNOHPackage>): LoomEngineBuilder {
    this.getPackages = getPackages
    return this
  }

  setEnableEngineLog(enableEngineLog: boolean): LoomEngineBuilder {
    this.enableEngineLog = enableEngineLog
    return this
  }

  setRNOHWorkerScriptUrl(RNOHWorkerScriptUrl: string): LoomEngineBuilder {
    this.RNOHWorkerScriptUrl = RNOHWorkerScriptUrl
    return this
  }

  setJSMainModuleName(jsMainModuleName: string): LoomEngineBuilder {
    this.jsMainModuleName = jsMainModuleName
    return this
  }

  setDefaultBackPressHandler(defaultBackPressHandler: () => void): LoomEngineBuilder {
    this.defaultBackPressHandler = defaultBackPressHandler
    return this
  }

  setArkTsComponentNames(arkTsComponentNames: Array<string>): LoomEngineBuilder {
    this.arkTsComponentNames = arkTsComponentNames
    return this
  }

  build(): LoomEngine {
    let engine = new LoomEngine(this.context, this.commonSource, this.getPackages, this.jsMainModuleName,
      this.RNOHWorkerScriptUrl, this.customComponentBuilder, this.defaultBackPressHandler, this.arkTsComponentNames)
    if (this.enableEngineLog) {
      engine.setEnableEngineLog(this.enableEngineLog)
    }
    return engine
  }
}