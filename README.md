# 魔搭下载（ModelHub · HarmonyOS HAP）

[![build-hap](https://github.com/ches2010/ModelHub/actions/workflows/build-hap.yml/badge.svg)](https://github.com/ches2010/ModelHub/actions/workflows/build-hap.yml)
[![lint](https://github.com/ches2010/ModelHub/actions/workflows/lint.yml/badge.svg)](https://github.com/ches2010/ModelHub/actions/workflows/lint.yml)
[![release](https://img.shields.io/badge/HAP-v1.2.2%20unsigned-5B4BFF)](https://github.com/ches2010/ModelHub/releases/latest)

> 已构建产物：[`ModelHub-debug-unsigned.hap`](https://github.com/ches2010/ModelHub/releases/download/v1.2.2/ModelHub-debug-unsigned.hap)（599 KB，未签名；用你自己的调试证书签名后可侧载安装）

一个原生 HarmonyOS（ArkTS / ArkUI，Stage 模型）应用：从**魔搭 ModelScope** 浏览并下载**模型**与**数据集**文件到应用沙箱。

- 包名：`com.modelhub.downloader`
- 语言/框架：ArkTS + ArkUI 声明式（ArkUI V1 状态管理，兼容性好）
- 权限：仅 `ohos.permission.INTERNET`
- 代码规模：23 个 `.ets` 文件、约 3900 行
- CI：GitHub Actions 拉取 HarmonyOS 命令行工具链，直接产出 HAP artifact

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
| 模型搜索（**匿名可用**） | PUT | `…/api/v1/dolphin/models`，body `{Name, PageSize, PageNumber, SortBy}` |

关键实测结论：

1. **模型文件树**返回 `Data.Files[]`，`Type` 为 `blob`（文件）或 `tree`（目录），带 `Size`、`Path`、`IsLFS`。`Recursive=True` 一次取全量，App 内按路径前缀聚合出目录层级。
2. **数据集**没有 `repo/files`，只有 `repo/tree`，需要 `Root` 逐层下钻并支持 `PageNumber/PageSize` 分页；`Data.TotalCount` 是当前目录条目总数。
3. **大文件走 CDN**：请求 `repo?FilePath=model.safetensors` 会 `302` 跳到 `cdn-lfs-cn-1.modelscope.cn`，响应头带 `Accept-Ranges: bytes`，即**支持断点续传**。
4. 数据集搜索的关键字参数是 **`Query`**（`Name`、`Keyword`、`Search` 都会被忽略）。
5. **模型搜索是 `PUT /api/v1/dolphin/models`，关键字参数叫 `Name`（不是 `Query`），且匿名即可用**。早期版本误用了 `POST /api/v1/models`，该端点其实是「按路径取模型」，会返回 `参数错误：模型路径不能为空`。
6. 未登录调 `POST /api/v1/models`、`GET /api/v1/users/info` 返回 401 —— 这是登录态检测的依据，与搜索无关。

> 想自己复核接口：`python tools/probe_api.py`（会打印上面 5 类端点的状态码与字段）。

---

## 2. 功能

**下载位置可更改**
- 两种落点：应用私有目录（默认，卸载即清理）/ 用户选择的公共目录（如「下载」，文件管理器可直接浏览）
- 公共目录通过系统目录选择器授权，下载先落缓存再搬运；授权失效会明确提示
- 内置「已下载文件」页面：浏览、导出（系统保存面板）、删除

**魔搭登录**
- 应用内用 Web 组件承载官方登录页（阿里 passport：密码 / 短信 / 扫码均可）
- 登录后读取 WebView Cookie，用 `GET /api/v1/users/info` 校验身份并落库
- Cookie 与手动 Access Token 二选一，Token 优先；两者都用于 `Authorization` 或 `Cookie` 头
- 下载任务同样携带 Cookie，因此私有仓库文件也能下载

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
- **任务持久化**：任务列表写入 preferences，重启后仍在；接不回系统句柄的任务标为「已中断」，并每 5s 校验目标文件是否已写完（系统后台可能仍在跑），写满自动转「已完成」
- **公共目录写入回退**：授权目录不允许建子目录时自动退化为「目录根 + 扁平文件名」（`仓库__文件名`），避免 `No such file or directory`
- **实时速度与剩余时间（ETA）**：每张任务卡显示 `2.1 MB/s · 剩余 4 分 12 秒`，顶部汇总总速度与总剩余时间；速度按 0.5s 采样窗口计算，避免抖动；大小未知的任务显示「大小未知 / 计算中」
- 并发队列（1–4，可在设置里调），实时速度、总进度
- 文件名、仓库、子路径全量展示，失败显示错误码

**存储**
- 沙箱路径：`<filesDir>/models/<命名空间>__<仓库名>/<仓库内路径>`
- 数据集：`<filesDir>/datasets/<命名空间>__<仓库名>/<仓库内路径>`
- 设置页显示已占用空间与完整路径，可长按复制


---

## 3. 视觉系统

界面按「一块深空紫渐变 + 浅雾灰画布 + 浮起白卡」的层次组织，所有颜色与几何都收敛到 `entry/src/main/ets/common/Design.ets` 的 `Tok`：

| 令牌 | 值 | 用途 |
| --- | --- | --- |
| `primary` / `heroFrom`→`heroTo` | `#5B4BFF` / `#5B4BFF`→`#9C6BFF` | 品牌主色、头部渐变 |
| `accent` | `#00B39B` | 数据集主题（与模型页形成语义区分） |
| `bg` / `card` / `line` | `#F5F6FA` / `#FFFFFF` / `#EDEFF5` | 画布、卡片、分隔 |
| `text` / `sub` / `muted` | `#0F1222` / `#5D6472` / `#9BA2B0` | 三级文字层次 |
| `ok` / `warn` / `err` + `*Soft` | `#12B76A` / `#F79009` / `#F04438` | 状态语义色与浅底 |
| 圆角 | `rHero 26` / `rCard 20` / `rInner 14` / `rChip 8` | 统一曲率节奏 |

设计要点：

- **渐变 hero**：模型/数据集页顶部是一张 `155°` 渐变卡片（左右各 16vp 边距、26vp 圆角），搜索框用近白底嵌在渐变里，形成清晰的输入焦点。
- **卡片浮动**：列表项 `20vp` 圆角 + `radius 18 / y-offset 6` 的极淡阴影，左侧 3vp 竖向色条区分条目类型，右侧用 `›` 提示可进入。
- **文件徽标**：详情页每个文件用「扩展名前 3 位」的方块徽标（目录为 `DIR`），比图标字体更稳、也更有工具感。
- **底部导航**：胶囊式选中态（`primarySoft` 底 + 主色文字 + 5vp 圆点），白底上圆角 22 与投影，让内容区像一张纸浮在导航上。
- **状态语义**：下载状态用 `ok/warn/err/primary` 四色 + 浅底 chip，进度条颜色跟随状态，扫一眼即可判断。
- **空状态**：同心圆几何（无字体依赖）替代插画，避免 emoji/图标字体在部分设备缺字。

所有页面共用同一套间距（`gap 12` / `pagePad 16`），文字只用三档字号（26/15-14/11-10）与两档字重，保证信息密度与呼吸感。


---

## 4. 登录与鉴权

魔搭的登录走阿里 passport（密码 / 短信 / 扫码都在这套页面上），**没有对外开放的密码登录 API**：

- `POST /api/v1/auth/loginRegister`、`/api/v1/auth/check` 等前端内部路径实测返回 **404**（不属于公开 API）
- 未登录调用 `POST /api/v1/models`、`GET /api/v1/users/info` 返回 **401**

所以 App 的实现方式是「**Web 内嵌登录 + Cookie 复用**」：

1. `pages/Login.ets` 用 `Web({ src: 'https://www.modelscope.cn/login' })` 加载官方登录页，用户在自己熟悉的页面上完成登录（不经过任何中间人，App 不接触密码）
2. 每 1.2s 用 `webview.WebCookieManager.fetchCookieSync('https://www.modelscope.cn')` 读取 WebView Cookie，仅当 Cookie 变化时校验（避免无谓请求）
3. 拿 Cookie 调 `GET /api/v1/users/info`，返回 `UserName` 即登录成功；失败则回滚，不污染既有状态
4. Cookie 与用户名存入 `preferences`，并同步到 `common/AuthHeader`（Http 与下载任务共用）
5. 设置页实时显示登录状态，可一键退出（清 Cookie，不动手动填写的 Token）

请求头选择顺序（`common/Http.ets`）：

```
显式 token → 本地 Access Token（Bearer） → 网页登录 Cookie
```

> 说明：Cookie 的有效期由服务端决定；接口返回 401 时 UI 会提示重新登录。由于没有可用测试账号，登录链路只验证到「未登录返回 401 / 登录页可达 / 编译通过」，实际账号的登录请你在真机上走一遍。

---

## 5. 构建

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

## 6. 存储与文件

HarmonyOS 对第三方应用做了沙箱隔离：**普通应用不能直接往公共「下载」目录写文件**。所以这里给了两条路径：

| 位置 | 路径示例 | 文件管理器可见 | 说明 |
| --- | --- | --- | --- |
| 应用私有（默认） | `/data/storage/el2/base/haps/entry/files/models/...` | ❌ | 最稳，卸载即清理；用 App 内「已下载文件」查看 |
| 公共目录（自选） | 例如 `Downloads/ModelHub/...` | ✅ | 通过 `DocumentViewPicker.select(FOLDER)` 授权；系统下载服务只能写沙箱，所以先落 `cacheDir/pending` 再 `copyFile` 搬运 |

实现要点：

- 设置页「下载位置」一键更改，也可「恢复默认」
- 目录授权走 `fileShare.persistPermission`，但该能力需要受限权限 `ohos.permission.FILE_ACCESS_PERSIST`（普通调试签名一般拿不到），失败会自动降级为**本次会话有效**，UI 会提示「重启后可能失效，重新选择即可」
- 每次下载完成后才搬运，失败会保留缓存文件并报错，不会静默丢数据
- 兜底能力：`pages/Files.ets` 里每个文件都能「导出」，走 `DocumentViewPicker.save`，系统保证可写，必定落在你能看到的目录

---

## 7. 目录结构

```
ModelHub/
├── AppScope/                       应用级配置与图标
├── build-profile.json5             产物与 SDK 配置（含签名占位）
├── hvigorfile.ts / oh-package.json5
├── hvigor/hvigor-config.json5
├── .github/workflows/                build-hap.yml / lint.yml
├── tools/                            probe_api.py / check_sources.py / check_configs.py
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
            ├── pages/Login.ets                 魔搭登录（Web 组件 + Cookie 复用）
            ├── views/ModelsTab.ets             模型搜索 + 推荐
            ├── views/DatasetsTab.ets           数据集搜索 + 推荐
            ├── views/DownloadsTab.ets          下载队列、进度、暂停/重试
            ├── views/SettingsTab.ets           Token、并发、存储
            ├── api/MsApi.ets                   魔搭接口封装（全部端点集中在此）
            ├── service/DownloadManager.ets     并发队列 + request.downloadFile
            ├── service/Settings.ets            preferences 持久化（单例加载）
            ├── service/Store.ets               沙箱目录 / 容量统计
            ├── service/Auth.ets                登录态校验 / 登录 / 退出
            └── common/                         Design（视觉令牌）、Types、Constants、Format、
                                                Http、AuthHeader、Err、Logger、Recommended
```


---

## 8. CI：GitHub Actions 构建 HAP

推送到 `main`、打 tag、发起 PR 或手动 `Run workflow` 都会触发 `.github/workflows/build-hap.yml`：

1. `actions/setup-node` + `actions/setup-java`（Node 20 / JDK 17）
2. [`ErBWs/setup-ohos`](https://github.com/ErBWs/setup-ohos) 拉取 HarmonyOS 官方命令行工具（含 `hvigorw`、`ohpm`、SDK），默认 SDK tag `6.0.0.858`（API 20），并开启 SDK 缓存
3. `ohpm install --all`（工程无三方依赖，失败不阻断）
4. `hvigorw --mode module -p product=default -p buildMode=debug assembleHap --no-daemon`
5. 上传 `**/build/**/*.hap` 为 artifact（保留 30 天），失败时额外收集构建日志

用法：

- 仓库页 → **Actions** → `build-hap` → 选最新一次运行 → 底部 **Artifacts** 下载 `hap-debug-*`
- 换 SDK：`Run workflow` 时填 `sdk_version`（如 `6.1.1.280`），或改 workflow 里的默认值
- 当前 main 分支的构建结论：**成功**（产物 `entry-default-unsigned.hap`，465 KB）。首次失败原因已修：`@kit.NetworkKit` 的响应类型是 `http.HttpResponse`（不是 `HttpRequestResult`）
- 需要签名产物时，在仓库 Secrets 配置证书后追加一个签名步骤（`hap-sign-tool.jar` 在 SDK 的 `toolchains/lib` 下），当前默认产出 **unsigned HAP**

`lint.yml` 是不依赖 SDK 的快速护栏：`tools/check_sources.py`（括号 / 相对 import / 设计令牌）与 `tools/check_configs.py`（json5 可解析、INTERNET 权限、main_pages 指向的页面存在）。

---

## 9. 使用流程

1. 打开 App，「模型」页默认展示推荐模型；点任意一项进入详情。
2. 详情页浏览目录 → 勾选文件 → 「下载选中」；或直接「全部下载」（会提示文件数与总体积）。
3. 底部「下载」页查看进度，可暂停 / 继续 / 重试。
4. 「设置」页可填 Access Token 解锁模型搜索、调整并发数、查看沙箱占用。
5. 数据集搜索无需 Token：例如搜 `coco`、`gsm8k`、`math`。

---

## 10. 已知限制与注意

- **不涉及推理**：只下载文件，不内置任何推理运行时（`.gguf`/`.safetensors` 只落盘）。
- **模型搜索无需登录**：`PUT /api/v1/dolphin/models` 匿名可用；登录用于访问私有仓库。
- **下载落在应用沙箱**：卸载应用会一起清空；如需导出到「文件管理」，可后续接 `@ohos.file.picker`（`DocumentViewPicker.save`）。当前版本未做导出，设置页可复制路径。
- **体积提醒**：`PAI/COCO2017` 等数据集约 20GB，`stable-diffusion-v1-5` 的 `ckpt` 单个 4.2GB，务必确认存储与流量。
- **并发上限受系统限制**：`request.downloadFile` 同时活动任务数有系统配额，默认并发 2 已足够稳定，不建议长期开 4。
- **暂停/续传**：由系统下载服务实现，App 被杀后任务不保证存活（未申请长时任务），重新进入 App 会重新排队。

---

## 11. 排错

| 现象 | 处理 |
| --- | --- |
| Sync 报 `hvigor x.x not found` / SDK 不一致 | 按 IDE 提示升级 hvigor，或按 3.1 的表格改 3 个版本号 |
| `Cannot find module '@kit.xxx'` | SDK 低于 API 12，或未安装对应 SDK；升级 SDK 或改成 `@ohos.*` 旧导入 |
| 下载失败（错误码非 0） | 多为网络/存储；先试小文件（`modelscope/gsm8k` 的 `README.md`）。文件经 302 跳 CDN，若公司网/proxy 拦截 `cdn-lfs-cn-1.modelscope.cn` 会失败 |
| 模型搜索提示需要 Token | 属预期：该接口匿名 401 |
| 提示 `HTTP 404 获取数据集文件失败` | 仓库内确实没有该路径，或分支不是 `master`；在设置里改「默认分支」 |
| 详情页文件树为空 | 该仓库为空的/私有的；换推荐清单里的仓库验证 |
| 导出后目标文件是 0 B / 报 `No such file or directory` | 1.2.0 用 `copyFileSync(path → uri)` 对 URI 目标无效。1.2.1 改为 **fd 复制（`openSync(uri)` + `copyFile(fd, fd)`）+ 复制后大小校验**，失败会删除残留空文件并给出实际字节数 |
| 公共目录下载完成但提示"保存到所选目录失败" | 1.2.3 起会先尝试 `models/仓库名/` 结构，失败自动退化为扁平文件名；仍失败多为**目录授权失效或空间不足**，到「设置」重新选择下载位置后重试 |
| 重启后任务显示「已中断」 | 系统下载任务句柄无法跨进程接回。点「重试」重新下载；若后台其实已经下完，App 会在 2 分钟内自动校验并转「已完成」 |

---

## 12. 参考

- 魔搭文档：<https://www.modelscope.cn/docs/home>
- 模型仓库页：`https://www.modelscope.cn/models/{ns}/{name}`
- 数据集仓库页：`https://www.modelscope.cn/datasets/{ns}/{name}`
