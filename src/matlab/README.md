# MATLAB 代码结构说明

本目录实现题目 1--4 的定位、巡检和清除算法，并支持两种运行环境：带真值的离线模拟，以及仅经由本机官方练习接口交互的在线练习。所有坐标单位为 m，方位角单位为 °。

## 目录职责与调用关系

```text
题 1：problem1Localization

题 2：problem2SecondPoint
      ├─ problem2FirstPriorClearance
      ├─ localizationGeometryBounds
      │   └─ minimumEnclosingCircle2D
      └─ localizationMecBounds（兼容包装）

题 3：problem3AllDirection ── simulation/offline/problem3OfflineSimulator（默认离线模拟）
      │                       或 officialJammersClient（官方练习）
      └─ 内部：路径规划、半平面裁剪、安全域/MEC 更新、补测点选择、绘图

题 4：problem4MixedDirection ─ simulation/offline/problem4OfflineSimulator（默认离线模拟）
      │                         或 officialJammersClient（官方练习）
      └─ 内部：快速搜索、三角网格保证搜索、安全域/MEC 更新、兜底清除、绘图

仿真入口（位于 simulation/automation）
  ├─ Q3.m：offlineSet=0/1 → 线上演练或离线环境
  └─ Q4.m：offlineSet=0/1 → 线上演练或离线环境
```

各 `problem*.m` 是可直接调用的顶层函数；同一文件中其余函数均为局部实现细节，不作为跨文件 API。题 1 只计算定位多边形、直径及直径圆覆盖性，不使用 MEC；题 2--4 使用独立的 `minimumEnclosingCircle2D.m` 计算各自定位安全域的最小包围圆。

## 文件说明

| 文件 | 角色 | 主要输入与输出 |
| --- | --- | --- |
| `problem1Localization.m` | 题 1：把每次示向及其误差转为两个半平面，求公共可行多边形，计算区域直径，并逐顶点判断直径圆能否覆盖该区域。 | 输入检测点 `n×2`、方位 `n×1`、误差；输出 `vertices`、`diameter`、`circleCenter`、`circleRadius`、`diameterCircleCovers` 等结构体字段。 |
| `minimumEnclosingCircle2D.m` | 通用二维 MEC 求解器。枚举由 1、2、3 个点支撑的候选圆，保留覆盖全部输入点的最小圆。 | 输入有限的 `n×2` 点集；输出圆心、半径、支撑点下标。 |
| `problem2FirstPriorClearance.m` | 题 2 的标准局部几何校验。精确计算第二检测点到首次先验扇环的最短距离。 | 返回到 (5\le r\le1500,\ |\phi|\le\varepsilon) 先验区域的距离及 5 m 严格分离阈值。 |
| `localizationGeometryBounds.m` | 题 2 的统一鲁棒几何复核。把首次先验中的可能源方向连同未来第二次读数中心的 `±1°` 偏移映射为连续播报角区间，以内、外包先验多边形计算最坏直径和最坏 MEC 半径的下界/上界。 | 输入一个或多个、且距首次先验区域严格大于 5 m 的第二点；每行输出 `[直径下界, 直径上界, MEC下界, MEC上界]`，第二输出给出角度范围与网格证书。 |
| `localizationMecBounds.m` | 兼容原有调用的 MEC 包装器，内部复用 `localizationGeometryBounds`。 | 每行仍输出 `[MEC下界, MEC上界]`；保留原错误标识符。 |
| `problem2SecondPoint.m` | 题 2：先以最坏交会角和近似定位尺度产生互补种子，再对有限候选集按鲁棒直径上界初筛，最后按鲁棒 MEC 上界主选、直径上界次选。可选导出 CSV 表和 PNG 图。 | 返回四类候选点、近似指标、直径/MEC 界、候选数、网格精度及优化器状态；仅接受 `fminimax` 的成功退出状态和满足全部约束的点。 |
| `simulation/offline/problem3OfflineSimulator.m` | 题 3 全向源的可复现实验环境，实现 `measure`、`clear` 和机器人运动/时间统计。 | 由随机种子生成源位置和接收半径；`HasGroundTruth=true`。 |
| `problem3AllDirection.m` | 题 3 端到端策略：六边形搜索点覆盖、20 个频道扫描、机会补测、基于安全域 MEC 的自适应定位和清除。 | 可选图、结果表、种子、源数、模拟器；返回策略状态和机器人统计。 |
| `simulation/offline/problem4OfflineSimulator.m` | 题 4 混合源离线环境；在题 3 规则上增加定向源的半平面接收约束，也支持注入固定场景。 | 提供位置、接收半径、是否定向、方向等真值。 |
| `problem4MixedDirection.m` | 题 4 端到端策略：先走短路径快速发现，再按三角网格保证覆盖；定位失败时在安全域上生成清除网格兜底。 | 可选图、结果表、种子、源数、场景、模拟器；返回搜索、清除和统计结果。 |
| `simulation/automation/support/officialJammersClient.m` | 本机官方练习 HTTP 客户端。将策略所需的 `measure`/`clear` 接口映射到 `/enter`、`/measure`、`/clear`、`/exit`。 | 仅允许 `http://127.0.0.1:<port>`；维护机器人状态和可脱敏的请求历史。 |
| `simulation/automation/support/runOfficialPracticeMatlab.m` | 在线练习支持：建立客户端、执行题 3/4 策略、捕获异常并写出审计日志。 | 由 `Q3.m`、`Q4.m` 调用。 |
| `simulation/automation/Q3.m`、`Q4.m` | 题 3、题 4 的单文件统一入口，内含 CSV 追加逻辑。 | `offlineSet=0` 接本机 2026 官方演练接口；`offlineSet=1` 运行离线仿真。 |

## 核心数据流

### 题 1--2：由示向约束到定位误差

1. 每条带误差的方位观测被转换为两条边界射线对应的半平面。
2. 半平面相交得到目标位置的凸可行域；题 1 报告其顶点和直径，并逐顶点检查直径圆覆盖性。
3. 题 2 在候选第二观测点上评估最坏交会角和近似误差；几何复评把 `真实源方向 + 未来读数偏移` 转换为所有可能第二次播报方位，分别计算定位区域直径和 MEC 半径的上下界。
4. 有限候选集先按最坏直径上界筛成短名单，再按最坏 MEC 半径上界选择最终点；MEC近似并列时，以直径上界作为次级判据。

题 2 使用 `fminimax`，因此需要 MATLAB Optimization Toolbox。`problem2SecondPoint()` 无参调用时会缓存结果；传入输出路径时会写表格或导出图像。

### 题 3--4：巡检、定位、清除闭环

两题的顶层策略都维护 20 个频道的 `states` 数组。每个元素主要包含：

- `Status`：`UNKNOWN`、`FOUND`、`CLEARED`、`ABSENT` 或 `UNRESOLVED`；
- `PositivePoints` / `Bearings`：收到示向信号的观测位置及方位；
- `NoSignalPoints`：无信号观测位置；
- `SafePolygon`：由目标活动范围、示向扇形和接收范围组成的保守可行多边形；
- `MecCenter`、`MecRadius`、`MecHistory`：安全域的最小包围圆及其收敛记录；
- 题 4 另记录机会补测与兜底清除网格的信息。

收到 `direction` 后，`updateGeometry` 会更新安全多边形与 MEC；MEC 半径达到 `ClearThreshold` 后，策略在圆心执行清除。收到 `near` 时直接尝试清除；`no_signal` 则用于收集负观测信息。题 3 在必要时挑选保证可接收的额外观测点继续缩小安全域；题 4 对未能直接清除的频道，在安全域上布置三角清除网格，给出覆盖性兜底。

模拟器与 `officialJammersClient` 对策略暴露相同的最小接口：

```matlab
response = simulator.measure(point, channel, cfg);  % Type: direction / near / no_signal
success  = simulator.clear(point, channel, cfg);
robot    = simulator.Robot;
```

因此题 3/4 的策略可以把离线模拟器替换为官方客户端而无需改动主流程。在线客户端不依赖源位置真值，故结果中的清除率、源数和安全域真值校验会记为 `NaN`；这是避免在线模式错误使用隐藏真值的设计。

两题还使用题面给出的源数上界 16 作为独立完成证书：一旦成功清除 16 个源，未访问搜索点和未判定频道都不可能再包含新源，算法立即退出，并把 `CompletionReason` 记为 `source_count_upper_bound`。源数为 10--15 时不会触发该证书，仍按覆盖证书或全频道判定完成。`FailedOpticalAttemptCount` 只统计算法主动进行、但未命中的提前清除尝试，与兜底清除网格失败分开。

题 4 进一步使用源数感知的搜索/定位联合调度：当 16 个不同频道已经收到正信号、状态进入 `FOUND` 或 `CLEARED` 时，`MaxSourceCountDiscovered=true`，证明全部可能源都已发现。算法会在当前站停止继续扫描未知频道，并取消剩余搜索锚点，只调度已发现源的定位和清除；只有实际清除满 16 个源后才把任务记为完成。该优化不把“已发现”误当成“已清除”，也不修改 `ContinuousDirectionCoverage` 的真实值。

### 离线随机源设置

默认离线模拟使用 `mrg32k3a` 私有随机流，不读写 MATLAB 全局 `rng`。频道抽样、径向位置、极角、接收半径、源类型、定向角和测量误差分别使用独立子流；更换 `NoiseSeed` 不会改变场景真值，更换 `ScenarioSeed` 也不会隐式改变噪声配置。默认示向误差为带种子的固定哈希，并将输出量化到官方测评日志使用的 0.01°。

```matlab
cfg = struct(TargetRadius=1800,ReceiveMin=1000,ReceiveMax=1500, ...
    BearingError=1,Speed=5);
options = struct(ScenarioSeed=42,NoiseSeed=31415, ...
    ErrorMode="iid_uniform",QuantizeBearing=true);
sim3 = problem3OfflineSimulator(42,12,cfg,options);
r3 = problem3AllDirection("","",42,12,sim3);

sim4 = problem4OfflineSimulator(42,12,cfg,[],options);
r4 = problem4MixedDirection("","",42,12,[],sim4);
```

`ErrorMode` 有四种：

- `fixed_hash`：默认模式；同一种子、频道和位置始终重放同一误差，适合算法回归。
- `iid_uniform`：每次有效示向独立抽取 `[-1°,1°]` 均匀误差，适合总体性能估计。
- `channel_bias`：每个频道保持一个固定偏置，适合检验系统性标定误差。
- `boundary_alternating`：在 `-1°` 与 `+1°` 边界交替，适合确定性最坏边界压力测试。

四种模式都严格限制误差界；当 `QuantizeBearing=true` 时还保证输出为 0.01° 的整数倍。推荐把 `fixed_hash` 作为持续集成回归基线，以 `iid_uniform` 做大规模蒙特卡洛，以后两种模式做确定性鲁棒性门禁。

## 运行入口与产物

离线运行（可选路径为空字符串表示不导出对应产物）：

```matlab
r1 = problem1Localization(points, bearings, 1);
r2 = problem2SecondPoint("figures/generated/q2.png", "results/generated/q2.csv");
r3 = problem3AllDirection("figures/generated/q3.png", "results/generated/q3.csv");
r4 = problem4MixedDirection("figures/generated/q4.png", "results/generated/q4.csv");
```

统一入口：

```matlab
[result, logDir] = runQ3(0,"team_id"); % 线上：127.0.0.1:2026
[result, logDir] = runQ4(0,"team_id");
r3 = runQ3(1);                         % 离线：默认种子、12个源
r4 = runQ4(1);
```

每次调用 `simulation/automation/Q3.m` 或 `Q4.m` 只追加一行摘要：分别写入 `simulation/automation/csv/problem3.csv` 和 `problem4.csv`，不会覆盖历史运行记录。第二列为本次运行平均每个已清除源耗时，第三列为包含本次在内最近 30 次运行的平均值。

`runQ3()` / `runQ4()` 顶部的 `defaultOfflineSet=0` 是默认开关；改成 `1` 即默认离线。旧写法 `runQ3("team_id")`、`runQ4("team_id")` 仍按线上模式运行。线上队号按“调用参数 → 环境变量 `JAMMERS_ROBOT_ID` → 被 Git 忽略的 `local/simulator_robot_id.txt`”自动读取；三处都没有时才首次询问并保存。线上日志写入 `results/generated/plaintext_logs/q[3|4]-<timestamp>/`：

- `run.log`：MATLAB 控制台日志；
- `events.jsonl`：逐次 HTTP 事件，机器人编号已脱敏；
- `result.json` 与 `result.mat`：策略返回结构体；
- `summary.json`：运行模式、动作统计、耗时与异常摘要。

离线策略的 `resultFile` 由 `writetable` 生成汇总 CSV，`figureFile` 由 `exportgraphics` 生成 PNG。输出目录应由调用者预先创建；代码不会自动创建图表或 CSV 的父目录。

## 维护注意事项

- 顶层函数的可选参数按位置传递，扩展参数时应保持现有顺序，避免破坏现有调用。
- `problem3AllDirection` 和 `problem4MixedDirection` 的局部 `cfg` 是算法假设的集中位置；修改搜索半径、接收范围、角度误差或清除阈值时，应同时复核覆盖保证与结果解释。
- 在线适配器只允许回环地址，且 `redactedHistory()` 会移除 `robot_id`；不要绕过这一日志脱敏路径。
- `theme`、`exportgraphics`、`jsonencode(..., PrettyPrint=true)` 等绘图/序列化调用要求相对较新的 MATLAB 版本；题 2 还需要 Optimization Toolbox。
