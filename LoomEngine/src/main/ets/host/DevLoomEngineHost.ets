import {
  AnyJSBundleProvider,
  buildRNComponentForTag,
  LogBoxDialog,
  LogBoxTurboModule,
  MetroJSBundleProvider,
  RNComponentContext, RNOHContext,
  RNOHError,
  SurfaceProps,
  TraceJSBundleProviderDecorator } from "@rnoh/react-native-openharmony";
import { RecyclerLoomEngineHost } from "./RecyclerLoomEngineHost";

@ObservedV2
export class DevLoomEngineHost extends RecyclerLoomEngineHost {
  private devProvider?: TraceJSBundleProviderDecorator

  @Trace
  isShow: boolean = false

  private appName?: string

  private cleanUpCallbacks: (() => void)[] = [];
  protected getUseDeveloperSupport(): boolean {
    return true
  }

  async prepareDevHost(appName: string,initialProps: SurfaceProps): Promise<boolean> {
    await this.getRNInstance()
    this.appName = appName
    let rnCoreContext = this.rnCoreContext
    if (!rnCoreContext) throw new Error("RN Core Context is not initialized")
    this.devProvider = new TraceJSBundleProviderDecorator(
      new AnyJSBundleProvider([
        MetroJSBundleProvider.fromServerIp("localhost", 8081), // used during E2E testing
        new MetroJSBundleProvider(),
      ]), rnCoreContext.logger)
    await this.setupSurfaceAndContext(initialProps)
    this.isShow = await this.getIsLoaded(appName)
    return this.isShow
  }


  private getBundleExecutionStatus() {
    return this.rnInstance?.getBundleExecutionStatus(this.devProvider?.getURL())
  }

  private async getIsLoaded(appName: string) {
    let loaded = false
    const jsBundleExecutionStatus = this.getBundleExecutionStatus()
    if (this.devProvider && jsBundleExecutionStatus === undefined) {
      await this.rnInstance?.runJSBundle(this.devProvider)
      loaded = true
      return loaded
    }

    // Wait until bundle execution completes
    if (jsBundleExecutionStatus !== "DONE") {
      this.cleanUpCallbacks.push(this.rnInstance!!.subscribeToLifecycleEvents("JS_BUNDLE_EXECUTION_FINISH",
        (args) => {
          if (args.appKeys.includes(appName)) {
            loaded = true
          }
        }))
    } else {
      loaded = true
    }
    return loaded
  }

  async setupSurfaceAndContext(initialProps: SurfaceProps) {
    let instance = this.rnInstance
    let rnCoreContext = this.rnCoreContext
    if (!rnCoreContext) throw new Error("RN Core Context is not initialized")

    this.ctx = new RNComponentContext(
      RNOHContext.fromCoreContext(rnCoreContext, instance),
      this.getCustomComponentBuilder(),
      wrapBuilder(buildRNComponentForTag),
      new Map()
    )
    // Initialize log box dialog for RN error/warning messages
    let logBoxDialogController = new CustomDialogController({
      cornerRadius: 0,
      customStyle: true,
      alignment: DialogAlignment.TopStart,
      backgroundColor: Color.Transparent,
      builder: LogBoxDialog({
        ctx: this.ctx,
        rnInstance: this.rnInstance,
        initialProps: initialProps
      })
    })

    // Subscribe to log box and reload events
    if (this.rnInstance) {
      this.cleanUpCallbacks.push(this.rnInstance.getTurboModule<LogBoxTurboModule>(LogBoxTurboModule.NAME).eventEmitter.subscribe("SHOW",
        () => logBoxDialogController.open()))
      this.cleanUpCallbacks.push(this.rnInstance.getTurboModule<LogBoxTurboModule>(LogBoxTurboModule.NAME).eventEmitter.subscribe("HIDE",
        () => logBoxDialogController.close()))
    }
    if (this.ctx) {
      this.cleanUpCallbacks.push(this.ctx.devToolsController.eventEmitter.subscribe("RELOAD", async () => {
        await this.reload(initialProps);
      }))
    }

  }

  private async reload(initialProps: SurfaceProps) {
    if (!this.appName) return
    try {
      this.isShow = false
      this.cleanUpCallbacks.forEach(cleanUp => cleanUp())
      this.rnInstance = await this.rnCoreContext!.reloadRNInstance(this.rnInstance);
      await this.setupSurfaceAndContext(initialProps);
      this.isShow = await this.getIsLoaded(this.appName)
    } catch (err) {
      if (err instanceof RNOHError) {
        this.rnCoreContext!.reportRNOHError(err)
      } else if (typeof err === "string") {
        this.rnCoreContext!.logger.error(err)
      } else if (err instanceof Error) {
        this.rnCoreContext!.logger.error(err.message)
      } else {
        this.rnCoreContext!.logger.error("Fatal exception")
      }
    }
  }
  resetCleanUpCallback() {
    this.cleanUpCallbacks.forEach(cleanUp => cleanUp())
  }
}