# PaddleOCR-VL-1.8 on Radeon AI PRO R9700

[English](README.md) · 简体中文

单张 R9700 实测。PP-DocLayoutV4 在 CPU 上以 FP32 静态图完成版面检测和阅读顺序，PaddleOCR-VL-1.8-0.9B 在 GPU 上以 vLLM BF16 识别裁出的区域，CPU 组装最终 Markdown。测试日期为 2026-12-02。 [VL-1.8 接入文档](https://paddle-model-ecology.bj.bcebos.com/tmp/2026-12-02/7d43bf2a/VL-1.8.md)

## 精度

**官方 1.8 成绩待确认。** 截至 2026 年 12 月 2 日，尚未查到飞桨公开的 PaddleOCR-VL-1.8 在这两套基准上的成绩。下表的 1.8 分数来自本仓库的 R9700 实测，公开对照值来自 1.6。 [PaddleOCR 发布记录](https://github.com/PaddlePaddle/PaddleOCR/releases) · [OmniDocBench 榜单](https://github.com/opendatalab/OmniDocBench) · [MDPBench 榜单](https://github.com/Yuliang-Liu/MultimodalOCR/blob/main/MDPBench/README.md#main-results)

| 数据集 | 实测页数 | R9700 实测 Overall ↑ | 官方 1.8 Overall | 推理失败 |
|---|---:|---:|---:|---:|
| OmniDocBench v1.6_full | 1,651 | **97.01** | 待确认 | 0 |
| MDPBench public | 2,720 | **89.0** | 待确认 | 0 |

| OmniDocBench v1.6_full | Text Edit ↓ | Formula CDM ↑ | Table TEDS ↑ | Reading Order Edit ↓ |
|---|---:|---:|---:|---:|
| PaddleOCR-VL-1.8 · R9700 | 0.0349 | 97.9359 | 96.5785 | 0.1169 |
| PaddleOCR-VL-1.6 · OmniDocBench 榜单 | 0.0326 | 97.5304 | 94.7619 | 0.1278 |

**指标方向** · **Text Edit ↓** 与 **Reading Order Edit ↓** 是编辑距离，越低越好。**Formula CDM ↑** 衡量公式字符匹配程度，**Table TEDS ↑** 衡量表格结构和内容的相似度，两项均越高越好。 [OmniDocBench 指标定义](https://github.com/opendatalab/OmniDocBench/tree/3b9b0bb6c778fff2a28c9123e2616443f1888296#evaluation)

| MDPBench public | Digital ↑ | Photographed ↑ | Latin ↑ | Non-Latin ↑ |
|---|---:|---:|---:|---:|
| PaddleOCR-VL-1.8 · R9700 | 92.2 | 88.0 | 89.1 | 88.9 |
| PaddleOCR-VL-1.6 · MDPBench 榜单 | 87.1 | 76.3 | 81.4 | 76.1 |

OmniDocBench 的评分匹配覆盖全部 1,651 页，含 3 页产线正常返回的空 Markdown。MDPBench 的 2,720 页均有预测，参考聚合覆盖 2,706 个实际页 ID。其余 14 页中，12 页没有进入 Overall 的评测条目，2 页的文本分数键在参考代码归一化后与原页 ID 不一致。详细分母和语言分组见 [OmniDocBench 评分摘要](results/omni-accuracy.json) · [MDPBench 聚合输出](results/mdp-aggregate.txt) · [MDPBench 页覆盖率](results/mdp-score-coverage.json)。

### 已公开的官方成绩

| 来源 | 模型版本 | 数据集 | Overall ↑ |
|---|---|---|---:|
| PaddleOCR 发布说明 | PaddleOCR-VL-1.6 | OmniDocBench v1.6 | 96.33 |
| OmniDocBench 榜单 | PaddleOCR-VL-1.6 | OmniDocBench v1.6_full | 96.34 |
| MDPBench 榜单 | PaddleOCR-VL-1.6 | MDPBench public | 78.9 |

公开分数来自以下来源。 [PaddleOCR v3.6.0 发布说明](https://github.com/PaddlePaddle/PaddleOCR/releases/tag/v3.6.0) · [OmniDocBench 榜单](https://github.com/opendatalab/OmniDocBench) · [MDPBench 榜单](https://github.com/Yuliang-Liu/MultimodalOCR/blob/5770b5c93855027207b3d6511f11d108853a18c3/MDPBench/README.md)

## 单卡端到端速度

| 数据集 | 页面并发 | 页/秒 ↑ | P50 秒/页 ↓ | P95 秒/页 ↓ | 成功/提交页次 | 峰值显存 |
|---|---:|---:|---:|---:|---:|---:|
| OmniDocBench | 1 | **0.178** | 5.205 | 11.954 | 48/48 | 15.535 GiB |
| OmniDocBench | 4 | **0.275** | 11.745 | 30.980 | 48/48 | 15.535 GiB |
| MDPBench | 1 | **0.115** | 5.312 | 25.396 | 48/48 | 15.535 GiB |
| MDPBench | 4 | **0.214** | 12.607 | 43.319 | 48/48 | 15.535 GiB |

每套固定 16 页，覆盖简单文本、复杂表格、公式和高分辨率。每组并发在相同清单上预热一次，再测三轮。计时从提交本地图片到最终 Markdown 返回，包含版面检测、裁图、VLM 识别和组装。模型加载、下载、评分及写盘独立计时。表中为每项指标的三轮中位数，P95 用轮内线性插值，显存按物理设备每 100 ms 采样。 [固定页面清单](manifests/) · [每轮和逐页原始数据](results/)

实测设备为物理 GPU 0，PCI `0000:03:00.0`。主机 AMDGPU 驱动随 Linux `7.0.0-43-generic` 提供，主机 ROCm `7.2.0`，容器内 ROCm `7.2.3`、PyTorch `2.10.0+git8514f05`、vLLM `0.23.0`。推理设定为 TP=1、上下文上限 16,384、显存比例 0.50，前缀和多模态预处理缓存关闭。每个 CPU 产线配置 4 线程，裁图识别的区域请求并发上限为 16。默认关闭文档方向分类、展开、形变矫正、图表和印章识别。 [推理入口](scripts/infer.py) · [vLLM 参数](env/serve.sh)

## 从头复现

### 1. 准备工作区与 Docker

在具备 AMDGPU 驱动、ROCm 工具（`rocminfo`、`rocm-smi`）、Docker Engine 和 Buildx、Bubblewrap、Python 3.12（含 venv）、Git、curl、libGL 和 libgomp 的 x86-64 Linux 主机上运行。把仓库克隆在准备使用的数据盘。预留空间给两套镜像、模型、评分依赖和数据集。

```bash
git clone https://github.com/zihaomu/PPOCR-VL-1.8-rocm.git
cd PPOCR-VL-1.8-rocm
workspace=$(realpath .)
df -hT "$workspace"
mkdir -p "$workspace/cache/docker"
```

为该工作区使用独立的 Docker daemon，镜像、容器层和日志都放在仓库下面。以下命令用于尚未配置专用 daemon 的主机，在一个单独终端保持运行。现有主机仍可保留自己的 Docker socket 和 daemon。

```bash
workspace=$(realpath .)
test -f "$workspace/cache/docker/daemon.json" || printf '{}\n' > "$workspace/cache/docker/daemon.json"
sudo dockerd --config-file "$workspace/cache/docker/daemon.json" \
  --host "unix://$workspace/cache/docker/bench.sock" \
  --group "$(id -gn)" \
  --data-root "$workspace/cache/docker/data" \
  --exec-root "$workspace/cache/docker/exec" \
  --pidfile "$workspace/cache/docker/bench.pid" \
  --bridge=none --iptables=false --ip6tables=false --ip-masq=false \
  --feature containerd-snapshotter=false
```

在执行后续命令的每个终端中设置 socket。脚本会检查数据根目录和镜像存储方式。

```bash
export DOCKER_HOST="unix://$(realpath .)/cache/docker/bench.sock"
docker info --format '{{.DockerRootDir}}'
env/bootstrap.sh
{ time env/fetch-data.sh all; } > logs/download.log 2>&1
sha256sum -c manifests/inputs.sha256
```

`bootstrap.sh` 拉取指定提交、下载并验证权重、准备 CPU Python 环境、拉取锁定摘要的 vLLM 镜像并构建 CPU 评分镜像。评分镜像安装 ImageMagick 7、Ghostscript、XeLaTeX、Node.js、Source Han Sans SC 和 LaTeXML。MDPBench 的公式匹配使用 scikit-image 0.20.0。实测在 Bubblewrap 下运行相同镜像导出的环境，并用现有环境复跑了仓库的样页推理和评分入口。 [构建文件](env/scorer.Dockerfile) · [模型及标注校验值](manifests/inputs.sha256) · [原始版面权重](https://paddle-model-ecology.bj.bcebos.com/paddlex/official_inference_model/paddle3.0.0/PP-DocLayoutV4_infer.tar) · [原始识别权重](https://paddle-model-ecology.bj.bcebos.com/paddlex/official_inference_model/paddle3.0.0/PaddleOCR-VL-1.8_infer.tar)

| 依赖 | 锁定版本 |
|---|---|
| PaddleX | [`d45362897373712a0beb7e2b764ee73d9c3863cc`](https://github.com/scyyh11/PaddleX/commit/d45362897373712a0beb7e2b764ee73d9c3863cc) |
| PaddleOCR | [`6d014128fa9f5bfd446e2e1e06b770eb257da1b0`](https://github.com/scyyh11/PaddleOCR/commit/6d014128fa9f5bfd446e2e1e06b770eb257da1b0) |
| OmniDocBench | [数据 `aa1ee96`](https://huggingface.co/datasets/opendatalab/OmniDocBench/tree/aa1ee96d106dbe53d0ae59474d75c6e6d9b53fec) · [评分器 `3b9b0bb`](https://github.com/opendatalab/OmniDocBench/tree/3b9b0bb6c778fff2a28c9123e2616443f1888296) |
| MDPBench | [数据 `252df13`](https://huggingface.co/datasets/Delores-Lin/MDPBench/tree/252df132fe1b418dbd5830515ef4b5a06fa7164f) · [评分器 `5770b5c`](https://github.com/Yuliang-Liu/MultimodalOCR/tree/5770b5c93855027207b3d6511f11d108853a18c3/MDPBench) |

### 2. 启动单卡服务

用 `rocminfo` 找到与目标 PCI 地址对应的 `GPU-…` UUID。ROCr 的十进制 `BDFID` 对应 PCI 的总线、设备和功能位，例如 `0000:03:00.0` 对应 `768`。启动脚本会核对 Torch 可见设备数和 PCI 地址。

```bash
rocminfo | grep -E 'Agent |Uuid:|BDFID:'
export BENCH_PCI=0000:03:00.0
read -r -p 'ROCr GPU UUID: ' BENCH_GPU_UUID
export BENCH_GPU_UUID
env/serve.sh 2>&1 | tee logs/vllm.log
```

### 3. 样页验证与全量评分

保持服务运行，在另一个终端进入同一仓库并设置同一个 `DOCKER_HOST`。如选择了不同的 PCI 地址，在该终端也设置 `BENCH_PCI`。

```bash
set -e
curl -fsS http://127.0.0.1:18118/health
for dataset in omni mdp; do
  env/pipeline.sh scripts/manifests.py "$dataset" --selection smoke
  env/pipeline.sh scripts/manifests.py "$dataset" --selection full
  env/accuracy.sh "$dataset" smoke 2 > "logs/$dataset-smoke-infer.log" 2>&1
  env/score.sh "$dataset" smoke > "logs/$dataset-smoke-score.log" 2>&1
  env/pipeline.sh scripts/check_cdm.py "$dataset"
done
for dataset in omni mdp; do
  env/accuracy.sh "$dataset" full 12 > "logs/$dataset-full-infer.log" 2>&1
  { time env/score.sh "$dataset" full; } > "logs/$dataset-full-score.log" 2>&1
done
```

样页校验会读取 GT 和预测的公式渲染 PNG，检查字符框和正 CDM 分值。全量推理保存逐页 Markdown、错误和覆盖清单，续跑时跳过已经生成的文件。OmniDocBench 官方结果在 `artifacts/omni/full/result/markdown_quick_match_run_summary.json`。MDPBench 参考聚合输出在 `artifacts/mdp/full/aggregate.txt`，评分覆盖详情在 `artifacts/mdp/full/score-coverage.json`。 [本次样页 CDM 校验](results/omni-cdm-smoke.json) · [MDPBench 样页 CDM 校验](results/mdp-cdm-smoke.json)

### 4. 复跑速度

在精度推理和评分结束后运行。脚本会记录目标 GPU 的空载状态和 vLLM 请求数，再按仓库内的固定清单计时。

```bash
for dataset in omni mdp; do
  env/speed.sh "$dataset" > "logs/$dataset-speed.log" 2>&1
done
```

每组的 `summary.json`、`round-*.jsonl`、每轮失败记录和 `gpu-vram.jsonl` 位于 `artifacts/<dataset>/speed-c<concurrency>/`。可用 `Ctrl-C` 停止前台 vLLM 服务，也可在另一个使用同一 Docker socket 的终端运行 `docker stop ppocr-vl18-bench`。
