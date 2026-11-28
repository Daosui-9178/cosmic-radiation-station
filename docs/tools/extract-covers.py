"""从 MP3 的 ID3 标签中提取内嵌封面，保存到 public/music/covers/

用法（项目根目录下执行）：
    python docs/tools/extract-covers.py

规则：
- 扫描 public/music/*.mp3
- 每首歌提取第一张内嵌封面（JPEG / PNG）
- 缩放到最长边 640px，保存为 JPEG：public/music/covers/<同名>.jpg
- 已存在同名封面时默认跳过，加 --force 可覆盖
"""

import io
import os
import sys

from PIL import Image

JPEG_MAGIC = b"\xff\xd8\xff"
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"


def read_apic_payloads(path):
    with open(path, "rb") as handle:
        data = handle.read(4 * 1024 * 1024)
    if data[:3] != b"ID3":
        return []

    major = data[3]
    size = ((data[6] & 0x7F) << 21) | ((data[7] & 0x7F) << 14) | ((data[8] & 0x7F) << 7) | (data[9] & 0x7F)
    end = min(10 + size, len(data))
    pos = 10
    frames = []

    while pos + 10 <= end:
        fid = data[pos:pos + 4]
        if fid == b"\x00\x00\x00\x00":
            break

        raw = data[pos + 4:pos + 8]
        if major >= 4:
            fsize = ((raw[0] & 0x7F) << 21) | ((raw[1] & 0x7F) << 14) | ((raw[2] & 0x7F) << 7) | (raw[3] & 0x7F)
        else:
            fsize = int.from_bytes(raw, "big")

        if fsize <= 0 or pos + 10 + fsize > len(data):
            break

        if fid == b"APIC":
            frames.append(data[pos + 10:pos + 10 + fsize])
        pos += 10 + fsize

    return frames


def pick_image(payload):
    hits = [i for i in (payload.find(JPEG_MAGIC), payload.find(PNG_MAGIC)) if i >= 0]
    if not hits:
        return None
    return payload[min(hits):]


def save_cover(raw, out_path, max_side=640, quality=88):
    img = Image.open(io.BytesIO(raw)).convert("RGB")
    width, height = img.size
    if max(width, height) > max_side:
        ratio = max_side / max(width, height)
        img = img.resize((int(width * ratio), int(height * ratio)), Image.LANCZOS)
    img.save(out_path, "JPEG", quality=quality, optimize=True)
    return img.size


def main():
    force = "--force" in sys.argv
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    music_dir = os.path.join(root, "public", "music")
    covers_dir = os.path.join(music_dir, "covers")
    os.makedirs(covers_dir, exist_ok=True)

    mp3s = sorted(f for f in os.listdir(music_dir) if f.lower().endswith(".mp3"))
    if not mp3s:
        print("public/music/ 下没有 mp3 文件")
        return

    for name in mp3s:
        out_path = os.path.join(covers_dir, os.path.splitext(name)[0] + ".jpg")
        if os.path.exists(out_path) and not force:
            print(f"跳过（已存在）: {name}")
            continue

        frames = read_apic_payloads(os.path.join(music_dir, name))
        raw = next((img for img in (pick_image(p) for p in frames) if img), None)
        if not raw:
            print(f"没有封面: {name}")
            continue

        size = save_cover(raw, out_path)
        kb = round(os.path.getsize(out_path) / 1024, 1)
        print(f"{name} → covers/{os.path.basename(out_path)}  {size[0]}x{size[1]}  {kb} KB")

    print("完成。记得在 playlist.json 里给对应曲目加上 cover 字段。")


if __name__ == "__main__":
    main()
