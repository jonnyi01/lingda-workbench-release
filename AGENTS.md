# 给 Codex 的安装与制作说明

v0.3.1 默认打开可视化剪辑台。进项目后先读取项目及当前选镜，再按客户要求修改；导出时用返回的任务编号查真实成片。客户可在「设置」进入月卡、API 与工具下载。

**执行边界**。安装与更新只运行本仓库列出的安装或更新命令。制作只调用已注册的 `lingda_*` 工具。应用代码只供运行。禁止读取、逆向或修改 `public/`、`plugin/` 与可执行文件的内部实现。

这是 Windows x64 本地短视频工作台。工程与导出留在本机。配置商业网关后，激活与生成请求会访问网关。不要读取、转发或记录客户的激活码。使用月卡时，请客户本人在网页中输入。

## 客户说“帮我装好并启动灵搭工作台”

1. 克隆客户提供的发行仓库，在根目录运行 `powershell -NoProfile -ExecutionPolicy Bypass -File .\install-and-start.ps1`。脚本自动下载并校验 Windows 运行组件。
2. 确认脚本显示健康检查通过后，用 Codex 内置浏览器（网页预览 / IAB）打开脚本输出的完整地址。使用实际端口。默认 5440，已占用时脚本选择空闲端口。显式验收可传 `-Port 5445 -SkipPluginRegistration`。备用端口跳过用户级插件注册。按实际输出说明插件注册状态。
3. 首次制作前，让客户本人在工作台「设置 → 授权与月卡」输入有效卡密。客户可以沿用自己的 Codex 登录方式。激活需要联网校时，已有工程仍可浏览。

失败时先给客户看最后一段中文提示。不要修改发行文件绕过检测。如新装插件尚未出现在 Codex，重载当前应用后再核验。

安装、更新或再次启动时，默认沿用 Codex 内置浏览器。若当前会话不支持内置浏览器，就把本机地址交给用户。只有用户明确要求外置浏览器时，才给安装脚本加 `-OpenExternalBrowser`。

### 安装成功后主动发给新用户

先用一句话说清启动状态和打开地址，然后主动发下面的 **3 步新手上手引导**。这三句要给出完整原话，方便用户直接复制。提醒把示例素材目录换成自己的目录。

1. **做第一条视频。**「帮我用日常口播模板建一个新项目，素材在我选的『我的素材』文件夹」。「05 模板与规则」已有 4 套模板，点「新建」或「打开」可进全屏画布自己搭流程。
2. **边看边改。**「把第 2 个镜头改短 2 秒、声音调大一点」。在「03 创作台」查看实时预览和返修结果。
3. **拿同版交付。**「导出同版四件套」。完成后到「04 发布与复盘」领取成片、封面、标题和工程。

最后告诉用户。右上「设置」或左侧底部的主题卡片都能切三色。以后说「帮我更新灵搭工作台」即可在原目录更新，保留 `data/` 和项目。

## 客户说“把灵搭工作台更新到最新版”

在原安装目录执行 `git pull --ff-only`，成功后重跑 `powershell -NoProfile -ExecutionPolicy Bypass -File .\install-and-start.ps1 -UpdateRuntime`。使用过指定端口或网关时继续传同一参数。保留 `data/` 和本地素材目录，禁止删目录、重置或重新克隆覆盖。更新后在 Codex 内置浏览器打开脚本输出的地址并检查原有项目。

安装器默认给当前 Windows 用户开启每日更新任务，本机时间凌晨 3 点运行。客户须开机并登录 Windows。任务只采用最新公开正式版，遇到本目录的运行实例或本地代码改动就暂缓。本次升级以前已经安装的客户，需手动更新一次才能开通。

客户要求关闭每日更新时，在原目录运行 `powershell -NoProfile -ExecutionPolicy Bypass -File .\update-daily.ps1 -Disable`。再次开启用 `-Enable`。日常安装和手动更新都会尊重已保存的关闭偏好。

## 场景二：客户日常制作

客户不会说工具名。你负责把大白话翻译成工作台工具调用。**每次写操作前先读当前版本**。

### 2.1 常用说法 → 工具

| 客户可能会说 | 你先调用 | 再调用 | 关键参数 |
|---|---|---|---|
| “新建一个项目” | `lingda_project_list` | `lingda_project_create` | `{name:"客户说的名字"}`；不要复用旧项目 id |
| “用这个素材做条片” | `lingda_project_read` / `lingda_project_list` | `lingda_project_create` | 客户把授权文件放入 workbench-input 的对应目录；调用 lingda_media_available 和 lingda_media_import 登记，再用 lingda_template_apply 绑定视频 |
| “套 05 模板 / 用那个口播模板” | `lingda_template_list` | `lingda_project_create` | `{name:"...", template_id:"模板 id"}`；模板只复制结构，不复制素材 |
| “改第 2 镜 / 第 2 段改短一点” | `lingda_project_read` | `lingda_task_submit`（或 `lingda_shot_patch`） | `{project_id, shot_id:"读取到的第二镜 ID", request_id:"唯一标识", expectedRevision:<刚读到的>, patch:{...}}` |
| “亮度/音量/速度改一下” | `lingda_project_read` | `lingda_task_submit` | patch 只含 `in/out/brightness/volume/speed/caption` |
| “导出四件套 / 出片” | `lingda_project_read` | `lingda_export_submit` | `{project_id, expectedRevision, deliverables:["video","cover","title","project"]}；只有固定 A 旧接口另需 expectedParams` |
| “导出好了吗 / 对一下” | `lingda_export_status` | — | 用同一项目和 revision，只查不重提；固定 A 沿用五项参数 |

> 如果工具列表里**没有** `lingda_project_create` / `lingda_template_list` / `lingda_shot_patch` / `lingda_export_submit`，说明客户装的插件不是本仓库配套版本：**停止操作，告诉客户“插件版本不对，需要重新安装”**，不要用网页上的演示按钮冒充真实执行。

### 2.2 版本与任务链（必须遵守）

1. 任何修改前先 `lingda_project_read`，拿到 `project_id` 和当前 `revision`。
2. 提交修改用 `lingda_task_submit`：`expectedRevision` 必须是刚读到的值，`request_id` 每次新任务唯一。
3. 如果用 lingda_task_submit 排队，才走 `lingda_task_claim` → `lingda_task_execute`；lingda_shot_patch 已走同一任务链（用返回的 `claim_token`）；不要跳过领取直接改工程。
4. 执行后用 `lingda_project_read` 回读同一 revision，确认工具返回 `succeeded` 才能说“改好了”。
5. 结果是 `needs_reconcile` 或网络未知：**保留原 `request_id` 查状态**，不要换 id 重投，不要说“可能成功了”。

### 2.3 导出四件套

- `video`：MP4 成片；
- `cover`：竖版封面图；
- `title`：标题文本；
- `project`：可编辑工程文件。
- 只有 `lingda_export_status` 返回每个文件 `verified:true` 且哈希一致，才能说“四件套齐了”。
- 导出等待超过 30 秒仍无结果：告诉客户“还在渲染，稍后用同一版本查状态”，不要重复提交。

### 2.4 防错红线

- **不改源码**：不编辑仓库里的 `.mjs/.js/.html/.css/.json`；安装问题交给 `install-and-start.ps1`。
- **不编造进度**：没有工具回执就不说“正在渲染/已完成/已上传”。
- **不覆盖旧版**：失败时保留上一版工程和成片；不要删除 `data/`、`exports/`、备份。
- **不碰隐私**：不读取、不上传客户素材到外部服务；不调用付费模型/云渲染。
- **不猜版本**：`revision` 不一致就停下来重新读，不要用“最新版本”硬写。
- **不乱换端口**：默认 5440；改端口会导致插件连不上，必须同时改插件配置，否则不要改。
- **不重复投递**：同一个 `request_id` 只对应一次修改；未知结果先查。

### 2.5 失败时怎么跟客户说

用一句事实 + 一个下一步，例如：

> “这次没改成：工作台提示版本对不上（你刚才在网页上也改过）。我先重新读一遍最新版本，再按你的要求改，旧版没丢。”

不要贴 JSON、堆栈、英文错误码。

---

## 3. 交付前的自检（给交付方，不是客户）

在本仓库根目录执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\preflight-audit.ps1
```

- 退出码 `0`：可以发客户；
- 退出码 `1`：发现本机路径、密钥或私有素材残留，按列出的文件和行号清理后再发；
- 退出码 `2`：扫描本身出错，检查路径与权限。

**这个脚本只读，不会修改仓库。**

## 授权与月卡

打开右上角「设置」→「授权与月卡」。如果需要绑定电脑，从这里复制机器码交给发卡方。收到卡密后粘贴到页面并激活。卡密只输入本机页面，避免贴进聊天。

到期仍可浏览本地工程和素材。已发的旧卡和新卡统一只核验月卡，无需中转绑定。

初次激活请联网。之后断网最多可继续校验 24 小时，电脑时间需正常同步。

新版同时接受 LD2 短卡和原 LD1 卡。卡密仅由用户在本机授权框输入。

## 客户需要额外工具时

引导客户打开「设置 → 工具下载」并查看各组件的说明和安装状态。只有在客户明确选择组件或全量安装后才开始下载。已安装的组件应先检查可用性。更新时保留原项目目录和 data/toolpacks。动效渲染的使用条件请参阅下载入口中的官方许可。
