"""Plot the 100-round official-practice statistics for Problem 3."""

import csv
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[2]
INPUT = ROOT / "results" / "Q3-100.csv"
OUTPUT_PNG = ROOT / "figures" / "generated" / "问题3_100轮官方演练统计.png"
OUTPUT_PDF = ROOT / "figures" / "generated" / "问题3_100轮官方演练统计.pdf"


def main() -> None:
    with INPUT.open("r", encoding="utf-8-sig", newline="") as stream:
        values = np.array(
            [float(row["avg_time_per_source_s"]) for row in csv.DictReader(stream)]
        )
    if len(values) != 100 or not np.isfinite(values).all():
        raise ValueError("Q3-100.csv must contain exactly 100 finite observations")

    statistics = np.array(
        [np.mean(values), np.median(values), np.percentile(values, 95)]
    )
    labels = ["均值", "中位数", "P95"]
    colors = ["#4F9388", "#979EA3", "#C49155"]

    scale = 3
    width, height = 625 * scale, 743 * scale
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)
    font_path = r"C:\Windows\Fonts\msyh.ttc"
    title_font = ImageFont.truetype(font_path, 27 * scale)
    label_font = ImageFont.truetype(font_path, 24 * scale)
    tick_font = ImageFont.truetype(font_path, 21 * scale)
    value_font = ImageFont.truetype(font_path, 20 * scale)

    left, right = 121 * scale, 555 * scale
    top, bottom = 127 * scale, 640 * scale
    upper = float(np.ceil((statistics.max() * 1.18) / 50) * 50)
    tick_step = 50.0

    draw.text((121 * scale, 65 * scale), "(b)  100轮官方演练统计", fill="black", font=title_font)
    for tick in np.arange(0, upper + 0.1, tick_step):
        y = bottom - (tick / upper) * (bottom - top)
        draw.line((left, y, right, y), fill="#D9E0E4", width=2 * scale)
        text_value = f"{int(tick)}"
        box = draw.textbbox((0, 0), text_value, font=tick_font)
        draw.text((left - 20 * scale - (box[2] - box[0]), y - (box[3] - box[1]) / 2), text_value, fill="black", font=tick_font)
        draw.line((left - 9 * scale, y, left, y), fill="black", width=2 * scale)

    draw.line((left, top, left, bottom), fill="black", width=2 * scale)
    draw.line((left, bottom, right, bottom), fill="black", width=2 * scale)

    centers = np.linspace(left + 62 * scale, right - 62 * scale, 3)
    bar_width = 84 * scale
    for center, value, label, color in zip(centers, statistics, labels, colors):
        y = bottom - (value / upper) * (bottom - top)
        draw.rectangle((center - bar_width / 2, y, center + bar_width / 2, bottom), fill=color)
        value_text = f"{value:.3f}"
        value_box = draw.textbbox((0, 0), value_text, font=value_font)
        draw.text((center - (value_box[2] - value_box[0]) / 2, y - 34 * scale), value_text, fill="black", font=value_font)
        draw.line((center, bottom, center, bottom + 10 * scale), fill="black", width=2 * scale)
        label_box = draw.textbbox((0, 0), label, font=label_font)
        draw.text((center - (label_box[2] - label_box[0]) / 2, bottom + 18 * scale), label, fill="black", font=label_font)

    vertical = Image.new("RGBA", (310 * scale, 70 * scale), (255, 255, 255, 0))
    vertical_draw = ImageDraw.Draw(vertical)
    axis_label = "每轮每源时间 / s"
    axis_box = vertical_draw.textbbox((0, 0), axis_label, font=label_font)
    vertical_draw.text(
        (
            (vertical.width - (axis_box[2] - axis_box[0])) / 2,
            (vertical.height - (axis_box[3] - axis_box[1])) / 2 - axis_box[1],
        ),
        axis_label,
        fill="black",
        font=label_font,
    )
    vertical = vertical.rotate(90, expand=True, resample=Image.Resampling.BICUBIC)
    image.paste(vertical, (14 * scale, int((top + bottom - vertical.height) / 2)), vertical)

    OUTPUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    image.save(OUTPUT_PNG, dpi=(300, 300), optimize=True)
    image.save(OUTPUT_PDF, "PDF", resolution=300.0)

    print(f"n={len(values)}")
    print(f"mean={statistics[0]:.6f}")
    print(f"median={statistics[1]:.6f}")
    print(f"p95={statistics[2]:.6f}")
    print(OUTPUT_PNG)
    print(OUTPUT_PDF)


if __name__ == "__main__":
    main()
