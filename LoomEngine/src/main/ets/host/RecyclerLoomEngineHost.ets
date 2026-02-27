import { RNOHPackage, RNPackageContext } from "@rnoh/react-native-openharmony";
import { WrappedCustomRNComponentBuilder } from "@rnoh/react-native-openharmony/src/main/ets/RNOH";
import { LoomEngine } from "../LoomEngine";
import { LoomEngineHost } from "./LoomEngineHost";

export enum LoomEngineHostState {
  LOADING,
  READY,
  DIRTY
}

@ObservedV2
export abstract class RecyclerLoomEngineHost extends LoomEngineHost {

  private state: LoomEngineHostState = LoomEngineHostState.LOADING

  private referenceCount = 0

  private loomEngine: LoomEngine

  constructor(loomEngine: LoomEngine) {
    super(loomEngine);
    this.loomEngine = loomEngine
  }

  protected getPackages(ctx: RNPackageContext): RNOHPackage[] {
    const packages: RNOHPackage[] = []
    if (this.loomEngine.getPackages && this.loomEngine.getPackages.length > 0) {
      let realPackages = this.loomEngine.getPackages(ctx)
      realPackages.forEach((pkg) => packages.push(pkg))
    }
    return packages
  }

  protected getCustomComponentBuilder(): WrappedCustomRNComponentBuilder {
    return this.loomEngine.customComponentBuilder
  }

  protected getCommonBundlePath(): string | undefined {
    if (this.getUseDeveloperSupport()) {
      return undefined
    }
    return this.loomEngine.commonSource
  }

  getState() {
    return this.state
  }
  setState(state: LoomEngineHostState) {
    this.state = state
  }

  upperReferenceCount() {
    this.referenceCount = ++ this.referenceCount
  }

  downReferenceCount() {
    if (this.referenceCount > 0)
      this.referenceCount = --this.referenceCount
  }

  getReferenceCount() {
    return this.referenceCount
  }

  availableToRelease() {
    return this.referenceCount == 0
  }

  prepareHostSync(onReady: (host: RecyclerLoomEngineHost) => void) {
    let that = this
    this.createReactContextInBackground().then(() => {
      that.setState(LoomEngineHostState.READY)
      onReady(that)
    }).catch(() => {})
  }

  async prepareHost() {
    await this.createReactContextInBackground()
    this.setState(LoomEngineHostState.READY)
    return this
  }

  protected getRNOHWorkerScriptUrl(): string | undefined {
    return this.loomEngine.RNOHWorkerScriptUrl
  }
}