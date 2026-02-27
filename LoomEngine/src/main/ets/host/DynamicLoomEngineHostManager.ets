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
    if (this.hostPool.length <= 0) {
      let newHost = new DynamicLoomEngineHost(loomEngine)
      await newHost.prepareHost()
      newHost.setState(LoomEngineHostState.READY)
      newHost.upperReferenceCount()
      if (!this.dirtyCache.hasKey(cacheKey)) {
        this.dirtyCache.set(cacheKey, newHost)
      }
      if (this.logEnable) {
        hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', `pull without pool: ${util.getHash(newHost)}`)
      }
    }
    let available: List<RecyclerLoomEngineHost> = new List()
    this.hostPool.forEach((value) => {
      if (value && value.getState() == LoomEngineHostState.READY) {
        available.add(value)
      }
    })
    if (available.length <= 0) {
      let newHost = new DynamicLoomEngineHost(loomEngine)
      await newHost.prepareHost()
      newHost.setState(LoomEngineHostState.READY)
      newHost.upperReferenceCount()
      if (!this.dirtyCache.hasKey(cacheKey)) {
        this.dirtyCache.set(cacheKey, newHost)
      }
      if (this.logEnable) {

        hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', `pull without pool, poll no ready 1: ${util.getHash(newHost)}`)
      }
    }
    let usefully: RecyclerLoomEngineHost | null | undefined = undefined
    try {
      let temp = available.getFirst()
      this.hostPool.remove(temp)
      this.prepareNext(loomEngine)
      usefully = temp
    } catch (e) {}
    if (!usefully) {
      let newHost = new DynamicLoomEngineHost(loomEngine)
      await newHost.prepareHost()
      newHost.setState(LoomEngineHostState.READY)
      newHost.upperReferenceCount()
      if (!this.dirtyCache.hasKey(cacheKey)) {
        this.dirtyCache.set(cacheKey, newHost)
      }
      if (this.logEnable) {
        hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', `pull without pool, poll no ready 2: ${util.getHash(usefully)}`)
      }
      return newHost
    }
    usefully.setState(LoomEngineHostState.DIRTY)
    usefully.upperReferenceCount()
    if (!this.dirtyCache.hasKey(cacheKey)) {
      this.dirtyCache.set(cacheKey, usefully)
    }
    if (this.logEnable) {
      hilog.debug(0x0000, DynamicLoomEngineHostManager.TAG, 'pullReadyHost %s', `pull success: ${util.getHash(usefully)}`)
    }
    return usefully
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