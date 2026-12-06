# GoutDust · 职业粉尘暴露与痛风

基于 NHANES 2007–2012 的横断面分析与研究展示页，包含摘要、结果、汇总数据下载和 R 代码复现说明。

主页发布地址：<https://goutdust.github.io/>（以 GitHub Pages 部署成功为准）。

## 研究摘要

合并 NHANES E/F/G 三个周期，对 20–79 岁成人进行复杂抽样加权子总体分析。主分析包含 13,798 人，其中 572 例自报医生诊断痛风，3,058 人报告职业有机粉尘暴露。调整年龄、性别、种族/族裔、教育、家庭收入贫困比、BMI 与吸烟史后，有机粉尘暴露的调整后 OR 为 1.4171（95% CI 1.1318–1.7743，P = 0.00335）；四类暴露比较的 Holm 校正 P = 0.01340。

调整后 PR 为 1.3820；未暴露与暴露组的标准化患病率分别为 3.12% 和 4.28%，差值为 1.15 个百分点。横断面结果不支持因果推断；暴露年限未呈现单调递增关系。

## 复现

需要 R，以及 haven、dplyr、survey、ggplot2。实际验证环境和包版本见 `results/session_info.txt`。未锁定依赖版本。

```sh
git clone https://github.com/GoutDust/GoutDust.github.io.git
cd GoutDust.github.io
Rscript -e 'install.packages(c("haven","dplyr","survey","ggplot2"), repos="https://cloud.r-project.org")'
Rscript scripts/download_data.R
Rscript run_analysis.R
```

已有原始数据时：

```sh
Rscript run_analysis.R "--data-dir=D:/your-data/nhanes"
```

下载器读取 CDC 官方公开数据：2007、2009、2011 年目录中的 DEMO、OCQ、MCQ、BMX、SMQ、ALQ、BIOPRO（E/F/G）共 21 个 XPT。数据文件不纳入版本控制。下载器使用 haven 检查 XPT 格式，防止将 HTML 错误页当作数据。

`run_analysis.R` 在同一 R 会话中运行 Step 1–13 和 step3a，输出到仓库的 `results/`。单独运行某一步时，应先在仓库根目录运行 Step 1，并满足脚本顶部的对象依赖。统计模型与原始脚本保持一致，仅调整路径兼容性及缺失值展示字符。

| 步骤 | 功能 |
| --- | --- |
| 1 | 读取合并数据、变量重编码、完整抽样设计与子总体定义 |
| 2–4、3a | 主模型、四类暴露比较、扩展队列敏感性分析、PR 和患病率差 |
| 5–6 | 流程图和森林图，PNG/PDF 输出 |
| 7–8 | 饮酒/肌酐敏感性分析与暴露年限 |
| 9–12 | Table 1、Table 2、Table 3、Table S1 |
| 13 | 职业/行业调整与联合暴露模型 |

应核对 `results/step2_primary_model_domain.csv` 的 N = 13798、gout_cases = 572、adjusted_OR ≈ 1.4170955。网页与输出均采用修订后的 domain 分析结果，未混入旧版 CSV。代码中 `diesel_exhaust` 对应 OCQ550，网页依据问卷含义表述为职业废气。

## 网页更新与预览

网页由原生 HTML/CSS/JavaScript 构成，无 npm 依赖。Python 3 用于从 CSV 生成静态表格、检查站内链接、生成结果文件 SHA-256 索引。

```sh
python scripts/build_site.py
python -m http.server 8000
```

打开 <http://localhost:8000/>。直接打开 `index.html` 也可浏览。更新数据后应运行构建脚本；脚本自动刷新三组表格和文件索引，摘要、头部数字、患病率面板及解释文字仍需按新结果审核更新。

## GitHub Pages 部署

将本目录文件提交并推送到 `main`，在仓库 Settings → Pages → Build and deployment → Source 选择 **GitHub Actions**，然后运行 `Deploy research page` 工作流。工作流只将 `index.html`、`.nojekyll`、`assets/` 和汇总 `results/` 发布到 Pages。页面目标地址为 <https://goutdust.github.io/>。

参考：[GitHub 官方部署文档](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)。如果已有“Deploy from a branch”配置，也可以选择 main / root 直接部署本站的静态文件。

## 数据与使用说明

数据来自 [CDC/NCHS NHANES](https://wwwn.cdc.gov/nchs/nhanes/search/datapage.aspx)。暴露定义参考 [OCQ_E 官方问卷与数据字典](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2007/DataFiles/OCQ_E.htm)。仓库提供分析代码、汇总结果和图表，不重新分发个体级数据。当前未附开源许可证，具体使用授权由仓库所有者补充；未据此宣称任何论文已发表。
