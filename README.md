# DataMind — 公募基金定期报告智能分析

从基金定期报告（XBRL/XML/HTML 页面/PDF）一键完成：**数据抓取 → 11 表标准化提取 → 4 维分析 → Excel/Markdown 报告输出**，并提供带历史记录管理与横向对比的 Web 界面。

## 功能总览

**分析管线（CLI / Web 共用）**
- 解析 XBRL 实例 XML（生产级）、PDF 文本（兜底）、CSRC 报告 HTML 页面
- 11 表标准化提取（基本信息 / 财务指标 / 净值表现 / 资产负债 / 利润 / 净资产变动 / 投资组合 / 前十大持仓 / 行业配置 / 持有人结构 / 新发募集），缺失字段显式标记 `missingb`，不编造数值
- 4 维分析：
  - 维度1：管理规模（规模趋势、同公司对比、规模排名、集中度、变动归因）
  - 维度2：业绩表现（分阶段收益率、超额收益、收益-风险、同类排名、累计走势）
  - 维度3：资产配置（大类资产、行业分布、前十大持仓及集中度、债券品种）
  - 维度4：竞品对标（头部公司规模、同类业绩雷达、风格散点、规模-业绩矩阵、季度追踪）
- Excel 报告自动生成图表（折线/柱状/饼图/雷达/散点/气泡）

**Web 门户**（`web_portal.py`，端口 8787）
- 输入报告 URL 或上传 XML/XBRL → 一次生成抓取数据 + 4 维分析
- 双层预览：第一层 11 表抓取数据；第二层 4 维分析 + 图表
- 分析历史侧边栏：回看、单条删除、勾选批量删除（均带确认）
- 勾选 ≥2 条横向对比，6 个对比方向（基金规模对比 / 规模排名 / 各阶段收益率 / 超额收益 / 收益-风险评估 / 同类业绩排名）

## 快速开始

### 方式一：下载exe（免装Python，推荐给非技术用户）

从 [Releases](../../releases) 下载 `DataMind-vX.X.X-windows-x64.zip`，解压后**双击 `DataMind.exe`**——浏览器会自动打开分析页面（若未自动打开，访问 `http://127.0.0.1:8787`）。详细图文步骤、常见问题见压缩包内的《使用说明.txt》。分析结果保存在 exe 同级的 `output/web_runs/` 目录。

### 方式二：下载 macOS 版（Apple 芯片 Mac）

从 [Releases](../../releases) 下载 **`DataMind-vX.X.X-macos-arm64.dmg`**（推荐，双击后把 DataMind 拖进"应用程序"），或用 `.zip` 版解压后手动拖进"应用程序"。

- 仅支持 **Apple 芯片（M1/M2/M3/M4）**；Intel Mac 请用「手机/服务器」那一节的浏览器方式访问
- 首次打开会被 macOS 拦截一次（未做付费开发者签名），按压缩包内 `USER_GUIDE.txt` 里的两种提示对号处理即可：**系统设置 → 隐私与安全性 → 仍要打开**，或终端执行 `sudo xattr -rd com.apple.quarantine /Applications/DataMind.app`
- 分析记录保存在 `~/DataMind/`，删除软件不会丢

从源码自行构建 macOS App：`./build_mac.sh v1.1.2`（产出 `dist/DataMind-*-macos-arm64.dmg` 与 `.zip`）。

### 方式三：从源码运行

要求 Python 3.11+。

```bash
git clone <your-repo-url> datamind
cd datamind
pip install -r requirements.txt
python web_portal.py
```

打开 <http://127.0.0.1:8787>。

### 手机 / iPad（iOS、Android）访问

应用本体是 Web 服务，手机浏览器即可使用（界面已适配移动端，无需安装任何东西）。两种方式：

**方式一：局域网**——电脑运行 `python web_portal.py --host 0.0.0.0`，手机连同一 Wi-Fi 访问 `http://<电脑IP>:8787`（`ipconfig` 查看 IPv4 地址；首次运行 Windows 防火墙弹窗请选"允许"）。此模式下手机能用的前提是电脑开着服务。

**方式二：部署到服务器（推荐，任何设备随时可用）**——把服务跑在云主机或 NAS 上：

```bash
docker build -t datamind .
docker run -d --name datamind -p 8787:8787 -v datamind_output:/app/output datamind
```

之后所有设备访问 `http://<服务器IP>:8787`。推 `v*` tag 发版时，CI 会自动把 Docker 镜像发布到 `ghcr.io/<用户名>/datamind`，服务器上 `docker pull` 即可升级。

**把网页变成手机上的"App"（PWA）**：iPhone Safari 打开地址 → 分享按钮 → **添加到主屏幕**，即可获得带图标的独立全屏窗口，体验接近原生 App。

### 命令行

```bash
# 样例数据
python app.py --input data/sample_xbrl

# 直接分析报告 URL
python app.py --input-url "http://eid.csrc.gov.cn/xbrl/REPORT/HTML/..."

# 按清单批量下载后分析
python app.py --download-manifest data/sample_manifest.csv --download-dir data/downloaded_xbrl

# 自定义输出与基金过滤
python app.py --input path/to/xbrl_folder --output output/report.xlsx --funds "华夏成长精选A,博时稳定债券C"
```

输出：`output/fund_competitor_report.xlsx` + `output/fund_competitor_report.md`。

## 测试

```bash
pip install -r requirements-dev.txt
pytest tests -v
```

测试覆盖：端到端管线（11 表生成、missingb 标记）、4 维分析工作簿（工作表结构、图表数量）、Web 全部路由（上传/回看/对比/单条与批量删除/路径穿越防护）。

## 打包 Windows exe

```bash
build_exe.bat
```

产物：`dist/DataMind.exe`（单文件，内嵌模板与静态资源，输出目录定位在 exe 同级）。

## 打包 macOS App

```bash
./build_mac.sh v1.1.2      # 参数可选，默认取最近一次 git tag
```

产物：`dist/DataMind-v1.1.2-macos-arm64.dmg` + `.zip`（内含 `DataMind.app` 与中文 `USER_GUIDE.txt`）。脚本会做版本号/bundle id 注入、App 图标生成和 ad-hoc 签名校验；首次启动仍需用户在系统设置里放行一次（见使用说明）。

## 发版流程

推送 `v*` 格式的 tag（如 `v1.0.0`）后，GitHub Actions 自动：跑全量测试 → PyInstaller 构建 Windows x64 exe → 创建 Release 并附上 exe。详见 `.github/workflows/release.yml`。

## 项目结构

```
app.py                    CLI 入口
web_portal.py             Web 门户入口（Flask）
web_app.py                桌面 UI 入口（Tkinter）
build_exe.bat             PyInstaller 打包脚本（Windows）
build_mac.sh              PyInstaller 打包脚本（macOS，产出 .app/.dmg/.zip）
src/datamind/
  pipeline.py             端到端编排
  xbrl_parser.py          XBRL 解析（contextRef 维度拆分 A/C 份额）
  html_parser.py          CSRC 报告 HTML 抓取
  pdf_parser.py           PDF 文本解析（兜底）
  cleaning.py             清洗与标准化
  selected_analysis.py    11 表选择提取 + 4 维分析模板
  comparison.py           多 run 横向对比
  reporting.py            Excel/Markdown 报告
  downloader.py           URL 清单下载
  config.py               字段/标签别名配置
data/sample_xbrl/         样例数据
tests/                    pytest 测试
.github/workflows/        CI 与 Release 工作流
```

## 说明

- 解析器映射常用标签别名，可在 `src/datamind/config.py` 扩展；XBRL 标签不同时在 `FIELD_TAG_CANDIDATES` 里补充候选标签
- PDF 提取基于文本正则，支持常见中英文字段；特殊模板可调整 `src/datamind/pdf_parser.py`
- 追求稳定与精确的季度对比时，优先使用监管/基金公司 XBRL 实例 XML 而非 PDF
- 本项目仅供个人研究使用，不构成任何投资建议

## License

[MIT](LICENSE)
