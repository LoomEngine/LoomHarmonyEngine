import { RecyclerLoomEngineHost } from "./RecyclerLoomEngineHost";

export class DynamicLoomEngineHost extends RecyclerLoomEngineHost {
  protected getUseDeveloperSupport(): boolean {
    return false
  }
}