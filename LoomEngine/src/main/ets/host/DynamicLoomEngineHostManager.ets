import { HashMap, List, util } from "@kit.ArkTS";
import { LoomEngine } from "../LoomEngine";
import { RecyclerLoomEngineHost, LoomEngineHostState } from "./RecyclerLoomEngineHost";
import { DynamicLoomEngineHost } from "./DynamicLoomEngineHost";
import hilog from "@ohos.hilog";


export class DynamicLoomEngineHostManager {
  private static instance: DynamicLoomEngineHostManager;
  private static TAG: string = 'DynamicLoomEngineHostManager'

  private constructor() {}

  public static getInstance(): DynamicLoomEngineHostManager {
    if (!DynamicLoomEngineHostManager.instance) {
      DynamicLoomEngineHostManager.instance = new DynamicLoomEngineHostManager();
    }
    return DynamicLoomEngineHostManager.instance;
  }
  private hostPool: List<RecyclerLoomEngineHost> = new List()

  private dirtyCache: HashMap<string, RecyclerLoomEngineHost | null | undefined> = new HashMap()

  private logEnable: boolean = false

  setLogEnable(logEnable: boolean) {
    this.logEnable = logEnable
  }

  /**
   * @throws
   */
  addReadyHostToPool(host: RecyclerLoomEngineHost) {
    if (host.getState() != LoomEngineHostState.READY) {
      throw new Error(`host state error: ${host.getState()}`)
    }
    this.hostPool.add(host)
    if (this.logEnable) {
      hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'addReadyHostToPool %s', `add to pool: ${util.getHash(host)}`)
    }
  }

  /**
   * @throws
   */
  async pullReadyHost(loomEngine: LoomEngine, cacheKey: string): Promise<RecyclerLoomEngineHost> {
    if (this.dirtyCache.hasKey(cacheKey)) {
      let cacheHost = this.dirtyCache.get(cacheKey)
      if (cacheHost) {
        if (this.logEnable) {
          hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', `pull from cache pool: ${util.getHash(cacheHost)}`)
        }
        cacheHost.upperReferenceCount()
        return cacheHost
      }
    }

    let hostToUse: RecyclerLoomEngineHost | undefined = undefined;
    if (!this.hostPool.isEmpty()) {
      try {
        hostToUse = this.hostPool.removeByIndex(0);
        if (this.logEnable && hostToUse) {
          hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', `pull from warm pool: ${util.getHash(hostToUse)}`)
        }
      } catch (e) {
      }
    }

    if (!hostToUse) {
      if (this.logEnable) {
        hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', 'pool empty, creating new host synchronously');
      }
      hostToUse = new DynamicLoomEngineHost(loomEngine);
      await hostToUse.prepareHost();
    }

    hostToUse.setState(LoomEngineHostState.DIRTY);
    hostToUse.upperReferenceCount();
    if (!this.dirtyCache.hasKey(cacheKey)) {
      this.dirtyCache.set(cacheKey, hostToUse);
    }

    this.prepareNext(loomEngine);

    if (this.logEnable) {
      hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', `pull success: ${util.getHash(hostToUse)}`)
    }

    return hostToUse;
  }

  /**
   * @throws
   */
  releaseHost(host: RecyclerLoomEngineHost, loomEngine: LoomEngine, cacheKey: string) {
    if (this.logEnable) {
      hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'releaseHost %s', `start release host: ${util.getHash(host)}`)
    }
    if (this.dirtyCache.hasKey(cacheKey)) {
      this.dirtyCache.get(cacheKey)?.downReferenceCount()
      if ((this.dirtyCache.get(cacheKey)?.availableToRelease() ?? false) == true) {
        this.dirtyCache.remove(cacheKey)
        host.clear()
        this.hostPool.remove(host)
        if (this.logEnable) {
          hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'releaseHost %s', `release host: ${util.getHash(host)}`)
        }
      } else {
        if (this.logEnable) {
          hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'releaseHost %s', `reference count down: ${util.getHash(host)}, reference count: ${host.getReferenceCount()}`)
        }
      }
    } else {
      host.clear()
      this.hostPool.remove(host)
      if (this.logEnable) {
        hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'releaseHost %s', `release host: ${util.getHash(host)}`)
      }
    }
    if (this.hostPool.isEmpty()) {
      if (this.logEnable) {
        hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'releaseHost %s', `totalSize: ${this.hostPool.length}`)
      }
      this.prepareNext(loomEngine)
    } else {
      let available: List<RecyclerLoomEngineHost> = new List()
      this.hostPool.forEach((value) => {
        if (value && value.getState() == LoomEngineHostState.READY) {
          available.add(value)
        }
      })
      if (this.logEnable) {
        hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'releaseHost %s', `availableSize: ${available.length}, totalSize: ${this.hostPool.length}`)
      }
      if (available.isEmpty()) {
        this.prepareNext(loomEngine)
      }
    }
  }

  /**
   * @throws
   */
  private async prepareNext(loomEngine: LoomEngine) {
    let next = new DynamicLoomEngineHost(loomEngine)
    if (this.logEnable) {
      hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'prepareNext %s', `prepare host: ${util.getHash(next)}`)
    }
    next = await next.prepareHost()
    if (this.logEnable) {
      hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'prepareNext %s', `ready host: ${util.getHash(next)}`)
    }
    this.addReadyHostToPool(next)
  }
}