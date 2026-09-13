"""Generate supplementary figures for paper 044 using reproducible project data."""

from pathlib import Path

import matplotlib as mpl
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib.patches import Arc, Circle, Wedge


ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "000push" / "044" / "csv"
OUT = ROOT / "figures" / "generated" / "论文044新增配图"

TEAL = "#4F9388"
BLUE = "#3F7897"
GRAY = "#979EA3"
ORANGE = "#C49155"
LIGHT = "#D9E0E4"


def setup_style() -> None:
    mpl.rcParams.update({
        "font.family": "sans-serif",
        "font.sans-serif": ["Microsoft YaHei", "SimHei", "DejaVu Sans"],
        "axes.unicode_minus": False,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "axes.edgecolor": "#333333",
        "axes.labelsize": 10,
        "xtick.labelsize": 9,
        "ytick.labelsize": 9,
        "grid.color": LIGHT,
        "grid.linewidth": 0.7,
        "figure.dpi": 150,
        "savefig.dpi": 300,
    })


def save(fig: plt.Figure, stem: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT / f"{stem}.png", bbox_inches="tight", facecolor="white")
    fig.savefig(OUT / f"{stem}.pdf", bbox_inches="tight", facecolor="white")
    plt.close(fig)


def plot_q2_geometry() -> None:
    fig, ax = plt.subplots(figsize=(7.2, 4.8))
    eps = 1.0
    annulus = Wedge((0, 0), 1500, -eps, eps, width=1495,
                    facecolor=TEAL, alpha=0.22, edgecolor=TEAL, lw=1.2)
    ax.add_patch(annulus)
    ax.plot([0, 1560], [0, 0], ls="--", lw=1.0, color=GRAY)
    ax.scatter([0], [0], s=42, color="black", zorder=5)
    ax.text(-50, -95, r"$S_1$", fontsize=11)

    candidates = [(823.5, 574.5), (823.5, -574.5)]
    for k, (x, y) in enumerate(candidates):
        ax.scatter([x], [y], s=55, color=ORANGE, zorder=6)
        ax.plot([0, x], [0, y], color=ORANGE, lw=1.2, alpha=0.9)
        ax.text(x + 35, y + (25 if y > 0 else -65),
                r"$S_2^{+}$" if k == 0 else r"$S_2^{-}$", fontsize=11)

    representative_g = (1100, 0)
    ax.scatter(*zip(representative_g), s=48, color=BLUE, zorder=6)
    ax.text(1135, 35, "可能源位置 $G$", fontsize=10, color=BLUE)
    for x, y in candidates:
        ax.plot([x, representative_g[0]], [y, representative_g[1]],
                color=BLUE, lw=1.1, alpha=0.8)

    angle = np.degrees(np.arctan2(574.5, 823.5))
    ax.add_patch(Arc((0, 0), 420, 420, theta1=0, theta2=angle,
                     color=ORANGE, lw=1.2))
    ax.text(225, 62, f"{angle:.1f}°", color=ORANGE, fontsize=9)
    ax.annotate("交会角增大\n但观测距离不过长", xy=(823.5, 574.5), xytext=(1260, 720),
                arrowprops=dict(arrowstyle="->", color="#555555", lw=1),
                ha="center", va="center", fontsize=10)
    ax.text(900, -820, "关于首次示向轴对称，纯几何定位效果相同",
            ha="center", fontsize=9, color="#555555")
    ax.set_aspect("equal")
    ax.set_xlim(-120, 1650)
    ax.set_ylim(-900, 900)
    ax.set_xlabel("沿首次示向方向坐标 $a$ / m")
    ax.set_ylabel("法向坐标 $b$ / m")
    ax.grid(True, alpha=0.55)
    fig.tight_layout()
    save(fig, "图A_问题二最优第二检测点的几何解释")


def time_components(frame: pd.DataFrame) -> pd.DataFrame:
    out = pd.DataFrame(index=frame.index)
    out["移动"] = frame["distance_m"] / 5.0
    out["测量"] = frame["measure_count"] * 5.0
    out["成功清除"] = frame["clear_count"] * 5.0
    out["失败尝试"] = frame["failed_clear_count"] * 3.0
    known = out.sum(axis=1)
    out["切换及其他"] = (frame["virtual_time_s"] - known).clip(lower=0)
    return out.div(frame["virtual_time_s"], axis=0) * 100


def plot_formal_components() -> None:
    fig, axes = plt.subplots(1, 2, figsize=(10.2, 4.25), sharey=True)
    colors = [BLUE, TEAL, GRAY, ORANGE, "#B7C4C9"]
    for ax, problem in zip(axes, (3, 4)):
        frame = pd.read_csv(DATA / f"Q{problem}-3.csv")
        comp = time_components(frame)
        bottoms = np.zeros(len(frame))
        x = np.arange(1, len(frame) + 1)
        for color, name in zip(colors, comp.columns):
            vals = comp[name].to_numpy()
            ax.bar(x, vals, bottom=bottoms, color=color, width=0.62,
                   label=name, edgecolor="white", linewidth=0.5)
            bottoms += vals
        labels = [f"{v:.1f} s/源\n({int(n)} 源)" for v, n in
                  zip(frame["avg_time_per_source_s"], frame["cleared_count"])]
        ax.set_xticks(x, labels)
        ax.set_title(f"({'a' if problem == 3 else 'b'})  问题{problem}三次正式测试")
        ax.set_xlabel("正式测试序号")
        ax.grid(axis="y", alpha=0.65)
        ax.set_axisbelow(True)
    axes[0].set_ylabel("虚拟时间构成 / %")
    axes[0].set_ylim(0, 100)
    handles, labels = axes[1].get_legend_handles_labels()
    fig.legend(handles, labels, loc="lower center", ncol=5, frameon=False,
               bbox_to_anchor=(0.5, -0.02))
    fig.tight_layout(rect=(0, 0.09, 1, 1))
    save(fig, "图B_问题三四正式测试耗时构成")


def plot_distance_efficiency() -> None:
    fig, axes = plt.subplots(1, 2, figsize=(10.2, 4.2))
    for ax, problem, color in zip(axes, (3, 4), (BLUE, TEAL)):
        frame = pd.read_csv(DATA / f"Q{problem}-100.csv")
        x = frame["distance_m"].to_numpy() / frame["cleared_count"].to_numpy()
        y = frame["avg_time_per_source_s"].to_numpy()
        n = frame["cleared_count"].to_numpy()
        scatter = ax.scatter(x, y, c=n, cmap="viridis", s=24, alpha=0.75,
                             edgecolors="none")
        coef = np.polyfit(x, y, 1)
        xx = np.linspace(x.min(), x.max(), 100)
        ax.plot(xx, np.polyval(coef, xx), color=ORANGE, lw=2,
                label="线性趋势")
        corr = np.corrcoef(x, y)[0, 1]
        ax.text(0.04, 0.94, f"相关系数 r = {corr:.3f}", transform=ax.transAxes,
                va="top", fontsize=9,
                bbox=dict(boxstyle="round,pad=0.25", fc="white", ec=LIGHT))
        ax.set_title(f"({'a' if problem == 3 else 'b'})  问题{problem} 100轮官方演练")
        ax.set_xlabel("每源移动距离 / m")
        ax.set_ylabel("每源平均时间 / s")
        ax.grid(True, alpha=0.65)
        ax.legend(frameon=False, loc="lower right")
        cbar = fig.colorbar(scatter, ax=ax, pad=0.02)
        cbar.set_label("清除源数")
    fig.tight_layout()
    save(fig, "图C_每源移动距离与平均处置时间关系")


def main() -> None:
    setup_style()
    plot_q2_geometry()
    plot_formal_components()
    plot_distance_efficiency()
    print(OUT)


if __name__ == "__main__":
    main()
