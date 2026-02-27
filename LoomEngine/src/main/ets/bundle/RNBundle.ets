export enum ScriptType {
  ASSETS = 0,
  FILE = 1,
  NETWORK = 2
}
export interface RNBundle {
  appName: string,
  scriptType: ScriptType,
  scriptSource: string,
}