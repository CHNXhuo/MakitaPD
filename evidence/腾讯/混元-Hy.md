
### [A1] doctor 桥连接验证
- 时间: 2026-12-17 13:55:01 +0800
- 厂商/模型/版本: 腾讯 / 混元 / Hy
- 命令: `lceda-pro /e/apps/lceda-pro/lceda-pro.exe doctor`
- 结果: **PASS**
- 摘要: `{"ok":true,"value":{"endpoint":"JLCEDAPro45b4c364","connected":true,"bridgeVersion":"4.1.128.eafc08c8","versionMatch":true,"resultChannel":true},"logs":[],"durationMs":4} `
- 原始输出:
```text

{"ok":true,"value":{"endpoint":"JLCEDAPro45b4c364","connected":true,"bridgeVersion":"4.1.128.eafc08c8","versionMatch":true,"resultChannel":true},"logs":[],"durationMs":4}
```


### [A2] session list 识别GUI窗口
- 时间: 2026-12-17 13:55:03 +0800
- 厂商/模型/版本: 腾讯 / 混元 / Hy
- 命令: `lceda-pro /e/apps/lceda-pro/lceda-pro.exe session list`
- 结果: **PASS**
- 摘要: `{"ok":true,"value":[{"sessionId":"49cff448-b71b-476d-af60-4703aaf2082a","renderId":2,"status":"alive","headless":false,"origin":"user","path":null,"title":"嘉立创EDA(专业版) - V4.1.128"}],"logs":[],"durationMs":0} `
- 原始输出:
```text

{"ok":true,"value":[{"sessionId":"49cff448-b71b-476d-af60-4703aaf2082a","renderId":2,"status":"alive","headless":false,"origin":"user","path":null,"title":"嘉立创EDA(专业版) - V4.1.128"}],"logs":[],"durationMs":0}
```


### [A3] mode query 运行模式
- 时间: 2026-12-17 13:55:06 +0800
- 厂商/模型/版本: 腾讯 / 混元 / Hy
- 命令: `lceda-pro /e/apps/lceda-pro/lceda-pro.exe mode query`
- 结果: **PASS**
- 摘要: `{"ok":true,"value":{"mode":"ONLINE"},"logs":[],"durationMs":0} `
- 原始输出:
```text

{"ok":true,"value":{"mode":"ONLINE"},"logs":[],"durationMs":0}
```


### [A4] doc api 查询工程接口
- 时间: 2026-12-17 13:55:08 +0800
- 厂商/模型/版本: 腾讯 / 混元 / Hy
- 命令: `lceda-pro /e/apps/lceda-pro/lceda-pro.exe doc api --class-name DMT_Project`
- 结果: **PASS**
- 摘要: `{"ok":true,"value":{"title":"文档树 / 工程管理类","visibility":"public","methods":[{"name":"openProject","comment":"打开工程","visibility":"public","hasRemarks":true},{"name":"createProject","comment":"创建工程","visibility":"beta","hasRemarks":true},{"name":"modifyProjectFriendlyName","comment":"修改工程友好名称","hasRemarks":false},{"name":"modifyProjectDescription","comment":"修改工程描述","hasRemarks":false},{"name":"modifyProjectCollaborationMode","comment":"修改工程协作模式","hasRemarks":true},{"name":"moveProject","comment":"移动工程","hasRemarks":false},{"name":"moveProjectToFolder","comment":"移动工程到文件夹","visibility":"public","hasRemarks":true},{"name":"copyProject","comment":"复制工程","hasRemarks":false},{"name":"getAllProjectsUuid","comment":"获取所有工程的 UUID","visibility":"public","hasRemarks":true},{"name":"getProjectInfo","comment":"获取工程属性","visibility":"public","hasRemarks":true},{"name":"getCurrentProjectInfo","comment":"获取当前工程的详细属性","visibility":"public","hasRemarks":true},{"name":"deleteProject","comment":"删除工程","hasRemarks":false},{"name":"waitForReady","comment":"等待工程就绪","visibility":"beta","hasRemarks":true},{"name":"getReadyState","comment":"获取工程的就绪状态","visibility":"beta","hasRemarks":true}],"callPath":"dmt_Project"},"logs":[],"durationMs":279} `
- 原始输出:
```text

{"ok":true,"value":{"title":"文档树 / 工程管理类","visibility":"public","methods":[{"name":"openProject","comment":"打开工程","visibility":"public","hasRemarks":true},{"name":"createProject","comment":"创建工程","visibility":"beta","hasRemarks":true},{"name":"modifyProjectFriendlyName","comment":"修改工程友好名称","hasRemarks":false},{"name":"modifyProjectDescription","comment":"修改工程描述","hasRemarks":false},{"name":"modifyProjectCollaborationMode","comment":"修改工程协作模式","hasRemarks":true},{"name":"moveProject","comment":"移动工程","hasRemarks":false},{"name":"moveProjectToFolder","comment":"移动工程到文件夹","visibility":"public","hasRemarks":true},{"name":"copyProject","comment":"复制工程","hasRemarks":false},{"name":"getAllProjectsUuid","comment":"获取所有工程的 UUID","visibility":"public","hasRemarks":true},{"name":"getProjectInfo","comment":"获取工程属性","visibility":"public","hasRemarks":true},{"name":"getCurrentProjectInfo","comment":"获取当前工程的详细属性","visibility":"public","hasRemarks":true},{"name":"deleteProject","comment":"删除工程","hasRemarks":false},{"name":"waitForReady","comment":"等待工程就绪","visibility":"beta","hasRemarks":true},{"name":"getReadyState","comment":"获取工程的就绪状态","visibility":"beta","hasRemarks":true}],"callPath":"dmt_Project"},"logs":[],"durationMs":279}
```

