# 2026 CUMCM Problem B — 无线电干扰源定位与清除

2026 年高教社杯全国大学生数学建模竞赛 B 题（无线电干扰源定位与清除）求解代码、离线仿真器、实验数据、图表与技术报告仓库。

## 问题概览

- **问题 1（静态测向定位与反例分析）**：基于带界测向误差的半平面交会构建可行定位多边形，分析直径圆与最小包络圆（MEC）在最坏误差界上的性质（[problem1Localization.m](src/matlab/problem1Localization.m)）。
- **问题 2（第二观测点鲁棒选点）**：在保证下一站接收信号的可行域内，结合鲁棒直径粗筛与最坏 MEC 复评选择第二观测点（[problem2FirstPriorClearance.m](src/matlab/problem2FirstPriorClearance.m)、[problem2SecondPoint.m](src/matlab/problem2SecondPoint.m)）。
- **问题 3（全向干扰源自主搜索与清除）**：面向未知数量与位置的 10–16 个全向干扰源，采用 100 m 单元覆盖证书、安全移动、正负信号半平面收缩、$\beta=0.8$ 保证收缩与有限试探清除策略（[problem3AllDirection.m](src/matlab/problem3AllDirection.m)）。
- **问题 4（全向与定向混合干扰源联合求解）**：将状态空间扩展为“位置 × 发射方向”，联合全向/定向外包集合、阴影推断、双探针收缩与光学覆盖完成混合干扰源清除（[problem4MixedDirection.m](src/matlab/problem4MixedDirection.m)、[q4JointFeasibleSet.m](src/matlab/q4JointFeasibleSet.m)）。

## 目录结构

```text
├─ src/
│  ├─ matlab/      核心求解算法、几何工具与离线随机流实现
│  └─ python/      论文几何配图与统计图生成脚本
├─ tests/        MATLAB 单元测试与边界验证用例
├─ simulation/
│  ├─ offline/     问题 3、4 独立离线仿真器
│  └─ automation/  仿真器批量运行与自动化适配器（支持环境变量配置）
├─ data/           整理后的问题 1–4 数值结果与离线验证 CSV
├─ results/        问题 3、4 批量仿真与正式测试汇总结果
├─ figures/        论文主图与补充配图（含 PDF/PNG 与清单）
├─ notebooks/      问题 1–4 建模思路与方案详解文档
├─ reports/        各问技术报告与验证分析文档
└─ task/           竞赛原题（B题.pdf）与官方附件
```

## 快速开始

### 1. 环境要求

- **MATLAB**（推荐 R2023b 及以上版本，用于运行求解算法、离线仿真与单元测试）
- **Python 3.10+**（可选，用于生成配图或运行自动化脚本，依赖 `numpy`、`matplotlib` 等）

### 2. 运行离线求解与单元测试（MATLAB）

将 `src/matlab` 与 `simulation/offline` 加入 MATLAB 路径后即可运行各问函数与测试：

```matlab
addpath('src/matlab', 'simulation/offline', 'tests');

% 运行单元测试
runtests('tests');
```

有关 MATLAB 入口的详细参数说明，参见 [src/matlab/README.md](src/matlab/README.md)。

### 3. 运行批量仿真脚本（可选）

`simulation/automation/` 提供了离线与本地演练仿真器的自动化启动脚本。如需连接本地演练接口，请通过环境变量 `JAMMERS_ROBOT_ID` 提供队号，勿将个人或队伍标识硬编码进代码：

```powershell
$env:JAMMERS_ROBOT_ID = "<your_robot_id>"
python simulation/automation/python/runQ3.py
```

详细说明参见 [simulation/README.md](simulation/README.md) 与 [simulation/automation/README.md](simulation/automation/README.md)。

### 4. 生成论文配图（Python）

```powershell
python src/python/generate_problem12_figures.py
python src/python/generate_paper_geometric_figures.py
python src/python/generate_paper_supplement_figures.py
```

## 相关文档

- 方案详解：[第一问](notebooks/第一问方案解释.md) | [第二问](notebooks/第二问方案解释.md) | [第三问](notebooks/第三问方案解释.md) | [第四问](notebooks/第四问方案解释.md)
- 技术报告：[问题一](reports/问题1/report.md) | [问题二](reports/问题2/report.md) | [问题三](reports/问题3/report.md) | [问题四](reports/问题4/report.md)
