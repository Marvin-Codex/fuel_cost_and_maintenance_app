"""Turns an uploaded picture into safe, small files.

Every upload is decoded and re-encoded, which strips EXIF (so a photo never leaks where it
was taken), drops anything that is not really an image, and keeps storage small. The GPS
position in the EXIF is read first, only so the server can tell whether a photo was taken
at the place it is attached to.
"""
import io
from dataclasses import dataclass

from PIL import Image, ImageOps, UnidentifiedImageError

MAX_UPLOAD_BYTES = 12 * 1024 * 1024
MAX_PIXELS = 50_000_000
ALLOWED_FORMATS = {'JPEG', 'PNG', 'WEBP'}
FULL_SIDE = 1600
THUMB_SIDE = 400
AVATAR_SIDE = 256
QUALITY = 80

Image.MAX_IMAGE_PIXELS = MAX_PIXELS


class BadImage(ValueError):
    pass


@dataclass
class Processed:
    full: bytes
    thumb: bytes
    width: int
    height: int
    gps: tuple | None


def _gps(img):
    try:
        gps = img.getexif().get_ifd(0x8825)
        if not gps or 2 not in gps or 4 not in gps:
            return None

        def deg(v, ref):
            d = float(v[0]) + float(v[1]) / 60 + float(v[2]) / 3600
            return -d if ref in ('S', 'W') else d

        lat, lng = deg(gps[2], gps.get(1, 'N')), deg(gps[4], gps.get(3, 'E'))
        if -90 <= lat <= 90 and -180 <= lng <= 180 and (lat or lng):
            return lat, lng
    except Exception:
        return None
    return None


def _encode(img, side, *, square=False):
    img = img.copy()
    if square:
        img = ImageOps.fit(img, (side, side), Image.LANCZOS)
    else:
        img.thumbnail((side, side), Image.LANCZOS)
    if img.mode not in ('RGB', 'L'):
        img = img.convert('RGB')
    out = io.BytesIO()
    img.save(out, 'WEBP', quality=QUALITY, method=4)
    return out.getvalue(), img.size


def process_image(data, *, avatar=False):
    if len(data) > MAX_UPLOAD_BYTES:
        raise BadImage('That picture is too large (12 MB at most).')
    try:
        probe = Image.open(io.BytesIO(data))
        if probe.format not in ALLOWED_FORMATS:
            raise BadImage('Use a JPEG, PNG or WebP picture.')
        probe.verify()
        img = Image.open(io.BytesIO(data))
        gps = _gps(img)
        img = ImageOps.exif_transpose(img)
        img.load()
    except BadImage:
        raise
    except (UnidentifiedImageError, Image.DecompressionBombError, OSError, SyntaxError):
        raise BadImage('That file is not a usable picture.')
    if avatar:
        full, size = _encode(img, AVATAR_SIDE, square=True)
        return Processed(full, full, size[0], size[1], None)
    full, size = _encode(img, FULL_SIDE)
    thumb, _ = _encode(img, THUMB_SIDE)
    return Processed(full, thumb, size[0], size[1], gps)
