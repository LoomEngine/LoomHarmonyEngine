import { common } from "@kit.AbilityKit";
import {
  buildRNComponentForTag,
  JSBundleProvider,
  ResourceJSBundleProvider,
  RNComponentContext,
  RNInstance,
  RNOHContext,
  RNOHCoreContext,
  RNOHLogger,
  RNOHPackage,
  RNPackageContext,
  StandardRNOHLogger,
  RNOHError
} from "@rnoh/react-native-openharmony";
import { WrappedCustomRNComponentBuilder } from "@rnoh/react-native-openharmony/src/main/ets/RNOH";
import { LoomEngine } from "../LoomEngine";

export abstract class LoomEngineHost {

  protected rnInstance?: RNInstance

  protected ctx?: RNComponentContext


  protected rnCoreContext?: RNOHCoreContext

  private createRNPackages: (ctx: RNPackageContext) => Array<RNOHPackage>

  private arkTsComponentNames: Array<string> = []

  constructor(loomEngine: LoomEngine) {
    this.rnCoreContext = loomEngine.getRNCoreContext()
    this.createRNPackages = loomEngine.getPackages
    this.arkTsComponentNames = loomEngine.arkTsComponentNames
  }

  getRNComponentContext() {
    return this.ctx
  }

  getCurrentInstance() {
    return this.rnInstance
  }

  async getRNInstance(): Promise<RNInstance> {
    let instance = this.rnInstance
    let rnCoreContext = this.rnCoreContext
    if (!rnCoreContext) throw new Error("RN Core Context is not initialized")

    if (this.getUseDeveloperSupport()) {
      try {
        instance = await rnCoreContext.createAndRegisterRNInstance({
          createRNPackages: this.createRNPackages,
          enableNDKTextMeasuring: true,
          enableBackgroundExecutor: false,
          enableCAPIArchitecture: true,
          enableDebugger: this.getUseDeveloperSupport(),
          arkTsComponentNames: this.arkTsComponentNames,
        })
      } catch (e) {
        this.reportError(e)
      }

      this.rnInstance = instance

      return instance!!
    } else {
      if (this.rnInstance) return this.rnInstance
      try {
        instance = await rnCoreContext.createAndRegisterRNInstance({
          createRNPackages: this.createRNPackages,
          enableNDKTextMeasuring: true,
          enableBackgroundExecutor: false,
          enableCAPIArchitecture: true,
          arkTsComponentNames: this.arkTsComponentNames
        })
      } catch (e) {
        this.reportError(e)
      }
      this.rnInstance = instance
    }
    if (instance) return instance
    throw new Error("RN Instance is not created")
  }

  private reportError(err: Error) {
    if (err instanceof RNOHError) {
      this.rnCoreContext?.reportRNOHError(err)
    } else if (typeof err === "string") {
      this.rnCoreContext?.logger.error(err)
    } else if (err instanceof Error) {
      this.rnCoreContext?.logger.error(err.message)
    } else {
      this.rnCoreContext?.logger.error("Fatal exception")
    }
  }

  // getCurrentRNInstance() {
  //   return this.rnInstance
  // }

  protected async createReactContextInBackground(): Promise<void> {
    let rnCoreContext = this.rnCoreContext
    let instance = await this.getRNInstance()

    this.ctx = new RNComponentContext(
      RNOHContext.fromCoreContext(rnCoreContext, instance),
      this.getCustomComponentBuilder(),
      wrapBuilder(buildRNComponentForTag),
      new Map()
    );
    let commonPath = this.getCommonBundlePath()
    if (!commonPath) return
    return await instance.runJSBundle(new ResourceJSBundleProvider(getContext().resourceManager, commonPath))
  }

  async runJSBundle(jsBundleProvider: JSBundleProvider) {
    let instance = await this.getRNInstance()
    return await instance.runJSBundle(jsBundleProvider)
  }



  protected createLogger(): RNOHLogger {
    return new StandardRNOHLogger();
  }



  protected abstract getCustomComponentBuilder(): WrappedCustomRNComponentBuilder

  protected abstract getPackages(ctx: RNPackageContext): Array<RNOHPackage>

  protected abstract getCommonBundlePath(): string | undefined

  protected abstract getUseDeveloperSupport(): boolean


  protected getRNOHWorkerScriptUrl(): string | undefined {
    return undefined
  }


  reset() {
  }

  clear() {
    let instance = this.rnInstance
    if (instance)
      this.rnCoreContext?.destroyAndUnregisterRNInstance(instance)
  }


}