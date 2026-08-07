# 数学建模

用于组织数学建模题目的数据、模型、实验、图表和 LaTeX 报告。项目面向公开仓库，提交内容应当可复现、可审计且不包含敏感信息。

## 工具链

- Python：数据处理、数值计算、统计分析和绘图。
- MATLAB：矩阵计算、优化、仿真和交叉验证。
- LaTeX：中文技术报告、公式、表格和参考文献。
- Markdown：项目说明、实验记录和数据字典。

## 目录约定

```text
.
├── data/
│   ├── raw/                 # 原始数据；默认不提交
│   └── processed/           # 清洗后的可公开数据
├── figures/
│   └── generated/           # 由代码生成的图表
├── notebooks/               # 可复现实验笔记本
├── reports/                 # 过程记录和最终材料
├── results/
│   └── generated/           # 中间结果和模型输出
├── src/
│   ├── matlab/              # MATLAB 脚本和函数
│   └── python/              # Python 脚本和模块
├── tex/                     # LaTeX 源文件
├── .agents/skills/          # 项目专用 Codex 工作流
├── AGENTS.md
└── README.md
```

## Python 环境

建议使用项目虚拟环境，并在依赖发生变化时更新 `requirements.txt`：

```powershell
python -m venv .venv
.\\.venv\\Scripts\\Activate.ps1
python -m pip install -r requirements.txt
```

## LaTeX 编译

中文报告优先使用 XeLaTeX。将源文件放入 `tex/`，将辅助文件和临时产物保留在被忽略的位置；提交前检查公式、图表、引用和页码。

## MATLAB 运行

将入口脚本和函数放入 `src/matlab/`。运行前明确输入文件、输出目录、随机种子、单位和参数；不要提交 MATLAB 自动生成的缓存或编译目录。

## 公开仓库发布前检查

1. 检查 `git status` 和暂存区，只保留有意提交的文件。
2. 确认没有 API key、密码、令牌、`.env`、私有数据、个人信息或超大文件。
3. 确认数据许可、引用来源、模型假设和运行方法已记录。
4. 运行最小样例和 `git diff --check`。

当前仅完成本地项目初始化；GitHub 远程地址、仓库名和可见性设置需要在明确目标后单独配置和验证。
