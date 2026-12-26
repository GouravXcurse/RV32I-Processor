#!/usr/bin/env python3
"""
Generate real engineering plots from actual Icarus Verilog VCD waveforms,
simulation logs, and Yosys synthesis statistics (no fabricated data).
"""

from __future__ import annotations

import re
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parent.parent
SIM_DIR = ROOT / "simulation"
RES_DIR = ROOT / "results"
OUT_DIR = RES_DIR / "plots"


def parse_vcd_signals(vcd_path: Path, targets: list[str], max_time: int = 450000) -> dict[str, list[tuple[int, str]]]:
    """Minimal VCD parser for top-level / testbench scalar and bus signals."""
    id_to_names: dict[str, list[str]] = {}
    values: dict[str, list[tuple[int, str]]] = {t: [] for t in targets}
    in_defs = True
    cur_time = 0

    with vcd_path.open("r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            s = line.strip()
            if not s:
                continue
            if in_defs:
                if s.startswith("$var "):
                    parts = s.split()
                    if len(parts) >= 5:
                        vid = parts[3]
                        vname = parts[4]
                        if vname in targets:
                            id_to_names.setdefault(vid, []).append(vname)
                elif s.startswith("$enddefinitions"):
                    in_defs = False
            else:
                if s.startswith("#"):
                    cur_time = int(s[1:])
                    if cur_time > max_time:
                        break
                elif s[0] in ("0", "1", "x", "z", "X", "Z"):
                    val, vid = s[0], s[1:]
                    for name in id_to_names.get(vid, ()):
                        values[name].append((cur_time, val))
                elif s[0] in ("b", "B"):
                    parts = s.split()
                    if len(parts) == 2:
                        val, vid = parts[0][1:], parts[1]
                        for name in id_to_names.get(vid, ()):
                            values[name].append((cur_time, val))
    return values


def plot_hazard_waveform() -> bool:
    vcd_path = SIM_DIR / "pipe_hazard_test.vcd"
    if not vcd_path.exists():
        return False

    targets = ["clk", "rst", "dbg_stall", "dbg_flush", "dbg_if_pc", "dbg_wb_pc", "dbg_forward_a", "dbg_forward_b"]
    max_t = 420000  # 420 ns (42 cycles at 100 MHz, timescale 1ns/1ps)
    data = parse_vcd_signals(vcd_path, targets, max_time=max_t)
    if not data["clk"]:
        return False

    fig, axes = plt.subplots(6, 1, figsize=(13, 7.5), sharex=True)
    fig.patch.set_facecolor("#0f172a")
    fig.suptitle("RV32I 5-Stage Pipeline — Real Icarus Verilog Waveform (hazard_test.vcd)",
                 color="#f8fafc", fontsize=13, fontweight="bold", y=0.98)

    digital_sigs = [
        ("clk", "CLK", "#38bdf8"),
        ("rst", "RST", "#f87171"),
        ("dbg_stall", "STALL", "#facc15"),
        ("dbg_flush", "FLUSH", "#fb7185"),
    ]

    for ax, (key, label, color) in zip(axes[:4], digital_sigs):
        ax.set_facecolor("#1e293b")
        pts = data[key]
        if pts:
            ts = [p[0] / 1000.0 for p in pts]
            ys = [1 if p[1] == "1" else 0 for p in pts]
            ts.append(max_t / 1000.0)
            ys.append(ys[-1])
            ax.step(ts, ys, where="post", color=color, linewidth=1.6)
        ax.set_ylim(-0.25, 1.35)
        ax.set_yticks([0, 1])
        ax.set_ylabel(label, color="#e2e8f0", fontweight="bold", rotation=0, labelpad=40, va="center")
        ax.tick_params(colors="#94a3b8", labelsize=8)
        ax.grid(axis="x", color="#334155", linestyle="--", linewidth=0.5)

    bus_sigs = [
        ("dbg_forward_a", "FWD_A", "#4ade80"),
        ("dbg_if_pc", "IF_PC (hex)", "#a78bfa"),
    ]
    for ax, (key, label, color) in zip(axes[4:], bus_sigs):
        ax.set_facecolor("#1e293b")
        pts = data[key]
        if pts:
            ts = [p[0] / 1000.0 for p in pts]
            vals = []
            for _, v in pts:
                try:
                    vals.append(int(v, 2))
                except ValueError:
                    vals.append(0)
            ts.append(max_t / 1000.0)
            vals.append(vals[-1])
            if key == "dbg_forward_a":
                ax.step(ts, vals, where="post", color=color, linewidth=1.8)
                ax.set_yticks([0, 1, 2])
                ax.set_yticklabels(["NONE", "MEM/WB", "EX/MEM"])
                ax.set_ylim(-0.3, 2.5)
            else:
                ax.step(ts, vals, where="post", color=color, linewidth=1.8)
                ax.yaxis.set_major_formatter(plt.FuncFormatter(lambda x, _: f"0x{int(x):02x}"))
        ax.set_ylabel(label, color="#e2e8f0", fontweight="bold", rotation=0, labelpad=45, va="center")
        ax.tick_params(colors="#94a3b8", labelsize=8)
        ax.grid(axis="x", color="#334155", linestyle="--", linewidth=0.5)

    axes[-1].set_xlabel("Simulation Time (ns)", color="#e2e8f0", fontsize=10)
    axes[-1].set_xlim(0, max_t / 1000.0)
    plt.tight_layout(rect=[0, 0, 1, 0.95])
    fig.savefig(OUT_DIR / "hazard_waveform.png", dpi=150, facecolor=fig.get_facecolor())
    plt.close(fig)
    return True


def read_text_auto(path: Path) -> str:
    raw = path.read_bytes()
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        return raw.decode("utf-16", errors="ignore")
    return raw.decode("utf-8", errors="ignore")


def plot_pipeline_stats() -> bool:
    programs = ["isa_test", "hazard_test", "fibonacci", "array_sum", "bubble_sort", "calculator"]
    stalls, flushes, fwds = [], [], []
    found = 0
    for p in programs:
        log = RES_DIR / f"pipe_{p}.log"
        if not log.exists():
            stalls.append(0)
            flushes.append(0)
            fwds.append(0)
            continue
        txt = read_text_auto(log)
        m = re.search(r"stalls=(\d+),\s*flushes=(\d+),\s*forwarding_events=(\d+)", txt)
        if m:
            found += 1
            stalls.append(int(m.group(1)))
            flushes.append(int(m.group(2)))
            fwds.append(int(m.group(3)))
        else:
            stalls.append(0)
            flushes.append(0)
            fwds.append(0)
    if found == 0:
        return False

    x = list(range(len(programs)))
    w = 0.25
    fig, ax = plt.subplots(figsize=(11, 5.2))
    fig.patch.set_facecolor("#0f172a")
    ax.set_facecolor("#1e293b")
    b1 = ax.bar([i - w for i in x], stalls, width=w, label="Load-Use Stalls", color="#facc15")
    b2 = ax.bar(x, flushes, width=w, label="Branch/Jump Flushes", color="#fb7185")
    b3 = ax.bar([i + w for i in x], fwds, width=w, label="Forwarding Events", color="#4ade80")
    for bars in (b1, b2, b3):
        for bar in bars:
            h = bar.get_height()
            ax.annotate(f"{int(h)}", xy=(bar.get_x() + bar.get_width() / 2, h),
                        xytext=(0, 3), textcoords="offset points", ha="center", va="bottom",
                        color="#e2e8f0", fontsize=8)
    ax.set_xticks(x)
    ax.set_xticklabels(programs, color="#e2e8f0")
    ax.tick_params(colors="#94a3b8")
    ax.set_ylabel("Event Count", color="#e2e8f0")
    ax.set_title("5-Stage Pipeline Hazard & Forwarding Events (Real Icarus Verilog Logs)",
                 color="#f8fafc", fontsize=12, fontweight="bold")
    ax.legend(facecolor="#0f172a", edgecolor="#334155", labelcolor="#e2e8f0")
    ax.grid(axis="y", color="#334155", linestyle="--", linewidth=0.5)
    plt.tight_layout()
    fig.savefig(OUT_DIR / "pipeline_stats.png", dpi=150, facecolor=fig.get_facecolor())
    plt.close(fig)
    return True


def parse_yosys_stat(path: Path) -> dict[str, int]:
    if not path.exists():
        return {}
    txt = read_text_auto(path)
    # Prefer the final total block under "=== design hierarchy ===" (Yosys 0.72+)
    if "=== design hierarchy ===" in txt:
        txt = txt.split("=== design hierarchy ===")[-1]
    out: dict[str, int] = {}
    for key in ("wires", "wire bits", "cells"):
        m = re.search(rf"^\s*(\d+)\s+{re.escape(key)}\s*$", txt, flags=re.M)
        if not m:
            m = re.search(rf"Number of {re.escape(key)}:\s+(\d+)", txt)
        if m:
            out[key] = int(m.group(1))
    return out


def plot_synthesis_comparison() -> bool:
    sc = parse_yosys_stat(RES_DIR / "synth_single_cycle_stat.txt")
    pp = parse_yosys_stat(RES_DIR / "synth_pipeline_stat.txt")
    if not sc or not pp:
        return False

    metrics = ["wires", "wire bits", "cells"]
    labels = ["Wires", "Wire Bits", "Generic Cells"]
    sc_vals = [sc.get(m, 0) for m in metrics]
    pp_vals = [pp.get(m, 0) for m in metrics]

    x = list(range(len(metrics)))
    w = 0.34
    fig, ax = plt.subplots(figsize=(9, 4.8))
    fig.patch.set_facecolor("#0f172a")
    ax.set_facecolor("#1e293b")
    b1 = ax.bar([i - w / 2 for i in x], sc_vals, width=w, label="Single-Cycle Core", color="#38bdf8")
    b2 = ax.bar([i + w / 2 for i in x], pp_vals, width=w, label="5-Stage Pipeline Core", color="#a78bfa")
    for bars in (b1, b2):
        for bar in bars:
            h = bar.get_height()
            ax.annotate(f"{int(h)}", xy=(bar.get_x() + bar.get_width() / 2, h),
                        xytext=(0, 3), textcoords="offset points", ha="center", va="bottom",
                        color="#e2e8f0", fontsize=9)
    ax.set_xticks(x)
    ax.set_xticklabels(labels, color="#e2e8f0")
    ax.tick_params(colors="#94a3b8")
    ax.set_ylabel("Count (Yosys Generic Tech-Independent)", color="#e2e8f0")
    ax.set_title("Yosys Synthesis Resource Comparison (Single-Cycle vs 5-Stage Pipeline)",
                 color="#f8fafc", fontsize=12, fontweight="bold")
    ax.legend(facecolor="#0f172a", edgecolor="#334155", labelcolor="#e2e8f0")
    ax.grid(axis="y", color="#334155", linestyle="--", linewidth=0.5)
    plt.tight_layout()
    fig.savefig(OUT_DIR / "synthesis_comparison.png", dpi=150, facecolor=fig.get_facecolor())
    plt.close(fig)
    return True


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    w = plot_hazard_waveform()
    p = plot_pipeline_stats()
    s = plot_synthesis_comparison()
    print(f"Plots generated -> hazard_waveform={w}, pipeline_stats={p}, synthesis_comparison={s}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
