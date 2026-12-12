import { Http } from '../common/Http';
import { Const } from '../common/Constants';
import { Log } from '../common/Logger';
import { MsResponse, RepoInfo, RepoFile, FilesData, DatasetSearchItem, SearchHit, UserInfoData, ModelBrief, ModelSearchResult } from '../common/Types';

/**
 * 魔搭（ModelScope）开放接口封装
 *
 * 已实测可匿名访问的端点：
 *   GET  /api/v1/models/{ns}/{name}                          模型详情
 *   GET  /api/v1/models/{ns}/{name}/repo/files?Recursive=True  模型文件树（含子目录）
 *   GET  /api/v1/models/{ns}/{name}/repo?Revision=&FilePath=   模型文件内容（LFS 会 302 到 CDN）
 *   GET  /api/v1/datasets/{ns}/{name}                        数据集详情
 *   GET  /api/v1/datasets/{ns}/{name}/repo/tree?Root=&PageNumber=&PageSize=  数据集目录（逐层）
 *   GET  /api/v1/datasets/{ns}/{name}/repo?Revision=&FilePath= 数据集文件内容
 *   GET  /api/v1/dolphin/datasets?...&Query=                 数据集搜索（匿名可用）
 *
 * 需要登录令牌的端点：
 *   POST /api/v1/models                                      模型搜索（需 Authorization: Bearer <token>）
 */
export class MsApi {
  /**
   * 当前登录用户（网页登录 Cookie 或 Token 均可用）
   * 匿名访问返回 401，可作为登录态检测。
   */
  static async usersInfo(): Promise<UserInfoData> {
    const text: string = await Http.get(Const.API_BASE + '/users/info', '');
    const resp: MsResponse<UserInfoData> = JSON.parse(text) as MsResponse<UserInfoData>;
    if (resp.Data === undefined) {
      throw new Error(resp.Message !== undefined ? resp.Message : '未登录');
    }
    return resp.Data;
  }

  /** 逐段编码路径，保留 '/' 分隔符 */
  static encodePath(path: string): string {
    const parts: string[] = path.split('/');
    const out: string[] = [];
    for (let i = 0; i < parts.length; i++) {
      out.push(encodeURIComponent(parts[i]));
    }
    return out.join('/');
  }

  private static repoBase(kind: string, ns: string, name: string): string {
    const seg: string = kind === 'dataset' ? '/datasets/' : '/models/';
    return Const.API_BASE + seg + encodeURIComponent(ns) + '/' + encodeURIComponent(name);
  }

  static async modelInfo(ns: string, name: string, token: string): Promise<RepoInfo> {
    const url: string = MsApi.repoBase('model', ns, name);
    const text: string = await Http.get(url, token);
    const resp: MsResponse<RepoInfo> = JSON.parse(text) as MsResponse<RepoInfo>;
    if (resp.Data === undefined) {
      throw new Error(resp.Message !== undefined ? resp.Message : '模型信息获取失败');
    }
    return resp.Data;
  }

  static async datasetInfo(ns: string, name: string, token: string): Promise<RepoInfo> {
    const url: string = MsApi.repoBase('dataset', ns, name);
    const text: string = await Http.get(url, token);
    const resp: MsResponse<RepoInfo> = JSON.parse(text) as MsResponse<RepoInfo>;
    if (resp.Data === undefined) {
      throw new Error(resp.Message !== undefined ? resp.Message : '数据集信息获取失败');
    }
    return resp.Data;
  }

  /** 模型文件树：一次取全量（Recursive=True），前端按路径分组出目录视图 */
  static async modelFiles(ns: string, name: string, revision: string, token: string): Promise<RepoFile[]> {
    const url: string = MsApi.repoBase('model', ns, name)
      + '/repo/files?Revision=' + encodeURIComponent(revision) + '&Recursive=True';
    const text: string = await Http.get(url, token);
    const resp: MsResponse<FilesData> = JSON.parse(text) as MsResponse<FilesData>;
    if (resp.Data === undefined || resp.Data.Files === undefined) {
      throw new Error(resp.Message !== undefined ? resp.Message : '模型文件列表获取失败');
    }
    return resp.Data.Files;
  }

  /** 数据集目录树：按目录逐层拉取，支持分页 */
  static async datasetTree(ns: string, name: string, revision: string, root: string,
    page: number, pageSize: number, token: string): Promise<FilesData> {
    const url: string = MsApi.repoBase('dataset', ns, name)
      + '/repo/tree?Revision=' + encodeURIComponent(revision)
      + '&Root=' + MsApi.encodePath(root)
      + '&PageNumber=' + page.toString()
      + '&PageSize=' + pageSize.toString();
    const text: string = await Http.get(url, token);
    const resp: MsResponse<FilesData> = JSON.parse(text) as MsResponse<FilesData>;
    if (resp.Data === undefined) {
      throw new Error(resp.Message !== undefined ? resp.Message : '数据集目录获取失败');
    }
    return resp.Data;
  }

  static modelDownloadUrl(ns: string, name: string, revision: string, path: string): string {
    return MsApi.repoBase('model', ns, name)
      + '/repo?Revision=' + encodeURIComponent(revision) + '&FilePath=' + MsApi.encodePath(path);
  }

  static datasetDownloadUrl(ns: string, name: string, revision: string, path: string): string {
    return MsApi.repoBase('dataset', ns, name)
      + '/repo?Revision=' + encodeURIComponent(revision) + '&FilePath=' + MsApi.encodePath(path);
  }

  /** 数据集搜索：匿名即可用，Query 为关键字 */
  static async searchDatasets(query: string, page: number, pageSize: number, token: string): Promise<SearchHit[]> {
    const url: string = Const.API_BASE + '/dolphin/datasets?PageSize=' + pageSize.toString()
      + '&PageNumber=' + page.toString()
      + '&SortBy=Default&Target=&Query=' + encodeURIComponent(query);
    const text: string = await Http.get(url, token);
    const resp: MsResponse<DatasetSearchItem[]> = JSON.parse(text) as MsResponse<DatasetSearchItem[]>;
    const items: DatasetSearchItem[] = resp.Data === undefined ? [] : resp.Data;
    const out: SearchHit[] = [];
    for (let i = 0; i < items.length; i++) {
      const it: DatasetSearchItem = items[i];
      out.push({
        namespace: it.Namespace !== undefined ? it.Namespace : '',
        name: it.Name !== undefined ? it.Name : '',
        chineseName: it.ChineseName !== undefined ? it.ChineseName : '',
        description: it.Description !== undefined ? it.Description : '',
        downloads: it.Downloads !== undefined ? it.Downloads : 0,
        license: it.License !== undefined ? it.License : '',
        size: it.StorageSize !== undefined ? it.StorageSize : 0,
        updated: it.GmtModified !== undefined ? it.GmtModified : 0
      });
    }
    return out;
  }

  /**
   * 模型搜索
   * 实测端点：PUT /api/v1/dolphin/models
   * 关键字参数名是 Name（不是 Query），返回 Data.Model.Models[]
   * 匿名即可访问，无需登录。
   */
  static async searchModels(query: string, page: number, pageSize: number, token: string): Promise<SearchHit[]> {
    const url: string = Const.API_BASE + '/dolphin/models';
    const body: string = '{"Name":' + JSON.stringify(query)
      + ',"PageSize":' + pageSize.toString()
      + ',"PageNumber":' + page.toString()
      + ',"SortBy":"Default"}';
    const text: string = await Http.put(url, body, token);
    const resp: MsResponse<ModelSearchResult> = JSON.parse(text) as MsResponse<ModelSearchResult>;
    const out: SearchHit[] = [];
    if (resp.Data === undefined || resp.Data.Model === undefined || resp.Data.Model.Models === undefined) {
      return out;
    }
    const rows: ModelBrief[] = resp.Data.Model.Models;
    for (let i = 0; i < rows.length; i++) {
      const m: ModelBrief = rows[i];
      const size: number = m.StorageSize !== undefined && m.StorageSize > 0
        ? m.StorageSize : (m.Size !== undefined ? m.Size : 0);
      out.push({
        namespace: m.Path !== undefined ? m.Path : '',
        name: m.Name !== undefined ? m.Name : '',
        chineseName: m.ChineseName !== undefined ? m.ChineseName : '',
        description: m.Description !== undefined ? m.Description : '',
        downloads: m.Downloads !== undefined ? m.Downloads : 0,
        license: m.License !== undefined ? m.License : '',
        size: size,
        updated: m.LastUpdatedTime !== undefined ? m.LastUpdatedTime : 0
      });
    }
    Log.i('MsApi', 'model search hits=' + out.length.toString());
    return out;
  }

}
