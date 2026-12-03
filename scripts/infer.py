import argparse
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor, as_completed
from collections import Counter
from functools import partial
from inspect import signature
import json
import os
from multiprocessing import get_context
from pathlib import Path
import statistics
import threading
import time

import cv2
from paddleocr import PaddleOCRVL

ROOT = Path(__file__).resolve().parents[1]
GPU = Path("/sys/bus/pci/devices") / os.environ.get("BENCH_PCI", "0000:03:00.0") / "mem_info_vram_used"
LOCAL = threading.local()
INIT = threading.Lock()


def read_request_options(path):
    options = json.loads(path.read_text())
    rendering = {
        "pretty": options.pop("prettify_markdown"),
        "show_formula_number": options.pop("show_formula_number"),
    }
    for name in ("return_markdown_images", "visualize"):
        if options.pop(name) is not False:
            raise ValueError(f"The benchmark requires {name}=false")
    use_doc_preprocessor = options.pop("use_doc_preprocessor")
    if use_doc_preprocessor != (options["use_doc_orientation_classify"] or options["use_doc_unwarping"]):
        raise ValueError("Document preprocessing options are inconsistent")
    accepted = set(signature(PaddleOCRVL.predict_iter).parameters) - {"self", "input", "kwargs"}
    if unknown := options.keys() - accepted - {"use_crop_margin"}:
        raise ValueError(f"Unrecognized inference options: {sorted(unknown)}")
    return options, rendering, use_doc_preprocessor


def make_pipeline():
    return PaddleOCRVL(
        pipeline_version="v1.8",
        device="cpu",
        layout_detection_model_dir=str(ROOT / "models/PP-DocLayoutV4_infer"),
        vl_rec_backend="vllm-server",
        vl_rec_server_url="http://127.0.0.1:18118/v1",
        vl_rec_api_model_name="PaddleOCR-VL-1.8-0.9B",
        vl_rec_max_concurrency=16,
        cpu_threads=4,
    )


def initialize_process(request=None):
    cv2.setNumThreads(1)
    LOCAL.pipeline = make_pipeline()
    LOCAL.request = request


def parse(pipeline, path, request=None):
    options = request[0] if request is not None else {}
    pages = list(pipeline.predict_iter(str(path), **options))
    if len(pages) != 1:
        raise ValueError(f"Expected a single result, received {len(pages)}")
    result = pages[0]
    if request is None:
        markdown = result.markdown["markdown_texts"]
    else:
        _, rendering, use_doc_preprocessor = request
        settings = result["model_settings"]
        if settings["use_doc_preprocessor"] != use_doc_preprocessor:
            raise ValueError("Prediction used different document preprocessing")
        for name in settings.keys() & options.keys():
            if settings[name] != options[name]:
                raise ValueError(f"Prediction used {name}={settings[name]!r}, expected {options[name]!r}")
        markdown = result._to_markdown(**rendering)["markdown_texts"]
    if not isinstance(markdown, str):
        raise TypeError("Expected Markdown text")
    return markdown, result


def one(row, predictions):
    start = time.perf_counter()
    record = {"page": row["page"], "started_monotonic": start}
    try:
        markdown, result = parse(LOCAL.pipeline, ROOT / row["image"], LOCAL.request)
        elapsed = time.perf_counter() - start
        labels = Counter(block.label for block in result["parsing_res_list"])
        empty_markdown = not markdown.strip()
        if predictions is None and empty_markdown:
            raise ValueError("Empty Markdown on a timed content page")
        record.update(seconds=elapsed, markdown_chars=len(markdown), empty_markdown=empty_markdown, blocks=dict(labels))
        if predictions is not None:
            path = predictions / row["markdown"]
            partial = path.with_suffix(".md.partial")
            partial.write_text(markdown)
            partial.replace(path)
    except Exception as error:
        record.update(seconds=time.perf_counter() - start, error=repr(error))
    return record


def run(rows, workers, rounds, output, speed, processes, request=None):
    output.mkdir(parents=True, exist_ok=True)
    predictions = None if speed else output / "markdown"
    if predictions:
        predictions.mkdir(exist_ok=True)
        # Keep predictions from a completed prior pass if this run was interrupted.
        rows = [row for row in rows if not (predictions / row["markdown"]).exists()]
    if not rows:
        return

    def initialize():
        with INIT:
            LOCAL.pipeline = make_pipeline()
            LOCAL.request = request
        parse(LOCAL.pipeline, ROOT / "manifests/warmup.png", request)
        return threading.get_ident()

    cv2.setNumThreads(1)
    barrier = threading.Barrier(workers, timeout=300)

    def warm_worker():
        try:
            initialize()
        except Exception:
            barrier.abort()
            raise
        barrier.wait()

    if processes:
        executor = ProcessPoolExecutor(
            max_workers=workers, mp_context=get_context("spawn"),
            initializer=initialize_process, initargs=(request,),
        )
    else:
        executor = ThreadPoolExecutor(max_workers=workers)
    with executor as pool:
        if not processes:
            warm_start = time.perf_counter()
            warm_futures = [pool.submit(warm_worker) for _ in range(workers)]
            for future in warm_futures:
                future.result()
            print(f"{workers} pipeline workers warmed in {time.perf_counter() - warm_start:.2f}s", flush=True)
        if speed:
            list_warm_start = time.perf_counter()
            warm_records = list(pool.map(partial(one, predictions=None), rows))
            print(f"Fixed-list warmup took {time.perf_counter() - list_warm_start:.3f}s", flush=True)
            (output / "warmup.jsonl").write_text(
                "".join(json.dumps(row, ensure_ascii=False) + "\n" for row in warm_records)
            )
            # Keep a single append-free result for each timed round.
            gpu_raw = (output / "gpu-vram.jsonl").open("w")
        summaries = []
        try:
            for index in range(1, rounds + 1):
                samples = []
                stop = threading.Event()

                def sample_gpu():
                    while not stop.is_set():
                        samples.append((time.perf_counter(), int(GPU.read_text())))
                        stop.wait(0.1)

                sampler = threading.Thread(target=sample_gpu)
                sampler.start()
                begin = time.perf_counter()
                records = []
                write_seconds = None
                path = output / (f"round-{index}.jsonl" if speed else "pages.jsonl")
                try:
                    if speed:
                        records = list(pool.map(partial(one, predictions=predictions), rows))
                        elapsed = time.perf_counter() - begin
                        write_start = time.perf_counter()
                        path.write_text("".join(json.dumps(row, ensure_ascii=False) + "\n" for row in records))
                        write_seconds = time.perf_counter() - write_start
                    else:
                        futures = [pool.submit(one, row, predictions) for row in rows]
                        with path.open("a", buffering=1) as log:
                            for future in as_completed(futures):
                                row = future.result()
                                records.append(row)
                                log.write(json.dumps(row, ensure_ascii=False) + "\n")
                                if len(records) % 50 == 0:
                                    print(f"{len(records)}/{len(rows)} pages", flush=True)
                        elapsed = time.perf_counter() - begin
                finally:
                    stop.set()
                    sampler.join()
                times = sorted(row["seconds"] for row in records if "error" not in row)
                failed = [row for row in records if "error" in row]
                failure_path = output / (f"round-{index}-failures.json" if speed else "failures.json")
                failure_path.write_text(json.dumps(failed, ensure_ascii=False, indent=2) + "\n")
                summary = {
                    "round": index, "concurrency": workers, "seconds": elapsed,
                    "effective_pages": len(times), "failed_pages": len(failed),
                    "pages_per_second": len(times) / elapsed,
                    "p50_seconds": statistics.median(times) if times else None,
                    "p95_seconds": statistics.quantiles(times, n=100, method="inclusive")[94] if len(times) > 1 else (times[0] if times else None),
                    "peak_vram_bytes": max(value for _, value in samples),
                }
                if write_seconds is not None:
                    summary["page_log_write_seconds"] = write_seconds
                summaries.append(summary)
                print(json.dumps(summary), flush=True)
                if speed:
                    for sample_time, value in samples:
                        gpu_raw.write(json.dumps({"round": index, "monotonic": sample_time, "bytes": value}) + "\n")
        finally:
            if speed:
                gpu_raw.close()
    summary_path = output / "summary.json"
    if not speed and summary_path.is_file():
        summaries = json.loads(summary_path.read_text()) + summaries
    summary_path.write_text(json.dumps(summaries, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("manifest", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--workers", type=int, required=True)
    parser.add_argument("--speed", action="store_true")
    parser.add_argument("--rounds", type=int, default=1)
    parser.add_argument("--dump-config", type=Path)
    parser.add_argument("--processes", action="store_true", help="Run accuracy clients in independent processes")
    parser.add_argument("--request-options", type=Path)
    args = parser.parse_args()
    if args.speed and args.processes:
        parser.error("Speed uses persistent pre-warmed clients")
    request = read_request_options(args.request_options) if args.request_options else None
    if request is not None and "use_crop_margin" in request[0]:
        from paddlex.inference.pipelines.paddleocr_vl.pipeline import _PaddleOCRVLPipeline

        if "use_crop_margin" not in signature(_PaddleOCRVLPipeline.predict).parameters:
            parser.error("Apply the PaddleX formula crop margin patch with env/bootstrap.sh")
    if args.dump_config:
        pipeline = make_pipeline()
        pipeline.export_paddlex_config_to_yaml(str(args.dump_config))
    run(json.loads(args.manifest.read_text()), args.workers, args.rounds, args.output, args.speed, args.processes, request)


if __name__ == "__main__":
    main()
