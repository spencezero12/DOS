"""Optional desktop helper for DOS. Requires Pillow, never contacts the network."""
import argparse
import io
from pathlib import Path
from PIL import Image, ImageOps

def prepare(source, target, cols=51, lines=19):
    if not 1 <= cols <= 340 or not 1 <= lines <= 180:
        raise ValueError("Use the cell dimensions reported by DOS")
    with Image.open(source) as img:
        oriented = ImageOps.exif_transpose(img)
        image = oriented.convert("RGBA")
        canvas = Image.new("RGB", image.size)
        canvas.paste(image, mask=image.getchannel("A"))
        canvas.thumbnail((cols*4, lines*6), Image.Resampling.LANCZOS)
        while True:
            data = io.BytesIO()
            canvas.save(data, "PNG", optimize=True)
            if data.tell() <= 524288 and canvas.width * canvas.height <= 1048576:
                break
            canvas.thumbnail((max(1,canvas.width*3//4), max(1,canvas.height*3//4)), Image.Resampling.LANCZOS)
    with Path(target).open("xb") as f:
        f.write(data.getvalue())
    return canvas.size

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source")
    parser.add_argument("target")
    parser.add_argument("--cols", type=int, default=51)
    parser.add_argument("--lines", type=int, default=19)
    args = parser.parse_args()
    print(prepare(args.source,args.target,args.cols,args.lines))
