"""Short clips: a server-side check, then a lossless remux with metadata removed.

The phone compresses before uploading, but the server never trusts that. It probes the file
with ffprobe (real duration, codecs, size), refuses anything over the limits, then remuxes
with ffmpeg (``-c copy``, so no costly re-encode) to drop all metadata, including GPS tags,
and to put the index at the front so playback starts quickly. A poster frame is made for
the thumbnail. If ffmpeg/ffprobe are not installed, videos are switched off rather than
accepted unchecked.
"""
import json
import os
import shutil
import subprocess
import tempfile
from dataclasses import dataclass

MAX_VIDEO_BYTES = 25 * 1024 * 1024
MAX_SECONDS = 20.5          # the phone caps at 20 s; a little slack for rounding
MAX_SIDE = 1920
VIDEO_CODECS = {'h264', 'hevc', 'vp9', 'av1'}
AUDIO_CODECS = {'aac', 'mp3', 'opus', 'vorbis'}
CONTAINERS = ('mov', 'mp4', 'm4a', '3gp', '3g2', 'mj2', 'matroska', 'webm')
TIMEOUT = 60


class BadVideo(ValueError):
    pass


class VideoUnavailable(RuntimeError):
    pass


@dataclass
class ProcessedVideo:
    video: bytes
    poster: bytes
    width: int
    height: int
    seconds: float


def available():
    return bool(shutil.which('ffmpeg') and shutil.which('ffprobe'))


def _run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, timeout=TIMEOUT, check=True)
    except subprocess.TimeoutExpired:
        raise BadVideo('That video took too long to check.')
    except subprocess.CalledProcessError:
        raise BadVideo('That file is not a usable video.')


def process_video(data):
    if not available():
        raise VideoUnavailable('Videos are not enabled on this server.')
    if len(data) > MAX_VIDEO_BYTES:
        raise BadVideo('That video is too large (25 MB at most).')
    with tempfile.TemporaryDirectory() as tmp:
        src = os.path.join(tmp, 'in')
        out = os.path.join(tmp, 'out.mp4')
        poster = os.path.join(tmp, 'poster.jpg')
        with open(src, 'wb') as f:
            f.write(data)
        probe = json.loads(_run([
            'ffprobe', '-v', 'error', '-print_format', 'json', '-show_format', '-show_streams', src,
        ]).stdout or '{}')
        streams = probe.get('streams', [])
        fmt = probe.get('format', {})
        if not any(n in fmt.get('format_name', '') for n in CONTAINERS):
            raise BadVideo('Use an MP4, MOV or WebM video.')
        videos = [s for s in streams if s.get('codec_type') == 'video'
                  and not s.get('disposition', {}).get('attached_pic')]
        if len(videos) != 1:
            raise BadVideo('That file is not a usable video.')
        v = videos[0]
        if v.get('codec_name') not in VIDEO_CODECS:
            raise BadVideo('That video format is not supported.')
        for s in streams:
            if s.get('codec_type') == 'audio' and s.get('codec_name') not in AUDIO_CODECS:
                raise BadVideo('That video format is not supported.')
            if s.get('codec_type') not in ('video', 'audio'):
                continue
        try:
            seconds = float(fmt.get('duration') or v.get('duration') or 0)
        except (TypeError, ValueError):
            seconds = 0
        width, height = int(v.get('width') or 0), int(v.get('height') or 0)
        if seconds <= 0:
            raise BadVideo('That file is not a usable video.')
        if seconds > MAX_SECONDS:
            raise BadVideo('Videos can be 20 seconds at most.')
        if not width or not height or max(width, height) > MAX_SIDE:
            raise BadVideo('That video is too large in size (1920 px at most).')
        # Remux without re-encoding: removes every metadata tag; web-friendly layout.
        _run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-map', '0:v:0', '-map', '0:a:0?',
              '-c', 'copy', '-map_metadata', '-1', '-map_chapters', '-1',
              '-movflags', '+faststart', '-f', 'mp4', out])
        _run(['ffmpeg', '-v', 'error', '-y', '-ss', str(min(1.0, seconds / 2)), '-i', out,
              '-frames:v', '1', '-vf', 'scale=400:-2', '-q:v', '4', poster])
        with open(out, 'rb') as f:
            clean = f.read()
        with open(poster, 'rb') as f:
            thumb = f.read()
    if len(clean) > MAX_VIDEO_BYTES:
        raise BadVideo('That video is too large (25 MB at most).')
    return ProcessedVideo(clean, thumb, width, height, seconds)
