#!/usr/bin/env python3
"""Generate a looping multi-frame animated GIF depicting GCP L4 vs L7 load balancing."""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

WIDTH, HEIGHT = 1120, 620
NUM_FRAMES = 72
FRAME_DURATION_MS = 85

BG = (13, 17, 23)
PANEL_L4 = (15, 23, 42)
PANEL_L7 = (11, 26, 22)
CARD_DARK = (22, 27, 34)
CARD_L4 = (12, 45, 72)
CARD_L7 = (6, 59, 45)
CARD_FW = (45, 27, 18)
CARD_VM = (30, 27, 75)
CARD_HC = (31, 22, 48)

CYAN = (56, 189, 248)
CYAN_DIM = (30, 64, 95)
EMERALD = (52, 211, 153)
EMERALD_DIM = (22, 80, 63)
PURPLE = (192, 132, 252)
ORANGE = (251, 146, 60)
INDIGO = (129, 140, 248)
TEXT_MAIN = (240, 246, 252)
TEXT_MUTED = (159, 179, 200)
BORDER_MUTED = (48, 54, 61)


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def interp_polyline(points: list[tuple[float, float]], t: float) -> tuple[float, float]:
    """Interpolate a point along a polyline for t in [0, 1]."""
    t = max(0.0, min(1.0, t))
    segs = []
    total = 0.0
    for i in range(len(points) - 1):
        x0, y0 = points[i]
        x1, y1 = points[i + 1]
        d = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
        segs.append((d, x0, y0, x1, y1))
        total += d
    if total == 0:
        return points[0]
    target = t * total
    acc = 0.0
    for d, x0, y0, x1, y1 in segs:
        if acc + d >= target or d == 0:
            local_t = 0.0 if d == 0 else (target - acc) / d
            return (x0 + (x1 - x0) * local_t, y0 + (y1 - y0) * local_t)
        acc += d
    return points[-1]


def draw_box(
    draw: ImageDraw.ImageDraw,
    rect: tuple[int, int, int, int],
    fill: tuple[int, int, int],
    outline: tuple[int, int, int],
    title: str,
    lines: list[str],
    font_title: ImageFont.ImageFont,
    font_sub: ImageFont.ImageFont,
    width: int = 2,
) -> None:
    draw.rounded_rectangle(rect, radius=10, fill=fill, outline=outline, width=width)
    x0, y0, _, _ = rect
    draw.text((x0 + 12, y0 + 10), title, fill=TEXT_MAIN, font=font_title)
    for idx, line in enumerate(lines):
        draw.text((x0 + 12, y0 + 29 + idx * 15), line, fill=TEXT_MUTED, font=font_sub)


def draw_packet(
    draw: ImageDraw.ImageDraw,
    pos: tuple[float, float],
    color: tuple[int, int, int],
    radius: int = 6,
) -> None:
    x, y = pos
    glow_color = tuple(max(0, c // 2) for c in color)
    draw.ellipse((x - radius - 3, y - radius - 3, x + radius + 3, y + radius + 3), fill=glow_color)
    draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=color, outline=TEXT_MAIN, width=1)


def render_frame(frame_idx: int, fonts: dict[str, ImageFont.ImageFont]) -> Image.Image:
    img = Image.new("RGB", (WIDTH, HEIGHT), BG)
    draw = ImageDraw.Draw(img)

    phase = (frame_idx // 18) % 4
    phase_t = (frame_idx % 18) / 17.0
    phase_banners = [
        ("PHASE 1/4: L4 Passthrough TCP:80 -> network-lb-ip-1 -> www-pool -> web1..web3", CYAN),
        ("PHASE 2/4: L4 Legacy HTTP Health Probes (basic-check :80) -> Target Pool", PURPLE),
        ("PHASE 3/4: L7 Proxy HTTP:80 -> lb-ipv4-1 -> GFE (Proxy / URL Map) -> lb-backend-group", EMERALD),
        ("PHASE 4/4: GFE Probers (130.211.0.0/22, 35.191.0.0/16) -> fw-allow-health-check", PURPLE),
    ]
    banner_text, banner_color = phase_banners[phase]

    # Header & live phase banner
    draw.text((28, 16), "GCP Compute Engine Load Balancing — Animated Packet Flow (GSP313)", fill=TEXT_MAIN, font=fonts["h1"])
    draw.rounded_rectangle((28, 46, WIDTH - 28, 76), radius=8, fill=CARD_DARK, outline=banner_color, width=2)
    draw.ellipse((42, 55, 54, 67), fill=banner_color)
    draw.text((64, 53), banner_text, fill=TEXT_MAIN, font=fonts["banner"])

    # Zone containers
    draw.rounded_rectangle((225, 92, 1092, 332), radius=12, fill=PANEL_L4, outline=CYAN_DIM, width=2)
    draw.text((242, 102), "TASKS 1 & 2 — REGIONAL L4 PASSTHROUGH NETWORK LB (us-west1)", fill=CYAN, font=fonts["zone"])

    draw.rounded_rectangle((225, 348, 1092, 598), radius=12, fill=PANEL_L7, outline=EMERALD_DIM, width=2)
    draw.text((242, 358), "TASK 3 — GLOBAL L7 EXTERNAL HTTP APPLICATION LB (GFE / MIG)", fill=EMERALD, font=fonts["zone"])

    # Connector paths
    l4_main = [(188, 200), (268, 200), (438, 200), (605, 200)]
    l4_fan = [
        [(745, 200), (815, 148), (868, 148)],
        [(745, 200), (868, 200)],
        [(745, 200), (815, 252), (868, 252)],
    ]
    l4_hc_path = [(505, 272), (505, 232)]

    l7_main = [(188, 446), (255, 446), (415, 446), (572, 446), (700, 446)]
    l7_fan = [
        [(808, 446), (842, 434), (875, 434)],
        [(808, 446), (842, 494), (875, 494)],
    ]
    l7_probe_path = [(188, 550), (754, 550), (754, 482)]

    draw.line(l4_main, fill=CYAN_DIM, width=3)
    for path in l4_fan:
        draw.line(path, fill=CYAN_DIM, width=2)
    draw.line(l4_hc_path, fill=PURPLE, width=2)

    draw.line(l7_main, fill=EMERALD_DIM, width=3)
    for path in l7_fan:
        draw.line(path, fill=EMERALD_DIM, width=2)
    draw.line(l7_probe_path, fill=PURPLE, width=2)

    # Left-side external actors
    draw_box(draw, (28, 162, 188, 238), CARD_DARK, CYAN if phase == 0 else BORDER_MUTED,
             "Internet Client", ["curl http://NLB_IP", "Client IP preserved"], fonts["card"], fonts["sub"])
    draw_box(draw, (28, 408, 188, 484), CARD_DARK, EMERALD if phase == 2 else BORDER_MUTED,
             "Internet Client", ["GET http://HTTP_IP/", "TCP ends at GFE"], fonts["card"], fonts["sub"])
    draw_box(draw, (28, 514, 188, 586), CARD_HC, PURPLE if phase == 3 else BORDER_MUTED,
             "Google Probers", ["130.211.0.0/22", "35.191.0.0/16"], fonts["card"], fonts["sub"])

    # L4 Nodes
    draw_box(draw, (268, 166, 415, 234), CARD_L4, CYAN, "Forwarding Rule", ["www-rule :80", "network-lb-ip-1"], fonts["card"], fonts["sub"])
    draw_box(draw, (438, 166, 575, 234), CARD_L4, CYAN, "Target Pool", ["www-pool", "us-west1"], fonts["card"], fonts["sub"])
    draw_box(draw, (432, 270, 582, 318), CARD_HC, PURPLE, "Legacy HC", ["basic-check :80"], fonts["card"], fonts["sub"])
    draw_box(draw, (605, 166, 745, 234), CARD_FW, ORANGE, "VPC Firewall", ["www-firewall-...", "network-lb-tag"], fonts["card"], fonts["sub"])

    for idx, (y0, name) in enumerate([(124, "web1"), (176, "web2"), (228, "web3")]):
        active = phase == 0 and (frame_idx % 3 == idx)
        draw_box(draw, (868, y0, 1072, y0 + 46), CARD_VM, CYAN if active else INDIGO,
                 f"{name} (e2-small)", [f"Apache :80 -> {name}"], fonts["card"], fonts["sub"], width=2 if active else 1)

    # L7 Nodes
    draw_box(draw, (255, 412, 392, 480), CARD_L7, EMERALD, "Global IP & Rule", ["lb-ipv4-1 :80", "http-content-rule"], fonts["card"], fonts["sub"])
    draw_box(draw, (415, 412, 550, 480), CARD_L7, EMERALD, "GFE Proxy + Map", ["http-lb-proxy", "web-map-http"], fonts["card"], fonts["sub"])
    draw_box(draw, (572, 412, 680, 480), CARD_L7, EMERALD, "Backend Svc", ["port: http", "http-basic"], fonts["card"], fonts["sub"])
    draw_box(draw, (700, 412, 808, 480), CARD_FW, ORANGE, "HC Firewall", ["fw-allow-...", "allow-hc"], fonts["card"], fonts["sub"])

    draw.rounded_rectangle((858, 384, 1076, 582), radius=10, fill=(17, 24, 39), outline=INDIGO, width=1)
    draw.text((870, 390), "MIG: lb-backend-group", fill=(165, 180, 252), font=fonts["sub"])
    draw_box(draw, (875, 410, 1062, 458), CARD_VM, EMERALD if (phase == 2 and frame_idx % 2 == 0) else INDIGO,
             "lb-backend-group-xxxx", ["e2-medium · Apache :80"], fonts["card"], fonts["sub"])
    draw_box(draw, (875, 470, 1062, 518), CARD_VM, EMERALD if (phase == 2 and frame_idx % 2 == 1) else INDIGO,
             "lb-backend-group-yyyy", ["e2-medium · Apache :80"], fonts["card"], fonts["sub"])
    draw_box(draw, (875, 530, 1062, 574), CARD_DARK, BORDER_MUTED,
             "lb-backend-template", ["debian-12 startup script"], fonts["card"], fonts["sub"])

    # Continuous ambient packets + phase-highlighted packets
    t_loop = (frame_idx % 24) / 23.0
    draw_packet(draw, interp_polyline(l4_main, t_loop), CYAN, radius=6 if phase == 0 else 4)
    draw_packet(draw, interp_polyline(l4_fan[frame_idx % 3], (t_loop + 0.35) % 1.0), CYAN, radius=5 if phase == 0 else 4)
    draw_packet(draw, interp_polyline(l4_hc_path, phase_t if phase == 1 else t_loop), PURPLE, radius=6 if phase == 1 else 4)

    draw_packet(draw, interp_polyline(l7_main, (t_loop + 0.2) % 1.0), EMERALD, radius=6 if phase == 2 else 4)
    draw_packet(draw, interp_polyline(l7_fan[frame_idx % 2], (t_loop + 0.5) % 1.0), EMERALD, radius=5 if phase == 2 else 4)
    draw_packet(draw, interp_polyline(l7_probe_path, phase_t if phase == 3 else t_loop), PURPLE, radius=6 if phase == 3 else 4)

    return img


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    output_path = repo_root / "docs" / "packet-flow.gif"
    output_path.parent.mkdir(parents=True, exist_ok=True)

    fonts = {
        "h1": load_font(18, bold=True),
        "banner": load_font(13, bold=True),
        "zone": load_font(12, bold=True),
        "card": load_font(12, bold=True),
        "sub": load_font(10, bold=False),
    }

    frames = [render_frame(i, fonts) for i in range(NUM_FRAMES)]
    frames[0].save(
        output_path,
        save_all=True,
        append_images=frames[1:],
        optimize=True,
        duration=FRAME_DURATION_MS,
        loop=0,
    )
    print(f"Generated animated GIF: {output_path} ({len(frames)} frames)")


if __name__ == "__main__":
    main()
