/**
 * 魔搭接口数据结构（字段均按接口实际情况做可选处理）
 */
export interface MsResponse<T> {
  Code?: number;
  Message?: string;
  Success?: boolean;
  Data?: T;
  TotalCount?: number;
}

export interface RepoFile {
  Name?: string;
  Path?: string;
  Type?: string;
  Size?: number;
  IsLFS?: boolean;
  Sha256?: string;
  CommittedDate?: number;
}

export interface FilesData {
  Files?: RepoFile[];
  TotalCount?: number;
}

export interface TaskTag {
  Name?: string;
  ChineseName?: string;
}

export interface RepoInfo {
  Id?: number;
  Name?: string;
  Path?: string;
  Namespace?: string;
  ChineseName?: string;
  Description?: string;
  Downloads?: number;
  Likes?: number;
  Stars?: number;
  License?: string;
  Tasks?: TaskTag[];
  LastUpdatedTime?: number;
  CreatedTime?: number;
  StorageSize?: number;
}

export interface DatasetSearchItem {
  Namespace?: string;
  Name?: string;
  ChineseName?: string;
  Description?: string;
  Downloads?: number;
  Likes?: number;
  StorageSize?: number;
  Size?: number;
  License?: string;
  GmtModified?: number;
  LastUpdatedTime?: number;
}

export interface SearchHit {
  namespace: string;
  name: string;
  chineseName: string;
  description: string;
  downloads: number;
  license: string;
  size: number;
  updated: number;
}

/**
 * 列表展示用的仓库摘要（模型 / 数据集通用）
 */
export interface RepoSummary {
  namespace: string;
  name: string;
  kind: string;
  chineseName: string;
  description: string;
  downloads: number;
  license: string;
  size: number;
}

/**
 * 文件树中的一个条目
 */
export interface RepoEntry {
  path: string;
  name: string;
  isDir: boolean;
  size: number;
}

export interface ModelBrief {
  Path?: string;
  Name?: string;
  ChineseName?: string;
  Description?: string;
  Downloads?: number;
  License?: string;
  StorageSize?: number;
  Size?: number;
  LastUpdatedTime?: number;
}

export interface ModelSearchResult {
  Model?: ModelSearchPage;
  FiledAgg?: Object;
}

export interface ModelSearchPage {
  Models?: ModelBrief[];
  TotalCount?: number;
}

export interface TaskRecord {
  id: string;
  kind: string;
  namespace: string;
  repoName: string;
  revision: string;
  filePath: string;
  url: string;
  savePath: string;
  size: number;
  received: number;
  state: string;
  error: string;
}

export interface UserInfoData {
  UserName?: string;
  NickName?: string;
  Avatar?: string;
  Email?: string;
  Id?: number;
}

export interface RepoParams {
  kind: string;
  namespace: string;
  name: string;
}
