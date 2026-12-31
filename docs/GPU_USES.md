# 4090 这类 GPU 还能怎么用（调研 + 我们的可用清单）

> 你让我「检索别人怎么用、有哪些用途」——这页汇总公开资料（NVIDIA 官方、PubMed 论文、算力租赁平台等）
> 并结合 labguard 的实际情况，给出「**我们能用的**」清单。
> 调研日期：2026-12-26 ｜ 检索渠道：百度/知乎/Bing 类通用搜索 · PubMed/PMC · NVIDIA 官网 · 算力平台（算家云）

## 一、别人怎么用 4090（公开资料汇总）

| 用途类别 | 具体怎么用 | 速度/效果（公开报道） |
|---|---|---|
| **① 深度学习 / 大模型** | 训练（LoRA 微调）、推理（18GB 级模型、ComfyUI、视频工作流） | 4090 24G 是「单卡推理/微调」的主力；算力租赁平台把它列为「单价 1.24 元/卡时」档 |
| **② 统计重采样加速** | **permgpu（RNA 微阵列置换检验，GPU 比优化 C 快数十倍）**；**permGPU / GPU 随机置换检验（fMRI）**：10 万次置换 GPU 9 分钟 vs C 7 天（~1100×） | PubMed: permGPU(2010)、Eklund(2011) PMC3199190 |
| **③ 生物信息/基因组** | **tensorQTL**：GPU 做 QTL 映射（**>200× 加速、成本降 5-10×**）；GWAS 基因-基因交互回归（CARAT-GxG，**~700×**） | Genome Biol 2019（PMC6823959）、Cancer Inform 2014 |
| **④ 医学统计 / 流行病** | **Monte Carlo 积分 + GPU**：联合模型（纵向+生存）的随机效应积分（PyTorch）；大规模 bootstrap/置换 | Comput Stat Data Anal 2022（PMC11384271） |
| **⑤ 科学计算** | 分子动力学、蛋白折叠、气候/金融模拟、渲染（RT/光追）、视频编码（NVENC/AV1） | NVIDIA 官方产品页 |

**共性**：GPU 最值钱的地方 = **「 embarrassingly parallel 」的重复计算**——
**置换检验、bootstrap、蒙特卡洛、网格/超参搜索**（每个样本/每次模拟互不依赖）。
**不是**「让单次计算变快」，而是「**同时跑几千万次**」。

## 二、映射到我们：GPU 在 labguard 能干什么（4 类）

| # | 我们的任务 | 为什么适合 GPU | 现状 |
|---|---|---|---|
| **A** | **算法阈值校准**（模拟千万次 → 估假阳性率/分位） | 重复模拟，完全并行 | ✅ **已做 3 次**：TrendScore 阈值、CPS 分级、MAS 分界（见 `TREND_CALIBRATION.md` / `CPS_CALIBRATION.md` / `MAS_CALIBRATION.md`） |
| **B** | **bootstrap / 置换检验**（参考区间 CI、区间验证、组间比较） | 每次重抽样独立 | 🔲 可做（`nhanes_bootstrap17` 目前 CPU 跑 2000 次；GPU 可 100 万次） |
| **C** | **大样本筛查**（NHANES 26,673 × 17、6 份数据 43 万条） | 逐人独立算 MAS/危急 | ✅ 已用 GPU 算 MAS（`mas_calibrate_gpu.py`） |
| **D** | **组合枚举/网格**（如 42 条规则 × 不同阈值组合 → 找最优阈值配置） | 组合爆炸 → GPU 并行枚举 | 🔲 **最有潜力**（见下） |

## 三、还能做的「大炮」清单（按 ROI 排序）

| 优先级 | 做什么 | 用 GPU 的方式 | 预期产出 |
|---|---|---|---|
| **1** | **规则阈值网格搜索**：对 42 条规则的阈值（如血钾 6.0/6.5、钠 120/125…）在 NHANES 真实人群上枚举组合 → 找「命中率 ~ 0.1%、假阳性最小」的阈值 | GPU 并行枚举（每个组合的命中率一次算完） | 「**阈值最优配置**」建议（现在每条阈值是共识/速查表抄的，没人验证过在人群里的命中率） |
| **2** | **bootstrap 100 万次**（参考区间 CI 更窄、置信限） | GPU 重抽样 | 比 2000 次 CI 更稳 |
| **3** | **置换检验**（e.g. 男女/疾病组间某指标的分布差、bootstrap p 值） | GPU 置换 | 统计显著性（现在只有描述统计） |
| **4** | **敏感性网格**：CVi 0~20% × CVa 0~5% × Z → RCV 热图（已有 CPU 版 50×50×10 万 = 2.5 亿次） | GPU 可扩到 200×200×100 万 = 400 亿次 | 更高分辨率热图 |
| **5** | **MAS 的「异常项数 → 分数」理论分布**（多项式/组合） | 枚举 | 替代经验分位 |

## 四、不能/不该用 GPU 的（诚实）

- **单次判定**（`judge_item` / `assess_critical`）：微秒级，CPU 足够——**GPU 反而是「大炮打蚊子」**；
- **训练大模型**：我们没有「要训练的模型」（规则/统计算法是解析式的）；
- **CUDA 依赖**：`cupy` 要装 CUDA headers（我们这台 4090 `CUDA_PATH=/usr` 才通）——**增加部署门槛**，所以 GPU 脚本只作为「离线验证/校准」，**不进库**。

## 五、结论

> **4090 在 labguard 的正确定位 = 「离线校准器」**（跑模拟、枚举、重采样），**不是**线上运行时。
> 已经用它做了 3 次「阈值校准」；最有价值的下一步是 **① 规则阈值网格搜索**（用真实人群验证「共识阈值」的命中率）。

---

## 六、如何复现（含无 GPU 的 numpy 回退）

> 环境：Python 3.10+。**没有显卡 / 没有 CUDA 也能跑**——20 个 `scripts/*_gpu.py` 已改为
> 优先用 `cupy`（4090），没有 `cupy` 就自动回退到 `numpy`（代码见 `scripts/_gpu_compat.py`）。
> 脚本开头会打印 `backend: cupy` 或 `backend: numpy`。

```bash
# 1) 装依赖（有 GPU 想跑快就加 cupy-cuda12x；没有也能跑）
pip install numpy pandas scipy scikit-learn
pip install cupy-cuda12x          # 可选；本机 4090 需要 CUDA_PATH=/usr

# 2) 下载 NHANES 公开数据（CDC/NCHS，公共领域；data/ 已 gitignore）
python3 scripts/download_nhanes.py

# 3) 跑任意一个（默认输出到 docs/，复现时建议用 LABGUARD_OUT 指到临时文件，别覆盖已发布证据）
LABGUARD_OUT=/tmp/threshold_grid.json python3 scripts/threshold_grid_gpu.py
```

三个开关（都在 `scripts/_gpu_compat.py`）：

| 环境变量 | 作用 |
|---|---|
| `LABGUARD_FORCE_NUMPY=1` | 强制走 numpy 回退（用来做「cupy vs numpy」对比） |
| `LABGUARD_OUT=/tmp/x.json` | 输出路径（**不设就会写 `docs/`，会覆盖已发布证据**） |
| `LABGUARD_B=20000` | 重抽样/置换的 B（`bootstrap_gpu` / `permutation_gpu` / `interval_ci_gpu`，默认 100 万；CPU 上跑不动的先设小） |

**验证过的一致性**（2026-12-31，4090 上对比）：

| 脚本 | 类型 | GPU vs numpy 回退 |
|---|---|---|
| `threshold_grid_gpu` | 确定性计数 | **完全一致**（14 规则，最大命中率差 0.0000pp） |
| `cps_calibrate_gpu` | 含随机数（200k 次） | 8 行模拟值最大差 **0.0017**（采样误差量级），结论一致 |
| `age_interval_gpu` / `bootstrap_gpu` / `bpri_gpu` / `cooccur_permutation_gpu` / `cooccurrence_bayes_gpu` / `hd_vs_order_gpu` / `indirect_refiner_gpu` / `interval_ci_gpu` / `lms_continuous_gpu` / `lms_gpu` / `mas_auc_gpu` / `mas_theory_gpu` / `multi_critical_gpu` / `permutation_gpu` / `sample_size_gpu` / `sensitivity_gpu` / `trend_calibrate_gpu` | 全部 | 均能跑通（`backend: numpy`），**含随机数的脚本不逐位相同、只保证结论一致** |

> 诚实边界：`numpy.random` 与 `cupy.random` 的随机流不同，所以带随机数的脚本
> **不能保证逐位相同**；只有纯计数/排序的脚本是严格相等的。
