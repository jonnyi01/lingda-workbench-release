---
name: lingda-workbench
description: 用本机灵搭工作台新建项目、采用模板、返修镜头和导出。
---

先读取项目与版本。用 lingda_project_list 查项目，lingda_template_list 查模板。新项目用 lingda_project_create。素材只从客户明确授权的本机工作目录登记，先 lingda_media_available，再 lingda_media_import。现有模板用 lingda_template_apply，按顺序传当前项目已有的视频素材标识。用 lingda_project_read 拿真实镜头 ID 与当前版，再 lingda_shot_patch；未知结果按原项目与请求号调用 lingda_task_get。先 lingda_export_submit，再按同一项目同一版本查询 lingda_export_status；四件套逐个核验后才交付。默认旧调用仍走固定 A；干净客户安装需要先建项目。不要把排队、未知或旧成片称作本版完成。
