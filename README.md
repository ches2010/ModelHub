# 魔搭下载（ModelHub · HarmonyOS HAP）

一个原生 HarmonyOS（ArkTS / ArkUI，Stage 模型）应用：从**魔搭 ModelScope** 浏览并下载**模型**与**数据集**文件到应用沙箱。

- 包名：`com.modelhub.downloader`
- 语言/框架：ArkTS + ArkUI 声明式（ArkUI V1 状态管理，兼容性好）
- 权限：仅 `ohos.permission.INTERNET`
- 代码规模：18 个 `.ets` 文件、约 2700 行

---

## 1. 已实测的魔搭接口

下面这些端点在开发时都用真实请求验证过（匿名、无需登录），App 内部与之一一对应：

| 用途 | 方法 | 路径 |
| --- | --- | --- |
| 模型详情 | GET | `https://www.modelscope.cn/api/v1/models/{namespace}/{name}` |
| 模型文件树 | GET | `…/models/{ns}/{name}/repo/files?Revision=master&Recursive=True` |
| 模型文件下载 | GET | `…/models/{ns}/{name}/repo?Revision=master&FilePath={path}` |
| 数据集详情 | GET | `…/api/v1/datasets/{namespace}/{name}` |
| 数据集目录（逐层） | GET | `…/datasets/{ns}/{name}/repo/tree?Revision=master&Root=&PageNumber=1&PageSize=100` |
| 数据集文件下载 | GET | `…/datasets/{ns}/{name}/repo?Revision=master&FilePath={path}` |
| 数据集搜索（匿名可用） | GET | `…/api/v1/dolphin/datasets?PageSize=20&PageNumber=1&SortBy=Default&Target=&Query={关键词}` |
| 模型搜索（需登录） | POST | `…/api/v1/models`，`Authorization: Bearer <Access Token>` |

关键实测结论：

1. **模型文件树**返回 `Data.Files[]`，`Type` 为 `blob`（文件）或 `tree`（目录），带 `Size`、`Path`、`IsLFS`。`Recursive=True` 一次取全量，App 内按路径前缀聚合出目录层级。
2. **数据集**没有 `repo/files`，只有 `repo/tree`，需要 `Root` 逐层下钻并支持 `PageNumber/PageSize` 分页；`Data.TotalCount` 是当前目录条目总数。
3. **大文件走 CDN**：请求 `repo?FilePath=model.safetensors` 会 `302` 跳到 `cdn-lfs-cn-1.modelscope.cn`，响应头带 `Accept-Ranges: bytes`，即**支持断点续传**。
4. 数据集搜索的关键字参数是 **`Query`**（`Name`、`Keyword`、`Search` 都会被忽略）。
5. 模型搜索接口 **匿名返回 401**（`login required`），必须带 Access Token；因此本 App 的模型搜索只有在设置里填了 Token 才可用，其余功能全部匿名可用。

> 想自己复核接口：`python tools/probe_api.py`（会打印上面 5 类端点的状态码与字段）。

---

## 2. 功能

**模型 / 数据集**
- 内置推荐清单（均为验证可访问的公开仓库）+ 关键字搜索
- 支持直接输入 `命名空间/仓库名` 打开，例如 `Qwen/Qwen2.5-0.5B-Instruct`、`modelscope/gsm8k`
- 数据集搜索匿名可用；模型搜索填了 Token 后可用

**仓库详情**
- 显示简介、License、文件数、总大小、分支（默认 `master`）
- 模型：全量文件树，按目录聚合，可逐层进入
- 数据集：逐层目录 + 分页加载更多
- 单文件「下载」按钮、多选批量下载、「全部下载」（递归整仓，含二次确认与体积提示）
- 已在沙箱存在的文件会打「已存在」标记

**下载**
- 基于系统下载服务 `request.downloadFile`：后台下载、进度回调、暂停 / 继续（系统级续传）/ 重试 / 移除
- 并发队列（1–4，可在设置里调），实时速度、总进度
- 文件名、仓库、子路径全量展示，失败显示错误码

**存储**
- 沙箱路径：`<filesDir>/models/<命名空间>__<仓库名>/<仓库内路径>`
- 数据集：`<filesDir>/datasets/<命名空间>__<仓库名>/<仓库内路径>`
- 设置页显示已占用空间与完整路径，可长按复制

---

## 3. 构建

### 3.1 用 DevEco Studio 打开

1. DevEco Studio → `File > Open`，选择本目录（`ModelHub`）。
2. 等待自动 Sync。若提示 **hvigor / SDK 版本不匹配**，点 IDE 提示的 `Sync` 或 `Migrate` 让它按你本机 SDK 重写版本号即可（工程只依赖稳定 API，改版本不影响代码）。
3. 若你的 SDK 不是 **API 20（6.0.0）**，改 `build-profile.json5` 里的 `compatibleSdkVersion`：

   | DevEco / SDK | compatibleSdkVersion | oh-package.json5 的 modelVersion | hvigor-config.json5 的 modelVersion |
   | --- | --- | --- | --- |
   | API 20 / 6.0 | `6.0.0(20)` | `6.0.0` | `6.0.0` |
   | API 18 / 5.1 | `5.1.0(18)` | `5.1.0` | `5.1.0` |
   | API 12 / 5.0 | `5.0.0(12)` | `5.0.0` | `5.0.0` |

   本工程用到的 API（`@kit.NetworkKit`、`@kit.BasicServicesKit` 的 `request.downloadFile`、`@kit.CoreFileKit`、`@kit.ArkData` 的 preferences、`@kit.ArkUI` 的 router/promptAction）在 API 12 起就全部可用，**降到 API 12 也能编译运行**。
4. `File > Project Structure > Signing Configs` 勾选 `Automatically generate signature`（需登录华为账号），或用自己的 `.p12/.cer/.p7b`。
5. 运行到真机/模拟器，或用 `Build > Build Hap(s)/APP(s) > Build Hap(s)` 产出 `entry/build/default/outputs/default/entry-default-signed.hap`。

### 3.2 命令行

```bash
# 在工程根目录
hvigorw --mode module -p product=default -p module=entry@default assembleHap
# 产物：entry/build/default/outputs/default/entry-default-unsigned.hap（需另行签名）
```

> 若工程目录里没有 `hvigorw` / `hvigor/hvigor-wrapper.js`（本工程为手写骨架，未带 wrapper 二进制），直接让 DevEco Studio 打开一次，IDE 会自动补齐 wrapper 与依赖；或从任意 DevEco 新建工程的根目录把 `hvigorw`、`hvigorw.bat`、`hvigor/` 复制过来。

---

## 4. 目录结构

```
ModelHub/
├── AppScope/                       应用级配置与图标
├── build-profile.json5             产物与 SDK 配置（含签名占位）
├── hvigorfile.ts / oh-package.json5
├── hvigor/hvigor-config.json5
└── entry/
    ├── build-profile.json5
    ├── obfuscation-rules.txt
    └── src/main/
        ├── module.json5            入口 Ability、页面、INTERNET 权限
        ├── resources/              string/color/media/profile(main_pages)
        └── ets/
            ├── entryability/EntryAbility.ets   初始化 context / 配置 / 下载器
            ├── pages/Index.ets                 底部 4 Tab 容器
            ├── pages/RepoDetail.ets            仓库详情、文件树、批量下载
            ├── views/ModelsTab.ets             模型搜索 + 推荐
            ├── views/DatasetsTab.ets           数据集搜索 + 推荐
            ├── views/DownloadsTab.ets          下载队列、进度、暂停/重试
            ├── views/SettingsTab.ets           Token、并发、存储
            ├── api/MsApi.ets                   魔搭接口封装（全部端点集中在此）
            ├── service/DownloadManager.ets     并发队列 + request.downloadFile
            ├── service/Settings.ets            preferences 持久化
            ├── service/Store.ets               沙箱目录/容量
            └── common/                         类型、常量、格式化、HTTP、异常、推荐清单
```

---

## 5. 使用流程

1. 打开 App，「模型」页默认展示推荐模型；点任意一项进入详情。
2. 详情页浏览目录 → 勾选文件 → 「下载选中」；或直接「全部下载」（会提示文件数与总体积）。
3. 底部「下载」页查看进度，可暂停 / 继续 / 重试。
4. 「设置」页可填 Access Token 解锁模型搜索、调整并发数、查看沙箱占用。
5. 数据集搜索无需 Token：例如搜 `coco`、`gsm8k`、`math`。

---

## 6. 已知限制与注意

- **不涉及推理**：只下载文件，不内置任何推理运行时（`.gguf`/`.safetensors` 只落盘）。
- **模型搜索依赖登录令牌**：魔搭 `POST /api/v1/models` 需要登录；Token 在 `modelscope.cn` → 头像 → 访问令牌 生成。数据集搜索与所有下载均不需要。
- **下载落在应用沙箱**：卸载应用会一起清空；如需导出到「文件管理」，可后续接 `@ohos.file.picker`（`DocumentViewPicker.save`）。当前版本未做导出，设置页可复制路径。
- **体积提醒**：`PAI/COCO2017` 等数据集约 20GB，`stable-diffusion-v1-5` 的 `ckpt` 单个 4.2GB，务必确认存储与流量。
- **并发上限受系统限制**：`request.downloadFile` 同时活动任务数有系统配额，默认并发 2 已足够稳定，不建议长期开 4。
- **暂停/续传**：由系统下载服务实现，App 被杀后任务不保证存活（未申请长时任务），重新进入 App 会重新排队。

---

## 7. 排错

| 现象 | 处理 |
| --- | --- |
| Sync 报 `hvigor x.x not found` / SDK 不一致 | 按 IDE 提示升级 hvigor，或按 3.1 的表格改 3 个版本号 |
| `Cannot find module '@kit.xxx'` | SDK 低于 API 12，或未安装对应 SDK；升级 SDK 或改成 `@ohos.*` 旧导入 |
| 下载失败（错误码非 0） | 多为网络/存储；先试小文件（`modelscope/gsm8k` 的 `README.md`）。文件经 302 跳 CDN，若公司网/proxy 拦截 `cdn-lfs-cn-1.modelscope.cn` 会失败 |
| 模型搜索提示需要 Token | 属预期：该接口匿名 401 |
| 提示 `HTTP 404 获取数据集文件失败` | 仓库内确实没有该路径，或分支不是 `master`；在设置里改「默认分支」 |
| 详情页文件树为空 | 该仓库为空的/私有的；换推荐清单里的仓库验证 |

---

## 8. 参考

- 魔搭文档：<https://www.modelscope.cn/docs/home>
- 模型仓库页：`https://www.modelscope.cn/models/{ns}/{name}`
- 数据集仓库页：`https://www.modelscope.cn/datasets/{ns}/{name}`
