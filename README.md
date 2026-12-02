# PaddleOCR-VL-1.8 on Radeon AI PRO R9700

English · [简体中文](README.zh-CN.md)

Measured on a single Radeon AI PRO R9700 on December 2, 2026. PP-DocLayoutV4 runs as an FP32 static graph on the CPU for page layout and reading order. PaddleOCR-VL-1.8-0.9B parses cropped regions on the GPU through vLLM in BF16. The CPU assembles the final Markdown. [VL-1.8 integration guide](https://paddle-model-ecology.bj.bcebos.com/tmp/2026-12-02/7d43bf2a/VL-1.8.md)

## Accuracy

**Official 1.8 scores are pending.** As of December 2, 2026, we found no public PaddlePaddle results for PaddleOCR-VL-1.8 on either benchmark. The 1.8 scores below come from this repository's R9700 run. Published reference scores are for 1.6. [PaddleOCR Releases](https://github.com/PaddlePaddle/PaddleOCR/releases) · [OmniDocBench leaderboard](https://github.com/opendatalab/OmniDocBench) · [MDPBench leaderboard](https://github.com/Yuliang-Liu/MultimodalOCR/blob/main/MDPBench/README.md#main-results)

| Dataset | Pages tested | R9700 measured Overall ↑ | Official 1.8 Overall | Inference failures |
|---|---:|---:|---:|---:|
| OmniDocBench v1.6_full | 1,651 | **97.01** | Pending | 0 |
| MDPBench public | 2,720 | **89.0** | Pending | 0 |

| OmniDocBench v1.6_full | Text Edit ↓ | Formula CDM ↑ | Table TEDS ↑ | Reading Order Edit ↓ |
|---|---:|---:|---:|---:|
| PaddleOCR-VL-1.8 · R9700 | 0.0349 | 97.9359 | 96.5785 | 0.1169 |
| PaddleOCR-VL-1.6 · OmniDocBench leaderboard | 0.0326 | 97.5304 | 94.7619 | 0.1278 |

**How to read the metrics** · Lower is better for **Text Edit ↓** and **Reading Order Edit ↓**, which measure edit distance. Higher is better for **Formula CDM ↑**, which measures formula character matching, and **Table TEDS ↑**, which measures similarity in table structure and content. [OmniDocBench metric definitions](https://github.com/opendatalab/OmniDocBench/tree/3b9b0bb6c778fff2a28c9123e2616443f1888296#evaluation)

| MDPBench public | Digital ↑ | Photographed ↑ | Latin ↑ | Non-Latin ↑ |
|---|---:|---:|---:|---:|
| PaddleOCR-VL-1.8 · R9700 | 92.2 | 88.0 | 89.1 | 88.9 |
| PaddleOCR-VL-1.6 · MDPBench leaderboard | 87.1 | 76.3 | 81.4 | 76.1 |

OmniDocBench matched all 1,651 pages, including three pages for which the pipeline returned empty Markdown. MDPBench produced predictions for all 2,720 pages. Its reference aggregation covered 2,706 original page IDs. Of the remaining 14 pages, 12 had no entries that contributed to Overall, and two had normalized text score keys that differed from their original page IDs. See the evaluation denominators and language results in the following files. [OmniDocBench score summary](results/omni-accuracy.json) · [MDPBench aggregate results](results/mdp-aggregate.txt) · [MDPBench page coverage](results/mdp-score-coverage.json)

### Published reference scores

| Source | Model version | Dataset | Overall ↑ |
|---|---|---|---:|
| PaddleOCR release notes | PaddleOCR-VL-1.6 | OmniDocBench v1.6 | 96.33 |
| OmniDocBench leaderboard | PaddleOCR-VL-1.6 | OmniDocBench v1.6_full | 96.34 |
| MDPBench leaderboard | PaddleOCR-VL-1.6 | MDPBench public | 78.9 |

Published reference scores are available from these sources. [PaddleOCR v3.6.0 release notes](https://github.com/PaddlePaddle/PaddleOCR/releases/tag/v3.6.0) · [OmniDocBench leaderboard](https://github.com/opendatalab/OmniDocBench) · [MDPBench leaderboard](https://github.com/Yuliang-Liu/MultimodalOCR/blob/5770b5c93855027207b3d6511f11d108853a18c3/MDPBench/README.md)

## Single-GPU end-to-end speed

| Dataset | Page concurrency | Pages/s ↑ | P50 s/page ↓ | P95 s/page ↓ | Successful/submitted pages | Peak VRAM |
|---|---:|---:|---:|---:|---:|---:|
| OmniDocBench | 1 | **0.178** | 5.205 | 11.954 | 48/48 | 15.535 GiB |
| OmniDocBench | 4 | **0.275** | 11.745 | 30.980 | 48/48 | 15.535 GiB |
| MDPBench | 1 | **0.115** | 5.312 | 25.396 | 48/48 | 15.535 GiB |
| MDPBench | 4 | **0.214** | 12.607 | 43.319 | 48/48 | 15.535 GiB |

Each dataset uses a fixed set of 16 pages covering simple text, complex tables, formulas, and high-resolution inputs. Each concurrency setting uses one warm-up pass on the same list, followed by three timed rounds. Timing starts at local image submission and ends when the final Markdown returns. It covers layout detection, cropping, VLM inference, and Markdown assembly. Model loading, downloads, scoring, and disk writes are timed separately. The table shows the median across the three rounds for each metric. P95 uses linear interpolation within each round, and VRAM is sampled every 100 ms on the physical device. [Fixed page lists](manifests/) · [Raw round and page timings](results/)

The run used physical GPU 0 at PCI `0000:03:00.0`. The host AMDGPU driver shipped with Linux `7.0.0-43-generic`, and the host used ROCm `7.2.0`. The inference image used ROCm `7.2.3`, PyTorch `2.10.0+git8514f05`, and vLLM `0.23.0`. Inference used TP=1, a 16,384-token context limit, and a GPU memory utilization setting of 0.50. Prefix caching and the multimodal processor cache were disabled. Each CPU pipeline instance used four threads and a maximum of 16 concurrent crop-recognition requests. Page orientation classification, dewarping, layout deformation, chart recognition, and seal recognition were disabled by default. [Inference entry point](scripts/infer.py) · [vLLM launch arguments](env/serve.sh)

## Reproduce the benchmark

### 1. Set up the workspace and Docker

Use an x86-64 Linux host with an AMDGPU driver, the ROCm tools `rocminfo` and `rocm-smi`, Docker Engine with Buildx, Bubblewrap, Python 3.12 with venv support, Git, curl, libGL, and libgomp. Clone the repository onto the disk you want to use for this run and reserve enough room for both images, model weights, scoring dependencies, and datasets.

```bash
git clone https://github.com/zihaomu/PPOCR-VL-1.8-rocm.git
cd PPOCR-VL-1.8-rocm
workspace=$(realpath .)
df -hT "$workspace"
mkdir -p "$workspace/cache/docker"
```

Use a dedicated Docker daemon so that images, container layers, and logs are stored inside the checkout. If you need a dedicated daemon, run the following commands in a separate terminal and leave it open. An existing Docker daemon can keep using its own socket.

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

Set the socket in each terminal that will run the remaining commands. The scripts check the Docker data root and image storage mode.

```bash
export DOCKER_HOST="unix://$(realpath .)/cache/docker/bench.sock"
docker info --format '{{.DockerRootDir}}'
env/bootstrap.sh
{ time env/fetch-data.sh all; } > logs/download.log 2>&1
sha256sum -c manifests/inputs.sha256
```

`bootstrap.sh` checks out the pinned revisions, downloads and verifies the weights, prepares the CPU Python environment, pulls the digest-pinned vLLM image, and builds the CPU scoring image. The scoring image installs ImageMagick 7, Ghostscript, XeLaTeX, Node.js, Source Han Sans SC, and LaTeXML. MDPBench uses scikit-image 0.20.0 for formula matching. The measured run used exported environments from the same base images under Bubblewrap. The repository's sample inference and scoring commands were rerun in that existing environment. [Scoring image build file](env/scorer.Dockerfile) · [Weight and annotation checksums](manifests/inputs.sha256) · [Layout weights](https://paddle-model-ecology.bj.bcebos.com/paddlex/official_inference_model/paddle3.0.0/PP-DocLayoutV4_infer.tar) · [Recognition weights](https://paddle-model-ecology.bj.bcebos.com/paddlex/official_inference_model/paddle3.0.0/PaddleOCR-VL-1.8_infer.tar)

| Dependency | Pinned revision |
|---|---|
| PaddleX | [`d45362897373712a0beb7e2b764ee73d9c3863cc`](https://github.com/scyyh11/PaddleX/commit/d45362897373712a0beb7e2b764ee73d9c3863cc) |
| PaddleOCR | [`6d014128fa9f5bfd446e2e1e06b770eb257da1b0`](https://github.com/scyyh11/PaddleOCR/commit/6d014128fa9f5bfd446e2e1e06b770eb257da1b0) |
| OmniDocBench | [Dataset `aa1ee96`](https://huggingface.co/datasets/opendatalab/OmniDocBench/tree/aa1ee96d106dbe53d0ae59474d75c6e6d9b53fec) · [Evaluator `3b9b0bb`](https://github.com/opendatalab/OmniDocBench/tree/3b9b0bb6c778fff2a28c9123e2616443f1888296) |
| MDPBench | [Dataset `252df13`](https://huggingface.co/datasets/Delores-Lin/MDPBench/tree/252df132fe1b418dbd5830515ef4b5a06fa7164f) · [Evaluator `5770b5c`](https://github.com/Yuliang-Liu/MultimodalOCR/tree/5770b5c93855027207b3d6511f11d108853a18c3/MDPBench) |

### 2. Start the single-GPU service

Use `rocminfo` to find the `GPU-…` UUID for the target PCI address. The decimal ROCr `BDFID` encodes the PCI bus, device, and function. For example, `0000:03:00.0` corresponds to `768`. The launch script checks the number of GPUs visible to Torch and the selected PCI address.

```bash
rocminfo | grep -E 'Agent |Uuid:|BDFID:'
export BENCH_PCI=0000:03:00.0
read -r -p 'ROCr GPU UUID: ' BENCH_GPU_UUID
export BENCH_GPU_UUID
env/serve.sh 2>&1 | tee logs/vllm.log
```

### 3. Check sample pages and score the full datasets

Keep the service running. Open the same checkout in another terminal and point `DOCKER_HOST` to the same socket. If you selected a different PCI address, also set `BENCH_PCI` in this terminal.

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

The sample check opens formula PNGs for both ground truth and predictions and verifies character bounding boxes and positive CDM scores. Full inference saves per-page Markdown, errors, and coverage. Resumed runs skip predictions already on disk. The official OmniDocBench evaluator writes its summary to `artifacts/omni/full/result/markdown_quick_match_run_summary.json`. The MDPBench reference aggregator writes to `artifacts/mdp/full/aggregate.txt`, with coverage details in `artifacts/mdp/full/score-coverage.json`. [OmniDocBench sample CDM check](results/omni-cdm-smoke.json) · [MDPBench sample CDM check](results/mdp-cdm-smoke.json)

### 4. Run the speed tests

Run the speed tests after accuracy inference and scoring have finished. The script records the selected GPU's idle state and vLLM's request counts before timing the committed page lists.

```bash
for dataset in omni mdp; do
  env/speed.sh "$dataset" > "logs/$dataset-speed.log" 2>&1
done
```

Each group writes `summary.json`, `round-*.jsonl`, per-round failure records, and `gpu-vram.jsonl` under `artifacts/<dataset>/speed-c<concurrency>/`. Use `Ctrl-C` to stop the foreground vLLM service or run `docker stop ppocr-vl18-bench` in another terminal using the same Docker socket.
