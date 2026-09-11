"""Generate publication-ready figures for Problems 1 and 2.

The MATLAB implementation remains the authoritative model definition.  This
script mirrors the small convex-geometry routines needed for presentation and
checks its numerical results against the values documented in the repository.
It imports the plotting theme from the user-supplied Python plotting knowledge
base, then applies the Journal Calm semantic colour system.

Outputs: nine PNG/PDF figure pairs plus CSV/JSON manifests in
``figures/generated``.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
import warnings
from dataclasses import dataclass
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import patheffects
from matplotlib.colors import LinearSegmentedColormap
from matplotlib.lines import Line2D
from matplotlib.patches import Arc, Circle, FancyArrowPatch, Polygon, Wedge
import numpy as np
import pandas as pd


ROOT = Path(__file__).resolve().parents[2]
DEFAULT_KNOWLEDGE_BASE = Path(
    r"E:\CodeX工作空间\数学建模大赛2026【正式比赛大工作区】"
    r"\2026-Luna自动化工作区【模板文件】\L0 基础性文件"
    r"\科研绘图知识库【Python】"
)

JC = {
    "primary": "#365C8D",
    "comparison": "#D45C4F",
    "success": "#4D9178",
    "warning": "#D6A03D",
    "risk": "#C44E52",
    "purple": "#6D5B98",
    "auxiliary": "#5B9BD5",
    "baseline": "#8A8F98",
    "text": "#222222",
    "secondary_text": "#666F7A",
    "axis": "#2B2B2B",
    "grid": "#D8DDE6",
    "pale_blue": "#DCE7F2",
    "pale_green": "#EEF5F3",
    "pale_gold": "#FFF7E6",
    "pale_red": "#FBECEC",
}
SEQUENTIAL = LinearSegmentedColormap.from_list(
    "JournalCalmSequential",
    ["#F6F8FB", "#DCE7F2", "#AFC6DF", "#7192BA", "#365C8D"],
)


@dataclass
class FigureRecord:
    figure_id: str
    title: str
    png: str
    pdf: str
    png_sha256: str
    png_bytes: int


FIGURE_RECORDS: list[FigureRecord] = []


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--knowledge-base", type=Path, default=DEFAULT_KNOWLEDGE_BASE)
    parser.add_argument("--output-dir", type=Path, default=ROOT / "figures" / "generated")
    parser.add_argument("--q1-csv", type=Path, default=ROOT / "data" / "问题1_示例结果.csv")
    parser.add_argument(
        "--q1-counterexample-csv",
        type=Path,
        default=ROOT / "data" / "问题1_五次观测正五边形反例.csv",
    )
    parser.add_argument(
        "--only",
        choices=("q1_01_bearing_halfplanes",),
        default=None,
        help="仅生成指定图件；默认生成全部问题1/2图件",
    )
    return parser.parse_args()


def configure_style(knowledge_base: Path) -> None:
    template_root = knowledge_base / "seaborn_matplotlib_139"
    if template_root.exists():
        sys.path.insert(0, str(template_root))
        from scientific_plot_templates.style import configure_theme  # type: ignore

        configure_theme()
    else:
        warnings.warn(
            f"Plotting knowledge base not found: {knowledge_base}; using local Matplotlib style.",
            RuntimeWarning,
            stacklevel=2,
        )
    plt.rcParams.update(
        {
            "font.sans-serif": ["DengXian", "Microsoft YaHei", "SimHei", "Arial"],
            "mathtext.fontset": "stix",
            "axes.unicode_minus": False,
            "axes.titleweight": "bold",
            "axes.titlesize": 11.5,
            "axes.labelsize": 10.5,
            "xtick.labelsize": 9,
            "ytick.labelsize": 9,
            "legend.fontsize": 8.5,
            "figure.dpi": 120,
            "savefig.dpi": 360,
            "pdf.fonttype": 42,
            "ps.fonttype": 42,
        }
    )


def panel_label(ax: plt.Axes, label: str) -> None:
    ax.text(
        0.015,
        0.985,
        label,
        transform=ax.transAxes,
        ha="left",
        va="top",
        fontsize=11,
        fontweight="bold",
        color=JC["text"],
        bbox=dict(facecolor="white", edgecolor="none", alpha=0.82, pad=1.5),
        zorder=50,
    )


def style_geometry_axes(ax: plt.Axes, xlabel: str, ylabel: str, equal: bool = True) -> None:
    ax.set_xlabel(xlabel)
    ax.set_ylabel(ylabel)
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.grid(True, color=JC["grid"], linewidth=0.65, alpha=0.75)
    ax.tick_params(direction="out", length=3.5, width=0.8)
    if equal:
        ax.set_aspect("equal", adjustable="box")


def save_figure(fig: plt.Figure, output_dir: Path, figure_id: str, title: str) -> None:
    output_dir.mkdir(parents=True, exist_ok=True)
    png_path = output_dir / f"{figure_id}.png"
    pdf_path = output_dir / f"{figure_id}.pdf"
    fig.savefig(png_path, dpi=360, bbox_inches="tight", facecolor="white")
    fig.savefig(pdf_path, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    digest = hashlib.sha256(png_path.read_bytes()).hexdigest()
    FIGURE_RECORDS.append(
        FigureRecord(
            figure_id=figure_id,
            title=title,
            png=str(png_path.relative_to(ROOT)),
            pdf=str(pdf_path.relative_to(ROOT)),
            png_sha256=digest,
            png_bytes=png_path.stat().st_size,
        )
    )


def unit(angle_deg: float) -> np.ndarray:
    angle = np.deg2rad(angle_deg)
    return np.array([np.cos(angle), np.sin(angle)], dtype=float)


def clip_halfplane(poly: np.ndarray, a: np.ndarray, b: float, tol: float = 1e-9) -> np.ndarray:
    if len(poly) == 0:
        return np.empty((0, 2))
    out: list[np.ndarray] = []
    p = poly[-1]
    fp = float(np.dot(a, p) - b)
    for q in poly:
        fq = float(np.dot(a, q) - b)
        if (fp <= tol) != (fq <= tol):
            out.append(p + fp / (fp - fq) * (q - p))
        if fq <= tol:
            out.append(q.copy())
        p, fp = q, fq
    return np.asarray(out, dtype=float).reshape((-1, 2))


def clip_bearing(poly: np.ndarray, station: np.ndarray, bearing: float, error_deg: float) -> np.ndarray:
    low = np.deg2rad(bearing - error_deg)
    high = np.deg2rad(bearing + error_deg)
    constraints = (
        (np.array([np.sin(low), -np.cos(low)]), 0.0),
        (np.array([-np.sin(high), np.cos(high)]), 0.0),
    )
    result = poly.copy()
    for a, _ in constraints:
        result = clip_halfplane(result, a, float(np.dot(a, station)))
    return result


def polygon_diameter(points: np.ndarray) -> float:
    if len(points) < 2:
        return 0.0
    delta = points[:, None, :] - points[None, :, :]
    return float(np.sqrt(np.sum(delta * delta, axis=2)).max())


def circumcircle(a: np.ndarray, b: np.ndarray, c: np.ndarray) -> tuple[np.ndarray, float] | None:
    matrix = 2.0 * np.vstack((b - a, c - a))
    scale = max(1.0, np.linalg.norm(matrix, ord="fro") ** 2)
    if abs(np.linalg.det(matrix)) <= 1e-12 * scale:
        return None
    rhs = np.array([np.dot(b, b) - np.dot(a, a), np.dot(c, c) - np.dot(a, a)])
    center = np.linalg.solve(matrix, rhs)
    return center, float(np.linalg.norm(a - center))


def minimum_enclosing_circle(points: np.ndarray) -> tuple[np.ndarray, float]:
    """Return the exact MEC with a deterministic incremental construction.

    The clipped polygons contain only a handful of ordered vertices.  The
    incremental boundary algorithm is exact for a fixed order and avoids the
    much slower exhaustive enumeration of every one-, two-, and three-point
    support set at every bearing-grid location.
    """
    if len(points) == 0:
        raise ValueError("Empty point set")
    scale = max(1.0, float(np.max(np.abs(points))))
    tol = 1e-10 * scale

    def outside(point: np.ndarray, center: np.ndarray, radius: float) -> bool:
        return float(np.linalg.norm(point - center)) > radius + tol

    center = points[0].copy()
    radius = 0.0
    for i, point_i in enumerate(points):
        if not outside(point_i, center, radius):
            continue
        center = point_i.copy()
        radius = 0.0
        for j in range(i):
            point_j = points[j]
            if not outside(point_j, center, radius):
                continue
            center = (point_i + point_j) / 2.0
            radius = float(np.linalg.norm(point_i - center))
            for k in range(j):
                point_k = points[k]
                if not outside(point_k, center, radius):
                    continue
                circle = circumcircle(point_i, point_j, point_k)
                if circle is not None:
                    center, radius = circle
    return center, radius


def load_q1_data(path: Path) -> dict[str, np.ndarray | float | bool]:
    table = pd.read_csv(path)
    sensors = table.loc[table.record_type == "input_sensor", ["x_m", "y_m"]].to_numpy(float)
    bearings = table.loc[table.record_type == "input_sensor", "value"].to_numpy(float)
    vertices = table.loc[table.record_type == "polygon_vertex", ["x_m", "y_m"]].to_numpy(float)
    endpoints = table.loc[table.record_type == "diameter_endpoint", ["x_m", "y_m"]].to_numpy(float)

    def scalar(record_type: str) -> float:
        return float(table.loc[table.record_type == record_type, "value"].iloc[0])

    return {
        "sensors": sensors,
        "bearings": bearings,
        "vertices": vertices,
        "endpoints": endpoints,
        "diameter": scalar("diameter_m"),
        "radius": scalar("diameter_circle_radius_m"),
        "covers": bool(round(scalar("diameter_circle_covers"))),
    }


def load_q1_counterexample(path: Path) -> dict[str, np.ndarray | float | bool]:
    """Load the five-observation, non-triangular counterexample."""
    table = pd.read_csv(path)
    sensor_rows = table.loc[table.record_type == "input_sensor"]

    def points(record_type: str) -> np.ndarray:
        return table.loc[table.record_type == record_type, ["x_m", "y_m"]].to_numpy(float)

    def scalar(record_type: str) -> float:
        return float(table.loc[table.record_type == record_type, "value"].iloc[0])

    return {
        "source": points("source")[0],
        "sensors": sensor_rows[["x_m", "y_m"]].to_numpy(float),
        "bearings": sensor_rows["value"].to_numpy(float),
        "true_bearings": sensor_rows["true_bearing_deg"].to_numpy(float),
        "errors": sensor_rows["error_deg"].to_numpy(float),
        "distances": sensor_rows["distance_to_source_m"].to_numpy(float),
        "vertices": points("polygon_vertex"),
        "endpoints": points("diameter_endpoint"),
        "circle_center": points("diameter_circle_center")[0],
        "outside_vertices": points("outside_vertex"),
        "reception_radius": scalar("reception_radius_m"),
        "error_bound": scalar("error_bound_deg"),
        "diameter": scalar("diameter_m"),
        "radius": scalar("diameter_circle_radius_m"),
        "covers": bool(round(scalar("diameter_circle_covers"))),
        "maximum_excess": scalar("maximum_circle_excess_m"),
    }


def bearing_intersection(stations: np.ndarray, bearings: np.ndarray, error_deg: float, bounds: tuple[float, float, float, float]) -> np.ndarray:
    xmin, xmax, ymin, ymax = bounds
    poly = np.array([[xmin, ymin], [xmax, ymin], [xmax, ymax], [xmin, ymax]], dtype=float)
    for station, bearing in zip(stations, bearings, strict=True):
        poly = clip_bearing(poly, station, float(bearing), error_deg)
    return poly


def draw_bearing(
    ax: plt.Axes,
    station: np.ndarray,
    bearing: float,
    length: float,
    error_deg: float,
    *,
    fill: bool = False,
    visual_error: float | None = None,
    line_color: str | None = None,
    fill_color: str | None = None,
) -> None:
    eps = error_deg if visual_error is None else visual_error
    line_color = JC["primary"] if line_color is None else line_color
    fill_color = JC["pale_blue"] if fill_color is None else fill_color
    if fill:
        wedge = Wedge(
            station,
            length,
            bearing - eps,
            bearing + eps,
            facecolor=fill_color,
            edgecolor="none",
            alpha=0.45,
            zorder=1,
        )
        ax.add_patch(wedge)
    for offset, linestyle, width in [(-eps, "--", 1.15), (0, "-", 1.8), (eps, "--", 1.15)]:
        end = station + length * unit(bearing + offset)
        ax.plot(
            [station[0], end[0]],
            [station[1], end[1]],
            color=line_color,
            linestyle=linestyle,
            linewidth=width,
            alpha=0.95 if offset == 0 else 0.8,
            zorder=2,
        )


def q1_01_halfplanes_and_intersection(q1: dict, output_dir: Path) -> None:
    title = "有界示向误差的半平面表示及多测点交会"
    fig, axes = plt.subplots(1, 2, figsize=(8.4, 4.55), constrained_layout=False)
    fig.subplots_adjust(left=0.02, right=0.98, top=0.98, bottom=0.16, wspace=0.04)
    ink = "#111111"
    shade = "#D9D9D9"

    ax = axes[0]
    station = np.array([0.0, 0.0])
    alpha = 24.0
    draw_bearing(ax, station, alpha, 5.7, 1.0, fill=True, visual_error=8.0, line_color=ink, fill_color=shade)
    ax.scatter(*station, s=58, color=ink, edgecolor="white", linewidth=0.8, zorder=5)
    ax.text(-0.25, -0.42, r"$S_i$", fontsize=13)
    arc = Arc(station, 2.35, 2.35, theta1=alpha - 8, theta2=alpha + 8, color=ink, lw=1.25)
    ax.add_patch(arc)
    ax.text(
        0.72,
        0.82,
        r"$2\varepsilon$",
        color=ink,
        fontsize=12,
        bbox=dict(facecolor="white", edgecolor="none", pad=0.3),
    )
    ax.text(3.45, 2.05, r"$\alpha_i+\varepsilon$", color=ink, fontsize=12)
    ax.text(3.95, 1.35, r"$\alpha_i$", color=ink, fontsize=12)
    ax.text(4.25, 0.55, r"$\alpha_i-\varepsilon$", color=ink, fontsize=12)
    ax.text(
        0.12,
        0.96,
        r"$W_i=\{P:\arg(P-S_i)\in[\alpha_i-\varepsilon,\alpha_i+\varepsilon]\}$",
        transform=ax.transAxes,
        va="top",
        fontsize=12,
        bbox=dict(boxstyle="round,pad=0.35", facecolor="white", edgecolor=ink, linewidth=0.7),
    )
    ax.set_xlim(-1.0, 5.8)
    ax.set_ylim(-1.35, 3.5)
    ax.set_axis_off()

    ax = axes[1]
    target = np.array([0.45, 0.45])
    stations = np.array([[-2.6, -1.2], [2.8, -1.0], [-0.8, 3.0]])
    bearings = np.rad2deg(np.arctan2(target[1] - stations[:, 1], target[0] - stations[:, 0]))
    visual_eps = 4.5
    bounds = (-3.4, 3.5, -1.8, 3.5)
    poly = bearing_intersection(stations, bearings, visual_eps, bounds)
    for idx, (station_i, bearing_i) in enumerate(zip(stations, bearings, strict=True), 1):
        draw_bearing(ax, station_i, float(bearing_i), 7.4, 1.0, fill=True, visual_error=visual_eps, line_color=ink, fill_color=shade)
        ax.scatter(*station_i, s=50, color=ink, edgecolor="white", linewidth=0.8, zorder=8)
        station_offsets = [(-0.18, -0.34), (0.16, -0.28), (0.10, 0.16)]
        dx, dy = station_offsets[idx - 1]
        ax.text(station_i[0] + dx, station_i[1] + dy, rf"$S_{idx}$", fontsize=12)
    ax.add_patch(Polygon(poly, closed=True, facecolor="white", edgecolor=ink, hatch="///", alpha=1.0, lw=1.55, zorder=7))
    vertex_offsets = [(0.24, 0.10), (0.10, 0.28), (-0.38, 0.18), (-0.43, -0.03), (-0.27, -0.30), (0.24, -0.12)]
    for idx, vertex in enumerate(poly, 1):
        ax.scatter(*vertex, s=24, color=ink, edgecolor="white", linewidth=0.6, zorder=9)
        dx, dy = vertex_offsets[idx - 1]
        ax.text(vertex[0] + dx, vertex[1] + dy, rf"$V_{idx}$", fontsize=11, color=ink)
    ax.text(
        0.55,
        0.82,
        r"$F=\bigcap_i W_i=\{P:AP\leq b\}$",
        transform=ax.transAxes,
        fontsize=12.5,
        bbox=dict(boxstyle="round,pad=0.35", facecolor="white", edgecolor=ink, linewidth=0.7),
    )
    ax.set_xlim(bounds[0] - 0.45, bounds[1] + 0.45)
    ax.set_ylim(bounds[2] - 0.45, bounds[3] + 0.45)
    ax.set_axis_off()

    fig.text(0.25, 0.045, "(a) 单次观测", ha="center", va="center", fontsize=14)
    fig.text(0.75, 0.045, "(b) 多次观测", ha="center", va="center", fontsize=14)

    save_figure(fig, output_dir, "q1_01_bearing_halfplanes", title)


def draw_q1_local_result(ax: plt.Axes, q1: dict, show_formula: bool = True) -> None:
    vertices = np.asarray(q1["vertices"])
    endpoints = np.asarray(q1["endpoints"])
    diameter = float(q1["diameter"])
    radius = float(q1["radius"])
    center = endpoints.mean(axis=0)
    ax.add_patch(Polygon(vertices, closed=True, facecolor=JC["comparison"], edgecolor=JC["comparison"], alpha=0.30, lw=2.1, zorder=3))
    ax.add_patch(Circle(center, radius, fill=False, edgecolor=JC["primary"], linewidth=2.0, zorder=4))
    ax.plot(endpoints[:, 0], endpoints[:, 1], color=JC["primary"], linewidth=2.4, zorder=5)
    ax.scatter(vertices[:, 0], vertices[:, 1], s=34, color=JC["comparison"], edgecolor="white", linewidth=0.7, zorder=6)
    ax.scatter(endpoints[:, 0], endpoints[:, 1], s=62, color=JC["primary"], edgecolor="white", linewidth=0.9, zorder=7)
    ax.scatter(*center, s=44, marker="x", color=JC["primary"], linewidth=1.8, zorder=7)
    for idx, vertex in enumerate(vertices, 1):
        ax.text(vertex[0] + 0.55, vertex[1] + 0.55, rf"$V_{idx}$", fontsize=8.5, color=JC["comparison"])
    ax.text(endpoints[0, 0] - 2.8, endpoints[0, 1] + 1.3, "$A$", color=JC["primary"], fontweight="bold")
    ax.text(endpoints[1, 0] + 1.0, endpoints[1, 1] - 2.2, "$B$", color=JC["primary"], fontweight="bold")
    ax.text(center[0] + 0.8, center[1] + 0.6, "$O_D$", color=JC["primary"], fontsize=9)
    if show_formula:
        ax.text(
            0.03,
            0.04,
            f"$D={diameter:.3f}$ m\n$R_D={radius:.3f}$ m\n本算例：直径圆覆盖",
            transform=ax.transAxes,
            fontsize=8.8,
            bbox=dict(boxstyle="round,pad=0.35", facecolor=JC["pale_green"], edgecolor=JC["success"]),
        )
    ax.set_xlim(vertices[:, 0].min() - 15, vertices[:, 0].max() + 15)
    ax.set_ylim(vertices[:, 1].min() - 15, vertices[:, 1].max() + 15)
    style_geometry_axes(ax, "x / m", "y / m")


def q1_02_numeric_localization(q1: dict, output_dir: Path) -> None:
    title = "三测点算例的交会定位结果及直径圆判定"
    sensors = np.asarray(q1["sensors"])
    bearings = np.asarray(q1["bearings"])
    vertices = np.asarray(q1["vertices"])
    target = np.array([300.0, 400.0])

    fig = plt.figure(figsize=(8.4, 5.15), constrained_layout=True)
    gs = fig.add_gridspec(1, 2, width_ratios=[1.25, 1.0])
    ax = fig.add_subplot(gs[0, 0])
    for idx, (station, bearing) in enumerate(zip(sensors, bearings, strict=True), 1):
        draw_bearing(ax, station, float(bearing), 2300, 1.0, fill=False)
        ax.scatter(*station, s=58, color=JC["text"], edgecolor="white", linewidth=0.8, zorder=8)
        ax.text(station[0] + 35, station[1] + 35, rf"$S_{idx}$", fontsize=10)
    ax.scatter(*target, s=95, marker="*", color=JC["risk"], edgecolor="white", linewidth=0.8, zorder=10, label="验证真值")
    ax.add_patch(Polygon(vertices, closed=True, facecolor=JC["comparison"], edgecolor=JC["comparison"], alpha=0.60, lw=1.8, zorder=9))
    xmin, xmax = vertices[:, 0].min() - 18, vertices[:, 0].max() + 18
    ymin, ymax = vertices[:, 1].min() - 18, vertices[:, 1].max() + 18
    ax.add_patch(Polygon(np.array([[xmin, ymin], [xmax, ymin], [xmax, ymax], [xmin, ymax]]), fill=False, edgecolor=JC["warning"], lw=1.6, linestyle="--", zorder=11))
    ax.annotate("右图局部放大", xy=(xmax, ymax), xytext=(530, 680), arrowprops=dict(arrowstyle="->", color=JC["warning"], lw=1.5), color=JC["warning"], fontsize=9)
    ax.set_xlim(-750, 1070)
    ax.set_ylim(-550, 1160)
    ax.set_title("全局测点与实际 ±1° 示向边界")
    style_geometry_axes(ax, "x / m", "y / m")
    ax.legend(loc="lower left", frameon=True)
    panel_label(ax, "(a)")

    ax2 = fig.add_subplot(gs[0, 1])
    draw_q1_local_result(ax2, q1)
    ax2.set_title("定位多边形、最远点对与直径圆")
    panel_label(ax2, "(b)")
    ax2.text(0.98, 0.98, "红星为构造算例的验证真值\n不参与算法输入", transform=ax2.transAxes, ha="right", va="top", fontsize=8.2, color=JC["secondary_text"])

    save_figure(fig, output_dir, "q1_02_numeric_localization_inset", title)


def q1_03_diameter_circle_counterexample(counterexample: dict, output_dir: Path) -> None:
    title = "五次实际观测构成的非三角形直径圆反例"
    fig, axes = plt.subplots(1, 2, figsize=(9.6, 4.5), constrained_layout=True)

    source = np.asarray(counterexample["source"])
    sensors = np.asarray(counterexample["sensors"])
    bearings = np.asarray(counterexample["bearings"])
    vertices = np.asarray(counterexample["vertices"])
    endpoints = np.asarray(counterexample["endpoints"])
    center = np.asarray(counterexample["circle_center"])
    outside_vertices = np.asarray(counterexample["outside_vertices"])
    reception_radius = float(counterexample["reception_radius"])
    radius = float(counterexample["radius"])
    diameter = float(counterexample["diameter"])
    maximum_excess = float(counterexample["maximum_excess"])

    ax = axes[0]
    ax.add_patch(
        Circle(
            source,
            reception_radius,
            fill=False,
            edgecolor=JC["success"],
            linewidth=1.4,
            linestyle=":",
            alpha=0.85,
            zorder=1,
        )
    )
    for idx, (station, bearing) in enumerate(zip(sensors, bearings, strict=True), 1):
        draw_bearing(ax, station, float(bearing), 1260.0, 1.0, fill=False)
        ax.plot(
            [station[0], source[0]],
            [station[1], source[1]],
            color=JC["success"],
            linewidth=0.85,
            alpha=0.60,
            zorder=1,
        )
        ax.scatter(*station, s=48, color=JC["text"], edgecolor="white", linewidth=0.7, zorder=8)
        offset = 45 * station / np.linalg.norm(station)
        ax.text(station[0] + offset[0], station[1] + offset[1], rf"$S_{idx}$", fontsize=9)
    ax.scatter(*source, s=100, marker="*", color=JC["risk"], edgecolor="white", linewidth=0.8, zorder=10)
    ax.text(source[0] + 45, source[1] + 45, r"$G=(0,0)$", color=JC["risk"], fontsize=9.5)
    ax.add_patch(
        Polygon(
            np.array([[-55, -55], [55, -55], [55, 55], [-55, 55]]),
            fill=False,
            edgecolor=JC["warning"],
            linewidth=1.5,
            linestyle="--",
            zorder=12,
        )
    )
    ax.text(
        0.03,
        0.04,
        r"$R=1200\ \mathrm{m}$；5 次误差均为 $+0.184026^\circ$",
        transform=ax.transAxes,
        fontsize=8.7,
        bbox=dict(boxstyle="round,pad=0.28", facecolor="white", edgecolor=JC["grid"]),
    )
    ax.set_xlim(-1280, 1280)
    ax.set_ylim(-1280, 1280)
    ax.set_title("五个检测点、实测示向与接收距离")
    style_geometry_axes(ax, "x / m", "y / m")
    panel_label(ax, "(a)")

    ax = axes[1]
    ax.add_patch(
        Polygon(vertices, closed=True, facecolor=JC["pale_red"], edgecolor=JC["comparison"], lw=2.2, zorder=2)
    )
    ax.add_patch(Circle(center, radius, fill=False, edgecolor=JC["primary"], linewidth=2.0, zorder=3))
    ax.plot(endpoints[:, 0], endpoints[:, 1], color=JC["primary"], lw=2.6, zorder=4)
    ax.scatter(vertices[:, 0], vertices[:, 1], s=42, color=JC["comparison"], edgecolor="white", linewidth=0.7, zorder=5)
    ax.scatter(endpoints[:, 0], endpoints[:, 1], s=65, color=JC["primary"], edgecolor="white", linewidth=0.8, zorder=6)
    ax.scatter(outside_vertices[:, 0], outside_vertices[:, 1], s=88, marker="X", color=JC["risk"], edgecolor="white", linewidth=0.8, zorder=7)
    ax.scatter(*center, marker="+", s=80, color=JC["primary"], linewidth=2.0, zorder=7)
    for idx, point in enumerate(vertices, 1):
        ax.text(point[0] + 0.8, point[1] + 0.8, rf"$P_{idx}$", fontsize=8.7)
    ax.text(center[0] - 5.5, center[1] - 3.0, r"$O_D$", color=JC["primary"], fontsize=9.5)
    ax.annotate(
        r"圆外顶点",
        xy=outside_vertices[1],
        xytext=(12, 28),
        arrowprops=dict(arrowstyle="->", color=JC["risk"], lw=1.4),
        color=JC["risk"],
        fontsize=9,
    )
    ax.text(
        0.03,
        0.04,
        rf"$D={diameter:.6f}\ \mathrm{{m}}$，$D/2={radius:.6f}\ \mathrm{{m}}$" "\n"
        rf"$E={maximum_excess:.6f}\ \mathrm{{m}}>0$",
        transform=ax.transAxes,
        fontsize=9.2,
        bbox=dict(boxstyle="round,pad=0.3", facecolor="white", edgecolor=JC["risk"]),
    )
    ax.set_xlim(-29, 34)
    ax.set_ylim(-26, 35)
    ax.set_title("局部正五边形可行域：直径圆漏点")
    style_geometry_axes(ax, "x / m", "y / m")
    panel_label(ax, "(b)")

    save_figure(fig, output_dir, "q1_03_diameter_circle_counterexample", title)


def q1_A_geometry_edge_cases(output_dir: Path) -> None:
    title = "示向半平面交的四类几何状态"
    fig, axes = plt.subplots(2, 2, figsize=(7.7, 6.4), constrained_layout=True)

    ax = axes[0, 0]
    poly = np.array([[-0.7, -0.25], [0.45, -0.55], [0.9, 0.35], [-0.2, 0.75]])
    ax.add_patch(Polygon(poly, closed=True, facecolor=JC["pale_green"], edgecolor=JC["success"], lw=2.0))
    ax.text(0.5, 0.08, "输出凸多边形与直径", transform=ax.transAxes, ha="center", color=JC["success"], fontsize=9)
    ax.set_title("有界：bounded")

    ax = axes[0, 1]
    x = np.linspace(-1.7, 1.7, 100)
    ax.fill_between(x, 0.35 * np.abs(x) - 0.3, 1.65, color=JC["pale_gold"], alpha=0.85)
    ax.plot(x, 0.35 * np.abs(x) - 0.3, color=JC["warning"], lw=2.0)
    ax.annotate("逃逸方向", xy=(0, 1.42), xytext=(0, 0.65), ha="center", arrowprops=dict(arrowstyle="->", color=JC["warning"], lw=1.8), color=JC["warning"])
    ax.set_title("无界：Unbounded")

    ax = axes[1, 0]
    ax.fill_between([-1.7, 1.7], 0.55, 1.65, color=JC["pale_red"], alpha=0.8)
    ax.fill_between([-1.7, 1.7], -1.65, -0.55, color=JC["pale_blue"], alpha=0.8)
    ax.axhline(0.55, color=JC["risk"], lw=2)
    ax.axhline(-0.55, color=JC["primary"], lw=2)
    ax.text(0, 0, r"$F=\varnothing$", ha="center", va="center", fontsize=14, color=JC["risk"])
    ax.set_title("矛盾：Empty")

    ax = axes[1, 1]
    ax.plot([-1.2, 1.2], [-0.15, 0.15], color=JC["purple"], lw=3.0)
    ax.scatter([-1.2, 1.2], [-0.15, 0.15], color=JC["purple"], s=35)
    ax.text(0.5, 0.08, "面积为 0，不输出二维区域", transform=ax.transAxes, ha="center", color=JC["purple"], fontsize=9)
    ax.set_title("线段或点：Degenerate")

    labels = ["(a)", "(b)", "(c)", "(d)"]
    for ax, label in zip(axes.ravel(), labels, strict=True):
        ax.set_xlim(-1.7, 1.7)
        ax.set_ylim(-1.25, 1.65)
        style_geometry_axes(ax, "局部 x", "局部 y")
        panel_label(ax, label)
    save_figure(fig, output_dir, "q1_A_geometry_edge_cases", title)


def first_prior_polygon(error_deg: float = 1.0, rmin: float = 5.0, rmax: float = 1500.0, steps: int = 180) -> np.ndarray:
    phi = np.deg2rad(np.linspace(-error_deg, error_deg, steps + 1))
    outer = np.column_stack((rmax * np.cos(phi), rmax * np.sin(phi)))
    inner = np.column_stack((rmin * np.cos(phi[::-1]), rmin * np.sin(phi[::-1])))
    return np.vstack((outer, inner))


def prior_polygons(max_range: float = 1500.0, error_deg: float = 1.0, arc_steps: int = 32) -> tuple[np.ndarray, np.ndarray]:
    phi = np.deg2rad(np.linspace(-error_deg, error_deg, arc_steps + 1))
    outer_points = [np.array([0.0, 0.0]), max_range * unit(-error_deg)]
    for k in range(arc_steps):
        mid = (phi[k] + phi[k + 1]) / 2.0
        radius = max_range / np.cos((phi[k + 1] - phi[k]) / 2.0)
        outer_points.append(radius * np.array([np.cos(mid), np.sin(mid)]))
    outer_points.append(max_range * unit(error_deg))
    outer = np.asarray(outer_points)
    inner = np.vstack((np.array([[0.0, 0.0]]), np.column_stack((max_range * np.cos(phi), max_range * np.sin(phi)))))
    inner = clip_halfplane(inner, np.array([-1.0, 0.0]), -5.0)
    return outer, inner


def first_prior_clearance(points: np.ndarray, error_deg: float = 1.0) -> np.ndarray:
    points = np.atleast_2d(points).astype(float)
    radii = np.hypot(points[:, 0], points[:, 1])
    angles = np.arctan2(points[:, 1], points[:, 0])
    half_angle = np.deg2rad(error_deg)
    in_span = np.abs(angles) <= half_angle
    clearance = np.zeros(len(points))
    inside_radial = (radii >= 5.0) & (radii <= 1500.0)
    clearance[in_span & inside_radial] = 0.0
    mask = in_span & (radii < 5.0)
    clearance[mask] = 5.0 - radii[mask]
    mask = in_span & (radii > 1500.0)
    clearance[mask] = radii[mask] - 1500.0

    def point_segment_distance(start: np.ndarray, end: np.ndarray) -> np.ndarray:
        segment = end - start
        parameter = ((points - start) @ segment) / float(np.dot(segment, segment))
        parameter = np.clip(parameter, 0.0, 1.0)
        projection = start + parameter[:, None] * segment
        return np.linalg.norm(points - projection, axis=1)

    if np.any(~in_span):
        lower = unit(-error_deg)
        upper = unit(error_deg)
        lower_distance = point_segment_distance(5.0 * lower, 1500.0 * lower)
        upper_distance = point_segment_distance(5.0 * upper, 1500.0 * upper)
        clearance[~in_span] = np.minimum(lower_distance[~in_span], upper_distance[~in_span])
    return clearance


def active_disks(error_deg: float = 1.0) -> tuple[np.ndarray, np.ndarray]:
    active_r = np.array([5.0, 5.0, 1000.0, 1000.0])
    active_phi = np.deg2rad(np.array([-error_deg, error_deg, -error_deg, error_deg]))
    centers = active_r[:, None] * np.column_stack((np.cos(active_phi), np.sin(active_phi)))
    return centers, np.full(4, 1000.0)


def constraint_values(points: np.ndarray, error_deg: float = 1.0) -> np.ndarray:
    points = np.atleast_2d(points).astype(float)
    centers, radii = active_disks(error_deg)
    circle_values = np.linalg.norm(points[:, None, :] - centers[None, :, :], axis=2) - radii
    separation = 5.0 + 1e-6 - first_prior_clearance(points, error_deg)
    return np.maximum(circle_values.max(axis=1), separation)


def make_candidates() -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    angle_point = np.array([670.933217203152, 745.923418840644])
    optimal_point = np.array([823.476228358740, 574.452046485631])
    baseline_point = np.array([750.0, 600.0])
    seeds = np.vstack((optimal_point, angle_point, baseline_point))
    offsets = np.array([(dx, dy) for dx in range(-60, 61, 20) for dy in range(-60, 61, 20)], dtype=float)
    candidates = np.vstack([seed + offsets for seed in seeds] + [seeds])
    candidates = np.unique(candidates, axis=0)
    feasible = (candidates[:, 1] >= 0.0) & (constraint_values(candidates) <= 1e-7)
    candidates = candidates[feasible]
    if len(candidates) != 90:
        raise AssertionError(f"Expected 90 feasible candidates, got {len(candidates)}")
    return candidates, angle_point, optimal_point, baseline_point


def possible_observed_range(prior: np.ndarray, second: np.ndarray, error_deg: float) -> np.ndarray:
    direction = prior.mean(axis=0) - second
    reference = np.rad2deg(np.arctan2(direction[1], direction[0]))
    raw = np.rad2deg(np.arctan2(prior[:, 1] - second[1], prior[:, 0] - second[0]))
    delta = np.deg2rad(raw - reference)
    unwrapped = reference + np.rad2deg(np.arctan2(np.sin(delta), np.cos(delta)))
    return np.array([unwrapped.min() - error_deg, unwrapped.max() + error_deg])


def make_bearing_grid(angle_range: np.ndarray, requested_step: float) -> tuple[np.ndarray, float]:
    width = float(angle_range[1] - angle_range[0])
    count = max(1, int(np.ceil(width / requested_step)))
    actual_step = width / count
    return np.linspace(angle_range[0], angle_range[1], count + 1), actual_step


def one_point_bounds(second: np.ndarray, error_deg: float, step_deg: float) -> tuple[np.ndarray, dict[str, float | np.ndarray | int]]:
    outer_prior, inner_prior = prior_polygons(1500.0, error_deg, 32)
    inner_range = possible_observed_range(inner_prior, second, error_deg)
    outer_range = possible_observed_range(outer_prior, second, error_deg)
    lower_bearings, lower_step = make_bearing_grid(inner_range, step_deg)
    upper_bearings, upper_step = make_bearing_grid(outer_range, step_deg)
    diameter_lower = mec_lower = diameter_upper = mec_upper = 0.0
    for bearing in lower_bearings:
        inner = clip_bearing(inner_prior, second, float(bearing), error_deg)
        if len(inner) == 0:
            continue
        diameter_lower = max(diameter_lower, polygon_diameter(inner))
        mec_lower = max(mec_lower, minimum_enclosing_circle(inner)[1])
    for bearing in upper_bearings:
        outer = clip_bearing(outer_prior, second, float(bearing), error_deg + upper_step / 2.0)
        if len(outer) == 0:
            continue
        diameter_upper = max(diameter_upper, polygon_diameter(outer))
        mec_upper = max(mec_upper, minimum_enclosing_circle(outer)[1])
    bounds = np.array([diameter_lower, diameter_upper, mec_lower, mec_upper])
    details: dict[str, float | np.ndarray | int] = {
        "inner_range": inner_range,
        "outer_range": outer_range,
        "lower_step": lower_step,
        "upper_step": upper_step,
        "lower_count": len(lower_bearings),
        "upper_count": len(upper_bearings),
    }
    return bounds, details


def geometry_bounds(points: np.ndarray, error_deg: float, step_deg: float) -> tuple[np.ndarray, list[dict[str, float | np.ndarray | int]]]:
    bounds: list[np.ndarray] = []
    details: list[dict[str, float | np.ndarray | int]] = []
    for index, point in enumerate(np.atleast_2d(points), 1):
        if first_prior_clearance(point[None, :], error_deg)[0] <= 5.0 + 1e-6:
            raise ValueError(f"Second point row {index} is too close to the first prior")
        one_bounds, one_details = one_point_bounds(point, error_deg, step_deg)
        bounds.append(one_bounds)
        details.append(one_details)
    return np.vstack(bounds), details


def intersection_angle(second: np.ndarray, sources: np.ndarray) -> np.ndarray:
    v1 = -sources
    v2 = second[None, :] - sources
    cross = np.abs(v1[:, 0] * v2[:, 1] - v1[:, 1] * v2[:, 0])
    dot = v1[:, 0] * v2[:, 0] + v1[:, 1] * v2[:, 1]
    return np.rad2deg(np.arctan2(cross, np.abs(dot)))


def localization_scale(second: np.ndarray, sources: np.ndarray, error_deg: float = 1.0) -> np.ndarray:
    r1 = np.linalg.norm(sources, axis=1)
    v1 = -sources
    v2 = second[None, :] - sources
    r2 = np.linalg.norm(v2, axis=1)
    cross = np.abs(v1[:, 0] * v2[:, 1] - v1[:, 1] * v2[:, 0])
    dot = v1[:, 0] * v2[:, 0] + v1[:, 1] * v2[:, 1]
    sin_beta = cross / (r1 * r2)
    cos_beta = dot / (r1 * r2)
    return 2.0 * np.tan(np.deg2rad(error_deg)) / sin_beta * np.sqrt(r1**2 + r2**2 + 2.0 * r1 * r2 * np.abs(cos_beta))


def source_grid(n_r: int = 601, n_phi: int = 61, error_deg: float = 1.0) -> np.ndarray:
    radii = np.linspace(5.001, 1500.0, n_r)
    phi = np.deg2rad(np.linspace(-error_deg, error_deg, n_phi))
    rr, pp = np.meshgrid(radii, phi, indexing="ij")
    return np.column_stack((rr.ravel() * np.cos(pp.ravel()), rr.ravel() * np.sin(pp.ravel())))


def evaluate_q2() -> dict[str, object]:
    candidates, angle_point, optimal_point, baseline_point = make_candidates()
    coarse_bounds, _ = geometry_bounds(candidates, 1.0, 0.25)
    coarse_order = np.lexsort((coarse_bounds[:, 3], coarse_bounds[:, 1]))
    shortlist_indices = coarse_order[:10]
    shortlist = candidates[shortlist_indices]
    fine_bounds, fine_details = geometry_bounds(shortlist, 1.0, 0.05)
    fine_order = np.lexsort((fine_bounds[:, 1], fine_bounds[:, 3]))
    best_local = int(fine_order[0])
    final_point = shortlist[best_local]
    final_bounds = fine_bounds[best_local]
    reference_points = np.vstack((angle_point, optimal_point, baseline_point))
    reference_bounds, reference_details = geometry_bounds(reference_points, 1.0, 0.05)

    expected_point = np.array([823.476228358740, 574.452046485631])
    expected_bounds = np.array([111.031693, 111.935476, 55.515846, 55.967738])
    if not np.allclose(final_point, expected_point, atol=1e-6):
        raise AssertionError(f"Final point mismatch: {final_point}")
    if not np.allclose(final_bounds, expected_bounds, atol=0.08):
        raise AssertionError(f"Final geometry bounds mismatch: {final_bounds}")
    if not np.all((coarse_bounds[:, 0] <= coarse_bounds[:, 1]) & (coarse_bounds[:, 2] <= coarse_bounds[:, 3])):
        raise AssertionError("Unordered geometry bounds")

    return {
        "candidates": candidates,
        "coarse_bounds": coarse_bounds,
        "shortlist_indices": shortlist_indices,
        "shortlist": shortlist,
        "fine_bounds": fine_bounds,
        "fine_details": fine_details,
        "best_local": best_local,
        "final_point": final_point,
        "final_bounds": final_bounds,
        "angle_point": angle_point,
        "optimal_point": optimal_point,
        "baseline_point": baseline_point,
        "reference_points": reference_points,
        "reference_bounds": reference_bounds,
        "reference_details": reference_details,
    }


def safe_surface(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    xx, yy = np.meshgrid(x, y)
    values = constraint_values(np.column_stack((xx.ravel(), yy.ravel())))
    return xx, yy, values.reshape(xx.shape)


def draw_safe_domain(ax: plt.Axes, *, upper_only: bool = False, show_disks: bool = True) -> None:
    x = np.linspace(-250, 1120, 470)
    y = np.linspace(0 if upper_only else -1050, 1050, 520)
    xx, yy, zz = safe_surface(x, y)
    ax.contourf(xx, yy, zz, levels=[zz.min() - 1, 0], colors=[JC["pale_green"]], alpha=0.95, zorder=0)
    ax.contour(xx, yy, zz, levels=[0], colors=[JC["success"]], linewidths=2.25, zorder=3)
    if show_disks:
        centers, radii = active_disks()
        t = np.linspace(0, 2 * np.pi, 500)
        for center, radius in zip(centers, radii, strict=True):
            ax.plot(center[0] + radius * np.cos(t), center[1] + radius * np.sin(t), color=JC["baseline"], linestyle="--", linewidth=0.9, alpha=0.75, zorder=1)
    r = np.array([5.0, 1500.0])
    for sign in (-1, 1):
        ax.plot(r * np.cos(np.deg2rad(sign)), r * np.sin(np.deg2rad(sign)), color=JC["primary"], linewidth=1.1, alpha=0.8, zorder=2)
    ax.scatter(0, 0, s=55, color=JC["purple"], edgecolor="white", linewidth=0.8, zorder=7)


def q2_01_safe_candidate_region(q2: dict[str, object], output_dir: Path) -> None:
    title = "第一次示向后的扇环先验、保证接收域及可行区域"
    fig = plt.figure(figsize=(8.4, 4.85), constrained_layout=True)
    gs = fig.add_gridspec(1, 2, width_ratios=[0.92, 1.18])

    ax = fig.add_subplot(gs[0, 0])
    prior = first_prior_polygon()
    ax.add_patch(Polygon(prior, closed=True, facecolor=JC["pale_blue"], edgecolor=JC["primary"], lw=1.8, alpha=0.75))
    ax.add_patch(Wedge((0, 0), 5, -1, 1, facecolor=JC["pale_gold"], edgecolor=JC["warning"], lw=1.4))
    ax.plot([0, 1500], [0, 0], color=JC["primary"], lw=1.5)
    ax.scatter(0, 0, s=58, color=JC["purple"], edgecolor="white", linewidth=0.8, zorder=6)
    ax.text(30, 35, "$S_1$", color=JC["purple"], fontsize=10)
    ax.annotate("5 m near 阈值", xy=(5, 0), xytext=(240, 110), arrowprops=dict(arrowstyle="->", color=JC["warning"], lw=1.4), color=JC["warning"], fontsize=8.5)
    ax.annotate("1500 m 上界", xy=(1500, 0), xytext=(1110, 155), arrowprops=dict(arrowstyle="->", color=JC["primary"], lw=1.4), color=JC["primary"], fontsize=8.5)
    ax.text(0.09, 0.82, r"$F_1=\{r(\cos\phi,\sin\phi):5<r\leq1500,\ |\phi|\leq1^\circ\}$", transform=ax.transAxes, fontsize=9.5, bbox=dict(boxstyle="round,pad=0.3", facecolor="white", edgecolor=JC["grid"]))
    ax.set_xlim(-70, 1600)
    ax.set_ylim(-250, 250)
    ax.set_title("首次有效示向形成有限狭长扇环")
    style_geometry_axes(ax, "沿首次示向方向 a / m", "垂直方向 b / m")
    panel_label(ax, "(a)")

    ax = fig.add_subplot(gs[0, 1])
    draw_safe_domain(ax, upper_only=False, show_disks=True)
    angle_point = np.asarray(q2["angle_point"])
    baseline = np.asarray(q2["baseline_point"])
    final = np.asarray(q2["final_point"])
    for sign in (-1, 1):
        ax.scatter(angle_point[0], sign * angle_point[1], marker="^", s=70, color=JC["success"], edgecolor="white", linewidth=0.8, zorder=8)
        ax.scatter(baseline[0], sign * baseline[1], marker="s", s=55, color=JC["baseline"], edgecolor="white", linewidth=0.8, zorder=8)
        ax.scatter(final[0], sign * final[1], marker="*", s=145, color=JC["primary"], edgecolor="white", linewidth=0.8, zorder=9)
    ax.annotate(r"$S_2^*=(823.476,\pm574.452)$ m", xy=final, xytext=(435, 430), arrowprops=dict(arrowstyle="->", color=JC["primary"], lw=1.5), color=JC["primary"], fontsize=8.8, fontweight="bold")
    ax.text(0.12, 0.95, r"$C_{\rm safe}=\bigcap B(G,\max\{1000,\|G-S_1\|\})$", transform=ax.transAxes, va="top", fontsize=9.5, bbox=dict(boxstyle="round,pad=0.3", facecolor="white", edgecolor=JC["success"]))
    ax.set_xlim(-230, 1120)
    ax.set_ylim(-1040, 1040)
    ax.set_title("四个活跃圆盘的公共交与对称推荐点")
    style_geometry_axes(ax, "局部 a / m", "局部 b / m")
    panel_label(ax, "(b)")
    handles = [
        Line2D([0], [0], color=JC["success"], lw=2.2, label="保证接收且满足分离的边界"),
        Line2D([0], [0], color=JC["baseline"], lw=1.0, ls="--", label="四个活跃圆"),
        Line2D([0], [0], marker="^", color="none", markerfacecolor=JC["success"], markeredgecolor="white", markersize=8, label="最大交会角种子"),
        Line2D([0], [0], marker="s", color="none", markerfacecolor=JC["baseline"], markeredgecolor="white", markersize=7, label="工程基准"),
        Line2D([0], [0], marker="*", color="none", markerfacecolor=JC["primary"], markeredgecolor="white", markersize=11, label="最终推荐点"),
    ]
    ax.legend(handles=handles, loc="lower center", bbox_to_anchor=(0.5, -0.25), ncol=2, frameon=True)

    inset = ax.inset_axes([0.05, 0.08, 0.35, 0.25])
    ix = np.linspace(-15, 85, 240)
    iy = np.linspace(-16, 16, 160)
    ixx, iyy = np.meshgrid(ix, iy)
    clearance = first_prior_clearance(np.column_stack((ixx.ravel(), iyy.ravel()))).reshape(ixx.shape)
    inset.contourf(ixx, iyy, clearance, levels=[0, 5], colors=[JC["pale_gold"]], alpha=0.85)
    inset.contour(ixx, iyy, clearance, levels=[5], colors=[JC["warning"]], linewidths=1.3)
    inset.add_patch(Polygon(first_prior_polygon(rmax=85), closed=True, facecolor=JC["pale_blue"], edgecolor=JC["primary"], lw=1.0, alpha=0.75))
    inset.set_xlim(-15, 85)
    inset.set_ylim(-16, 16)
    inset.set_title(r"局部：$\operatorname{dist}(S_2,F_1)>5$ m", fontsize=7.4)
    inset.tick_params(labelsize=6, length=2)
    inset.grid(True, color=JC["grid"], linewidth=0.4)

    save_figure(fig, output_dir, "q2_01_safe_candidate_region", title)


def conceptual_intersection(ax: plt.Axes, beta_deg: float, visual_eps: float = 5.0) -> None:
    source = np.array([0.0, 0.0])
    radius = 3.1
    s1 = np.array([-radius, 0.0])
    s2 = -radius * unit(beta_deg)
    stations = np.vstack((s1, s2))
    bearings = np.rad2deg(np.arctan2(source[1] - stations[:, 1], source[0] - stations[:, 0]))
    bounds = (-1.8, 1.8, -1.8, 1.8)
    poly = bearing_intersection(stations, bearings, visual_eps, bounds)
    for station, bearing in zip(stations, bearings, strict=True):
        draw_bearing(ax, station, float(bearing), 5.4, 1.0, fill=True, visual_error=visual_eps)
        ax.scatter(*station, s=30, color=JC["text"], edgecolor="white", linewidth=0.5, zorder=7)
    if len(poly) >= 3:
        ax.add_patch(Polygon(poly, closed=True, facecolor=JC["comparison"], edgecolor=JC["comparison"], alpha=0.48, lw=1.7, zorder=6))
    ax.scatter(*source, marker="*", s=65, color=JC["risk"], edgecolor="white", linewidth=0.6, zorder=8)
    ax.set_xlim(bounds[0], bounds[1])
    ax.set_ylim(bounds[2], bounds[3])
    ax.set_title(rf"$\beta={beta_deg:.0f}^\circ$")
    style_geometry_axes(ax, "", "")
    ax.set_xticklabels([])
    ax.set_yticklabels([])


def q2_02_angle_distance_tradeoff(q2: dict[str, object], output_dir: Path) -> None:
    title = "交会角与观测距离对二次定位质量的共同作用"
    fig = plt.figure(figsize=(8.4, 6.3), constrained_layout=True)
    gs = fig.add_gridspec(2, 3, height_ratios=[1.0, 1.05])
    for index, beta in enumerate((10.0, 45.0, 90.0)):
        ax = fig.add_subplot(gs[0, index])
        conceptual_intersection(ax, beta)
        if index == 0:
            ax.text(0.03, 0.03, "误差角宽作视觉放大", transform=ax.transAxes, fontsize=7.8, color=JC["secondary_text"])
        panel_label(ax, f"({chr(97 + index)})")

    ax = fig.add_subplot(gs[1, :])
    validation = source_grid()
    points = [np.asarray(q2["angle_point"]), np.asarray(q2["optimal_point"]), np.asarray(q2["baseline_point"])]
    names = ["最大最坏交会角", "近似 minimax / 最终点", "工程基准"]
    colors = [JC["success"], JC["primary"], JC["baseline"]]
    markers = ["^", "*", "s"]
    x_values = np.array([intersection_angle(point, validation).min() for point in points])
    y_values = np.array([localization_scale(point, validation).max() for point in points])
    for x, y, name, color, marker in zip(x_values, y_values, names, colors, markers, strict=True):
        ax.scatter(x, y, s=125 if marker == "*" else 70, marker=marker, color=color, edgecolor="white", linewidth=0.8, zorder=5)
        offset = (8, -18) if "基准" in name else (8, 8)
        ax.annotate(name, xy=(x, y), xytext=offset, textcoords="offset points", color=color, fontsize=9, fontweight="bold" if marker == "*" else "normal")
    ax.axvline(x_values[0], color=JC["success"], lw=0.9, ls="--", alpha=0.6)
    ax.axhline(y_values[1], color=JC["primary"], lw=0.9, ls="--", alpha=0.6)
    ax.text(0.11, 0.93, "交会角最大 ≠ 综合定位尺度最小", transform=ax.transAxes, va="top", fontsize=10.5, fontweight="bold", color=JC["comparison"], bbox=dict(boxstyle="round,pad=0.35", facecolor="white", edgecolor=JC["comparison"]))
    ax.set_xlim(31.5, 44.5)
    ax.set_ylim(118.5, 132.5)
    ax.set_title("实际参考方案：交会角只是种子指标，距离因素不可忽略")
    style_geometry_axes(ax, "最坏交会角 / °", "近似最坏定位尺度 / m", equal=False)
    panel_label(ax, "(d)")
    save_figure(fig, output_dir, "q2_02_angle_distance_tradeoff", title)


def q2_03_two_stage_selection(q2: dict[str, object], output_dir: Path) -> None:
    title = "保证接收域内第二检测点的两阶段鲁棒筛选"
    candidates = np.asarray(q2["candidates"])
    coarse = np.asarray(q2["coarse_bounds"])
    shortlist_indices = np.asarray(q2["shortlist_indices"], dtype=int)
    shortlist = np.asarray(q2["shortlist"])
    fine = np.asarray(q2["fine_bounds"])
    best_local = int(q2["best_local"])
    final = np.asarray(q2["final_point"])
    angle_point = np.asarray(q2["angle_point"])
    optimal = np.asarray(q2["optimal_point"])
    baseline = np.asarray(q2["baseline_point"])

    fig, axes = plt.subplots(1, 3, figsize=(11.2, 4.25), constrained_layout=True)
    ax = axes[0]
    draw_safe_domain(ax, upper_only=True, show_disks=False)
    ax.scatter(candidates[:, 0], candidates[:, 1], s=20, facecolors="white", edgecolors=JC["baseline"], linewidth=0.75, label="90 个可行候选", zorder=5)
    ax.scatter(shortlist[:, 0], shortlist[:, 1], s=36, color=JC["warning"], edgecolor="white", linewidth=0.65, label="10 个短名单", zorder=6)
    ax.scatter(*angle_point, marker="^", s=72, color=JC["success"], edgecolor="white", linewidth=0.8, zorder=8)
    ax.scatter(*optimal, marker="P", s=72, color=JC["purple"], edgecolor="white", linewidth=0.8, zorder=8)
    ax.scatter(*baseline, marker="s", s=58, color=JC["baseline"], edgecolor="white", linewidth=0.8, zorder=8)
    ax.scatter(*final, marker="*", s=155, color=JC["primary"], edgecolor="white", linewidth=0.8, label="最终点", zorder=9)
    ax.set_xlim(560, 905)
    ax.set_ylim(480, 830)
    ax.set_title("空间筛选：90 → 10 → 1")
    style_geometry_axes(ax, "局部 a / m", "局部 b / m")
    ax.legend(loc="lower left", frameon=True)
    panel_label(ax, "(a)")

    ax = axes[1]
    scatter = ax.scatter(candidates[:, 0], candidates[:, 1], c=coarse[:, 1], cmap=SEQUENTIAL, s=35, edgecolor="white", linewidth=0.45)
    ax.scatter(shortlist[:, 0], shortlist[:, 1], s=72, facecolors="none", edgecolors=JC["warning"], linewidth=1.3)
    ax.scatter(*final, marker="*", s=165, color=JC["primary"], edgecolor="white", linewidth=0.8, zorder=8)
    colorbar = fig.colorbar(scatter, ax=ax, fraction=0.047, pad=0.03)
    colorbar.set_label(r"粗筛最坏直径上界 $U_D$ / m")
    ax.set_xlim(560, 905)
    ax.set_ylim(480, 830)
    ax.set_title("离散候选的直径上界评价")
    style_geometry_axes(ax, "局部 a / m", "局部 b / m")
    panel_label(ax, "(b)")

    ax = axes[2]
    ax.scatter(coarse[:, 1], coarse[:, 3], s=23, facecolors="white", edgecolors=JC["baseline"], linewidth=0.7, alpha=0.9, label="全部候选")
    ax.scatter(coarse[shortlist_indices, 1], coarse[shortlist_indices, 3], s=42, color=JC["warning"], edgecolor="white", linewidth=0.6, label="粗筛短名单")
    ax.scatter(fine[best_local, 1], fine[best_local, 3], marker="*", s=165, color=JC["primary"], edgecolor="white", linewidth=0.8, label="精评最终点", zorder=8)
    ax.annotate(r"按 $(U_R,U_D)$ 主次排序", xy=(fine[best_local, 1], fine[best_local, 3]), xytext=(12, 16), textcoords="offset points", color=JC["primary"], fontsize=8.8, arrowprops=dict(arrowstyle="->", color=JC["primary"], lw=1.1))
    ax.set_title("候选目标空间与最终选择")
    style_geometry_axes(ax, r"最坏直径上界 $U_D$ / m", r"最坏 MEC 半径上界 $U_R$ / m", equal=False)
    ax.legend(loc="upper left", frameon=True)
    panel_label(ax, "(c)")

    fig.text(0.5, -0.02, r"粗筛：按 $(U_D,U_R)$ 保留 10 个；精评：按 $(U_R,U_D)$ 选择最终点。颜色只编码已计算的离散候选，不作连续场插值。", ha="center", fontsize=8.7, color=JC["secondary_text"])
    save_figure(fig, output_dir, "q2_03_two_stage_candidate_selection", title)


def interval_panel(ax: plt.Axes, lower: np.ndarray, upper: np.ndarray, names: list[str], colors: list[str], xlabel: str) -> None:
    y = np.arange(len(names))[::-1]
    for yi, lo, hi, color in zip(y, lower, upper, colors, strict=True):
        ax.plot([lo, hi], [yi, yi], color=color, lw=3.0, solid_capstyle="round")
        ax.scatter(lo, yi, s=47, facecolors="white", edgecolors=color, linewidth=1.4, zorder=5)
        ax.scatter(hi, yi, s=50, marker=">", color=color, edgecolors="white", linewidth=0.55, zorder=6)
        ax.text(hi + 0.07, yi, f"{hi:.3f}", va="center", fontsize=8.3, color=color)
    ax.set_yticks(y, names)
    ax.set_xlabel(xlabel)
    ax.grid(True, axis="x", color=JC["grid"], linewidth=0.65)
    ax.grid(False, axis="y")
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.spines["left"].set_visible(False)
    ax.tick_params(axis="y", length=0)


def q2_04_certified_bounds(q2: dict[str, object], output_dir: Path) -> None:
    title = "不同第二检测点方案的最坏直径与 MEC 认证区间"
    ref = np.asarray(q2["reference_bounds"])
    final = np.asarray(q2["final_bounds"])
    bounds = np.vstack((ref[0], final, ref[2]))
    names = ["最大最坏交会角", "近似 minimax / 最终点", "工程基准"]
    colors = [JC["success"], JC["primary"], JC["baseline"]]
    fig, axes = plt.subplots(1, 2, figsize=(8.4, 3.75), constrained_layout=True)
    interval_panel(axes[0], bounds[:, 0], bounds[:, 1], names, colors, "最坏定位区域直径 / m")
    axes[0].set_title(r"直径认证区间 $[L_D,U_D]$")
    axes[0].set_xlim(bounds[:, 0].min() - 0.8, bounds[:, 1].max() + 1.0)
    panel_label(axes[0], "(a)")

    interval_panel(axes[1], bounds[:, 2], bounds[:, 3], names, colors, "最坏 MEC 半径 / m")
    axes[1].set_title(r"MEC 认证区间 $[L_R,U_R]$")
    axes[1].set_xlim(bounds[:, 2].min() - 0.45, bounds[:, 3].max() + 0.72)
    improvement = (bounds[2, 3] - bounds[1, 3]) / bounds[2, 3] * 100.0
    axes[1].annotate(
        f"上界降低 {improvement:.2f}%",
        xy=(bounds[1, 3], 1),
        xytext=(bounds[1, 3] + 1.0, 1.45),
        arrowprops=dict(arrowstyle="->", color=JC["primary"], lw=1.3),
        color=JC["primary"],
        fontsize=9,
        fontweight="bold",
    )
    panel_label(axes[1], "(b)")
    legend = [
        Line2D([0], [0], marker="o", markersize=6, markerfacecolor="white", markeredgecolor=JC["text"], color="none", label="下界 L"),
        Line2D([0], [0], marker=">", markersize=6, markerfacecolor=JC["text"], markeredgecolor="white", color="none", label="上界 U"),
    ]
    fig.legend(handles=legend, loc="lower center", ncol=2, frameon=True, bbox_to_anchor=(0.5, -0.06))
    fig.text(0.5, -0.12, r"区间为几何内外包证书，不是统计置信区间；最终点是 90 个有限候选中的最优点。", ha="center", fontsize=8.6, color=JC["secondary_text"])
    save_figure(fig, output_dir, "q2_04_certified_bounds_comparison", title)


def q2_A_inner_outer_certificate(q2: dict[str, object], output_dir: Path) -> None:
    title = "连续未来播报角下定位指标内外包界的构造"
    final = np.asarray(q2["final_point"])
    outer, inner = prior_polygons()
    final_bounds, details_list = geometry_bounds(final[None, :], 1.0, 0.25)
    details = details_list[0]
    fig, axes = plt.subplots(1, 3, figsize=(10.5, 3.75), constrained_layout=True)

    ax = axes[0]
    exact = first_prior_polygon(steps=240)
    ax.add_patch(Polygon(outer, closed=True, facecolor="none", edgecolor=JC["warning"], linestyle="--", lw=1.8, label=r"外包 $F_1^{out}$"))
    ax.add_patch(Polygon(exact, closed=True, facecolor=JC["pale_blue"], edgecolor=JC["primary"], alpha=0.48, lw=1.5, label=r"真实先验 $F_1$"))
    ax.add_patch(Polygon(inner, closed=True, facecolor=JC["pale_green"], edgecolor=JC["success"], alpha=0.65, lw=1.4, label=r"内包 $F_1^{in}$"))
    ax.set_xlim(-20, 1530)
    ax.set_ylim(-55, 55)
    ax.set_title("首次先验的内包与外包")
    style_geometry_axes(ax, "局部 a / m", "局部 b / m", equal=False)
    ax.text(0.98, 0.04, "纵向尺度为便于观察作视觉放大", transform=ax.transAxes, ha="right", fontsize=7.8, color=JC["secondary_text"])
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, 0.94), frameon=True, ncol=1, fontsize=7.4)
    panel_label(ax, "(a)")

    ax = axes[1]
    inner_range = np.asarray(details["inner_range"])
    outer_range = np.asarray(details["outer_range"])
    ax.plot(outer_range, [1, 1], color=JC["warning"], lw=8, solid_capstyle="round", label="外包播报区间")
    ax.plot(inner_range, [0, 0], color=JC["success"], lw=8, solid_capstyle="round", label="内包播报区间")
    for endpoints, y, color in [(outer_range, 1, JC["warning"]), (inner_range, 0, JC["success"])]:
        ax.scatter(endpoints, [y, y], s=35, color=color, edgecolor="white", linewidth=0.6, zorder=5)
    ax.text(np.mean(outer_range), 1.18, r"$\mathcal{A}_2=\Theta_2\oplus[-\varepsilon,\varepsilon]$", ha="center", fontsize=10)
    ax.set_yticks([0, 1], [r"$F_1^{in}$", r"$F_1^{out}$"])
    ax.set_xlabel("未来第二次播报中心角 / °")
    ax.set_ylim(-0.55, 1.65)
    ax.set_title("未来播报角的一维连续区间")
    ax.grid(True, axis="x", color=JC["grid"])
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    panel_label(ax, "(b)")

    ax = axes[2]
    station = np.array([0.0, 0.0])
    gamma = 20.0
    actual = Wedge(station, 4.8, gamma - 1.0, gamma + 1.0, facecolor=JC["pale_green"], edgecolor=JC["success"], lw=1.8, alpha=0.85)
    widened = Wedge(station, 5.2, gamma - 1.125, gamma + 1.125, facecolor="none", edgecolor=JC["warning"], linestyle="--", lw=2.0)
    ax.add_patch(widened)
    ax.add_patch(actual)
    ax.scatter(*station, s=45, color=JC["text"], edgecolor="white", linewidth=0.7, zorder=5)
    ax.text(2.5, 1.35, r"实际扇形：$\varepsilon$", color=JC["success"], fontsize=9)
    ax.text(1.6, 0.32, r"上界扇形：$\varepsilon+h/2$", color=JC["warning"], fontsize=9)
    ax.text(0.05, 0.92, r"$W(\alpha_2;\varepsilon)\subseteq W(\gamma_j;\varepsilon+h/2)$", transform=ax.transAxes, fontsize=9.5, bbox=dict(boxstyle="round,pad=0.3", facecolor="white", edgecolor=JC["grid"]))
    ax.set_xlim(-0.45, 5.25)
    ax.set_ylim(-0.35, 2.45)
    ax.set_title("角度网格加宽保证连续上界")
    style_geometry_axes(ax, "局部 x", "局部 y")
    panel_label(ax, "(c)")

    save_figure(fig, output_dir, "q2_A_inner_outer_certificate", title)


def write_q2_candidate_data(q2: dict[str, object], output_dir: Path) -> None:
    candidates = np.asarray(q2["candidates"])
    coarse = np.asarray(q2["coarse_bounds"])
    shortlist_indices = np.asarray(q2["shortlist_indices"], dtype=int)
    table = pd.DataFrame(
        {
            "candidate_id": np.arange(1, len(candidates) + 1),
            "local_x_m": candidates[:, 0],
            "local_y_m": candidates[:, 1],
            "L_D_coarse_m": coarse[:, 0],
            "U_D_coarse_m": coarse[:, 1],
            "L_R_coarse_m": coarse[:, 2],
            "U_R_coarse_m": coarse[:, 3],
            "is_shortlisted": False,
            "L_D_fine_m": np.nan,
            "U_D_fine_m": np.nan,
            "L_R_fine_m": np.nan,
            "U_R_fine_m": np.nan,
            "is_final": False,
        }
    )
    table.loc[shortlist_indices, "is_shortlisted"] = True
    fine = np.asarray(q2["fine_bounds"])
    table.loc[shortlist_indices, ["L_D_fine_m", "U_D_fine_m", "L_R_fine_m", "U_R_fine_m"]] = fine
    final_global = int(shortlist_indices[int(q2["best_local"])])
    table.loc[final_global, "is_final"] = True
    table.to_csv(output_dir / "q2_candidate_geometry_bounds.csv", index=False, encoding="utf-8-sig")


def write_manifest(output_dir: Path, q1_counterexample: dict, q2: dict[str, object]) -> None:
    frame = pd.DataFrame([record.__dict__ for record in FIGURE_RECORDS])
    frame.to_csv(output_dir / "problem12_figure_manifest.csv", index=False, encoding="utf-8-sig")
    metadata = {
        "scheme": "Journal Calm / 期刊克制",
        "knowledge_base": str(DEFAULT_KNOWLEDGE_BASE),
        "figure_count": len(FIGURE_RECORDS),
        "q1_counterexample_observation_count": int(len(np.asarray(q1_counterexample["sensors"]))),
        "q1_counterexample_diameter_m": float(q1_counterexample["diameter"]),
        "q1_counterexample_maximum_circle_excess_m": float(q1_counterexample["maximum_excess"]),
        "q1_counterexample_circle_covers": bool(q1_counterexample["covers"]),
        "q2_candidate_count": int(len(np.asarray(q2["candidates"]))),
        "q2_shortlist_count": int(len(np.asarray(q2["shortlist"]))),
        "q2_final_point_local_m": np.asarray(q2["final_point"]).tolist(),
        "q2_final_geometry_bounds_m": np.asarray(q2["final_bounds"]).tolist(),
        "figures": [record.__dict__ for record in FIGURE_RECORDS],
    }
    (output_dir / "problem12_figure_manifest.json").write_text(json.dumps(metadata, ensure_ascii=False, indent=2), encoding="utf-8")


def main() -> None:
    args = parse_args()
    configure_style(args.knowledge_base)
    q1 = load_q1_data(args.q1_csv)
    if not np.isclose(float(q1["diameter"]), polygon_diameter(np.asarray(q1["vertices"])), atol=2e-6):
        raise AssertionError("Problem 1 CSV diameter does not match its polygon vertices")
    if not bool(q1["covers"]):
        raise AssertionError("Problem 1 reference case should be covered by its diameter circle")

    args.output_dir.mkdir(parents=True, exist_ok=True)
    if args.only == "q1_01_bearing_halfplanes":
        q1_01_halfplanes_and_intersection(q1, args.output_dir)
        print(f"Generated {args.only} in {args.output_dir}")
        return

    q1_counterexample = load_q1_counterexample(args.q1_counterexample_csv)
    counterexample_vertices = np.asarray(q1_counterexample["vertices"])
    counterexample_center = np.asarray(q1_counterexample["circle_center"])
    counterexample_radius = float(q1_counterexample["radius"])
    counterexample_excess = float(
        np.max(np.linalg.norm(counterexample_vertices - counterexample_center, axis=1))
        - counterexample_radius
    )
    if not np.isclose(
        float(q1_counterexample["diameter"]), polygon_diameter(counterexample_vertices), atol=2e-9
    ):
        raise AssertionError("Problem 1 counterexample diameter does not match its polygon vertices")
    if bool(q1_counterexample["covers"]):
        raise AssertionError("Problem 1 counterexample must not be covered by its selected diameter circle")
    if np.max(np.abs(np.asarray(q1_counterexample["errors"]))) > float(q1_counterexample["error_bound"]) + 1e-12:
        raise AssertionError("Problem 1 counterexample contains an invalid bearing error")
    if np.max(np.asarray(q1_counterexample["distances"])) > float(q1_counterexample["reception_radius"]) + 1e-9:
        raise AssertionError("Problem 1 counterexample contains an out-of-range observation")
    if not np.isclose(counterexample_excess, float(q1_counterexample["maximum_excess"]), atol=2e-9):
        raise AssertionError("Problem 1 counterexample circle excess is inconsistent")

    q2 = evaluate_q2()
    q1_01_halfplanes_and_intersection(q1, args.output_dir)
    q1_02_numeric_localization(q1, args.output_dir)
    q1_03_diameter_circle_counterexample(q1_counterexample, args.output_dir)
    q1_A_geometry_edge_cases(args.output_dir)
    q2_01_safe_candidate_region(q2, args.output_dir)
    q2_02_angle_distance_tradeoff(q2, args.output_dir)
    q2_03_two_stage_selection(q2, args.output_dir)
    q2_04_certified_bounds(q2, args.output_dir)
    q2_A_inner_outer_certificate(q2, args.output_dir)
    write_q2_candidate_data(q2, args.output_dir)
    write_manifest(args.output_dir, q1_counterexample, q2)

    print(f"Generated {len(FIGURE_RECORDS)} figure pairs in {args.output_dir}")
    print("Q2 candidates:", len(np.asarray(q2["candidates"])))
    print("Q2 shortlist:", len(np.asarray(q2["shortlist"])))
    print("Q2 final point:", np.asarray(q2["final_point"]))
    print("Q2 final bounds [LD,UD,LR,UR]:", np.asarray(q2["final_bounds"]))


if __name__ == "__main__":
    main()
