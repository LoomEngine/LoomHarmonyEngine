import { FileJSBundleProvider, RNSurface, SurfaceProps } from "@rnoh/react-native-openharmony"
import { RNDevLoadingView, RNPauseInDebuggerDialog } from "@rnoh/react-native-openharmony/src/main/ets/RNOH"
import { RNBundle } from "../bundle/RNBundle"
import { DevLoomEngineHost } from "../host/DevLoomEngineHost"
import { LoomEngine } from "../LoomEngine"
import fs from '@ohos.file.fs'
import { RecyclerLoomEngineHost } from "../host/RecyclerLoomEngineHost"
import { DynamicLoomEngineHostManager } from "../host/DynamicLoomEngineHostManager"

@ComponentV2
export struct LoomEnginePage {
  @Param @Require
  loomEngine: LoomEngine
  @Param @Require
  rnBundle: RNBundle
  @Param
  initialProps: SurfaceProps = {}
  @Param
  devSupport: boolean = false
  @Local
  private loomEngineHost?: RecyclerLoomEngineHost
  @Local
  private isBundleReady: boolean = false
  private devHost?: DevLoomEngineHost

  /**
   * @throws
   */
  async aboutToAppear(): Promise<void> {
    if (this.devSupport) {
      let devHost = new DevLoomEngineHost(this.loomEngine)
      this.loomEngineHost = devHost
      await devHost.prepareDevHost(this.rnBundle.appName, this.initialProps)
      this.devHost = devHost
      this.isBundleReady = true
    } else {
      this.loomEngineHost = await DynamicLoomEngineHostManager.getInstance()
        .pullReadyHost(this.loomEngine, this.rnBundle.scriptSource)

    }
    if (!this.devSupport) {
      try {
        const exists = fs.accessSync(this.rnBundle.scriptSource);
        if (exists) {
          let rnInstance = this.loomEngineHost?.getCurrentInstance()
          let f = await fs.open(this.rnBundle.scriptSource)
          rnInstance?.emitDeviceEvent("loom-bundle-changed", f.getParent())
          await this.loomEngineHost?.runJSBundle(new FileJSBundleProvider(this.rnBundle.scriptSource))
          this.isBundleReady = true
        }
      } catch (e) {
        console.log(e)
      }
    }

  }

  /**
   * @throws
   */
  aboutToDisappear(): void {
    // this.isBundleReady = false
    if (!this.devSupport) {
      let host = this.loomEngineHost
      if (!host) {
        return
      }
      DynamicLoomEngineHostManager.getInstance()
        .releaseHost(host, this.loomEngine, this.rnBundle.scriptSource)
    } else {
      this.devHost?.clear()
    }

  }

  build() {
    Column() {
      if (this.isBundleReady && this.loomEngineHost) {

        Stack() {
          if (this.loomEngine.getRNCoreContext()!.isDebugModeEnabled) {
            RNPauseInDebuggerDialog({ ctx: this.loomEngineHost.getRNComponentContext() })
          }
          if (this.loomEngineHost instanceof DevLoomEngineHost) {
            if (this.loomEngineHost.isShow) {
              RNSurface({
                ctx: this.loomEngineHost.getRNComponentContext(),
                surfaceConfig: {
                  appKey: this.rnBundle.appName,
                  initialProps: this.initialProps
                }
              })
            }
          } else {
            RNSurface({
              ctx: this.loomEngineHost.getRNComponentContext(),
              surfaceConfig: {
                appKey: this.rnBundle.appName,
                initialProps: this.initialProps
              }
            })
          }

          if (this.loomEngine.getRNCoreContext()!.isDebugModeEnabled) {
            RNDevLoadingView({ useSafeAreaInsets: true, ctx: this.loomEngine.getRNCoreContext() })
              .position({ x: 0, y: 0 })
          }
        }.expandSafeArea([SafeAreaType.KEYBOARD])
        .hitTestBehavior(HitTestMode.Transparent)

      }
    }
    .width('100%')
    .height('100%')
  }
}

