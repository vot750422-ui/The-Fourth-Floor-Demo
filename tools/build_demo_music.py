#!/usr/bin/env python3
"""Build local academic Mixkit music OGG loops for The Fourth Floor Demo.

Outputs (gitignored in public repo, kept locally for Do an 2 build):
  1. assets/audio/music/music_title_classical_7.ogg
     - Source: mixkit-classical-7-714.mp3 ("Classical 7" by Jonny S.)
     - Trim head 0.680s (first note 0.743s), tail 153.000s (post resolving chord decay),
       fold final 1.000s cosine-faded onto initial 1.000s -> seamless 151.320s loop @ -18.0 LUFS.
  2. assets/audio/music/music_store_sweet_september_loop.ogg
     - Source: mixkit-sweet-september-282.mp3 ("Sweet September" by Arulo)
     - Cut exact circled 4-bar intro 0.000s..12.560s (70ms before 12.63s drum drop -> ZERO drums),
       ceiling-speaker EQ (HPF 240Hz, LPF 5200Hz, +2dB @ 1.35kHz, 80/20 stereo narrow),
       6ms head ramp, 120ms tail cosine fade, 72ms rhythmic tail pad -> exact 12.632s (76 BPM 4-bar loop) @ -18.0 LUFS.
"""

from __future__ import annotations

import json
import math
import os
import re
import subprocess
import wave
import numpy as np

SR = 44100
CH = 2
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
RAW_DIR = os.environ.get("T4F_RAW_AUDIO_DIR", r"F:\TheFourthFloor\sounds_v5_raw")
OUT_MUSIC_DIR = os.path.join(REPO_ROOT, "assets", "audio", "music")
QA_DIR = os.environ.get("T4F_NHAC_QA_DIR", "")

SRC_CLASSICAL = os.path.join(RAW_DIR, "mixkit-classical-7-714.mp3")
SRC_SWEET_SEP = os.path.join(RAW_DIR, "mixkit-sweet-september-282.mp3")

OUT_CLASSICAL = os.path.join(OUT_MUSIC_DIR, "music_title_classical_7.ogg")
OUT_SWEET_SEP = os.path.join(OUT_MUSIC_DIR, "music_store_sweet_september_loop.ogg")


def _decode_f32(path: str, af: str | None = None, ss: float | None = None, dur: float | None = None) -> np.ndarray:
    cmd = ["ffmpeg", "-v", "error"]
    if ss is not None:
        cmd += ["-ss", f"{ss:.6f}"]
    if dur is not None:
        cmd += ["-t", f"{dur:.6f}"]
    cmd += ["-i", path]
    if af:
        cmd += ["-af", af]
    cmd += ["-ac", str(CH), "-ar", str(SR), "-f", "f32le", "-"]
    raw = subprocess.run(cmd, check=True, capture_output=True).stdout
    arr = np.frombuffer(raw, dtype=np.float32).reshape(-1, CH).copy()
    return arr


def _write_wav_f32(path: str, samples: np.ndarray) -> None:
    pcm16 = np.clip(np.rint(samples * 32767.0), -32768, 32767).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(CH)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm16.tobytes())


def _measure_loudness(wav_path: str, target_i: float = -18.0, target_tp: float = -2.0, lra: float = 11.0) -> dict:
    cmd = [
        "ffmpeg", "-v", "info", "-i", wav_path,
        "-af", f"loudnorm=I={target_i}:TP={target_tp}:LRA={lra}:print_format=json",
        "-f", "null", "-",
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    m = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", res.stderr, re.DOTALL)
    if not m:
        raise RuntimeError(f"Failed to parse loudnorm stats:\n{res.stderr}")
    return json.loads(m.group(0))


def _encode_normalized_ogg(tmp_wav: str, out_ogg: str, target_i: float = -18.0, target_tp: float = -2.0, lra: float = 11.0) -> dict:
    stats = _measure_loudness(tmp_wav, target_i, target_tp, lra)
    af = (
        f"loudnorm=I={target_i}:TP={target_tp}:LRA={lra}:linear=true:"
        f"measured_I={stats['input_i']}:measured_TP={stats['input_tp']}:"
        f"measured_LRA={stats['input_lra']}:measured_thresh={stats['input_thresh']}:"
        f"offset={stats['target_offset']}"
    )
    subprocess.run(
        [
            "ffmpeg", "-y", "-v", "error", "-i", tmp_wav,
            "-af", af,
            "-c:a", "libvorbis", "-q:a", "5", "-ar", str(SR), "-ac", str(CH),
            out_ogg,
        ],
        check=True,
    )
    final_stats = _measure_loudness(out_ogg, target_i, target_tp, lra)
    return {
        "input_i": stats["input_i"],
        "output_i": final_stats["input_i"],
        "output_tp": final_stats["input_tp"],
        "output_lra": final_stats["input_lra"],
    }


def _probe_duration(path: str) -> float:
    res = subprocess.run(
        ["ffprobe", "-v", "quiet", "-print_format", "json", "-show_format", path],
        check=True, capture_output=True, text=True,
    )
    return float(json.loads(res.stdout)["format"]["duration"])


def build_classical_7(work_dir: str) -> None:
    print("Building Title track: music_title_classical_7.ogg ...")
    if not os.path.exists(SRC_CLASSICAL):
        raise FileNotFoundError(SRC_CLASSICAL)

    start_cut = 0.680
    end_cut = 153.000
    overlap_sec = 1.000

    samples = _decode_f32(SRC_CLASSICAL, ss=start_cut, dur=(end_cut - start_cut))
    n_ov = int(round(overlap_sec * SR))
    body = samples[:-n_ov].copy()
    tail = samples[-n_ov:].copy()

    # Cosine fade-out of the final 1.0s tail summed seamlessly over the 0.680s..1.680s opening
    t = np.linspace(0.0, math.pi, n_ov, dtype=np.float32)[:, None]
    fade_out = 0.5 * (1.0 + np.cos(t))
    body[:n_ov] += tail * fade_out

    # 8ms de-click guard at wrap boundary (very slight micro-ramp if non-zero)
    micro = int(0.006 * SR)
    ramp = np.linspace(0.0, 1.0, micro, dtype=np.float32)[:, None]
    body[:micro] *= ramp
    body[-micro:] *= ramp[::-1]

    tmp_wav = os.path.join(work_dir, "_tmp_classical7.wav")
    _write_wav_f32(tmp_wav, body)
    norm_info = _encode_normalized_ogg(tmp_wav, OUT_CLASSICAL, target_i=-18.0, target_tp=-2.0, lra=11.0)
    os.remove(tmp_wav)

    dur = _probe_duration(OUT_CLASSICAL)
    sz = os.path.getsize(OUT_CLASSICAL)
    print(
        f"  Cuts: {start_cut:.3f}s -> {end_cut:.3f}s (1.000s crossfade wrap) | "
        f"Export: {dur:.3f}s, {sz} bytes | LUFS {norm_info['input_i']} -> {norm_info['output_i']} "
        f"(TP={norm_info['output_tp']} dBTP)"
    )

    if QA_DIR:
        dec = _decode_f32(OUT_CLASSICAL)
        n5 = 5 * SR
        seam = np.vstack([dec[-n5:], dec[:n5]])
        seam_path = os.path.join(QA_DIR, "verify_classical7_seam.wav")
        _write_wav_f32(seam_path, seam)
        print(f"  QA Seam WAV: {seam_path} ({len(seam)/SR:.2f}s)")


def build_sweet_september(work_dir: str) -> None:
    print("Building Store Speaker track: music_store_sweet_september_loop.ogg ...")
    if not os.path.exists(SRC_SWEET_SEP):
        raise FileNotFoundError(SRC_SWEET_SEP)

    # Exact circled 4-bar intro: 0.000s..12.560s (70ms clear before 12.63s boom-bap drum drop!)
    # Apply ceiling-speaker EQ cleanly BEFORE trimming tail to prevent IIR drum bleed.
    cut_end = 12.560
    pad_end = 0.072  # preserves exact 12.632s (4 bars @ 76.0 BPM) rhythmic wrap
    fade_ms = 120

    eq_filter = (
        "highpass=f=240:poles=2,"
        "lowpass=f=5200:poles=2,"
        "equalizer=f=1350:t=q:w=1.2:g=2.0,"
        "pan=stereo|c0=0.80*c0+0.20*c1|c1=0.20*c0+0.80*c1"
    )
    samples = _decode_f32(SRC_SWEET_SEP, af=eq_filter, ss=0.0, dur=cut_end)

    # 6ms head de-click & 120ms cosine tail fade
    n_head = int(0.006 * SR)
    samples[:n_head] *= np.linspace(0.0, 1.0, n_head, dtype=np.float32)[:, None]

    n_fade = int((fade_ms / 1000.0) * SR)
    t = np.linspace(0.0, math.pi, n_fade, dtype=np.float32)[:, None]
    samples[-n_fade:] *= 0.5 * (1.0 + np.cos(t))

    # Zero-pad 72ms to align exact 4-bar cycle (12.632s)
    n_pad = int(round(pad_end * SR))
    full_loop = np.vstack([samples, np.zeros((n_pad, CH), dtype=np.float32)])

    tmp_wav = os.path.join(work_dir, "_tmp_sweet_sep.wav")
    _write_wav_f32(tmp_wav, full_loop)
    norm_info = _encode_normalized_ogg(tmp_wav, OUT_SWEET_SEP, target_i=-18.0, target_tp=-2.0, lra=9.0)
    os.remove(tmp_wav)

    dur = _probe_duration(OUT_SWEET_SEP)
    sz = os.path.getsize(OUT_SWEET_SEP)
    print(
        f"  Cuts: 0.000s -> {cut_end:.3f}s (120ms cosine fade + 72ms bar pad -> {dur:.3f}s) | "
        f"EQ: HPF 240Hz / LPF 5200Hz / +2dB@1.35kHz / 80-20 narrow | "
        f"Size: {sz} bytes | LUFS {norm_info['input_i']} -> {norm_info['output_i']} (TP={norm_info['output_tp']} dBTP)"
    )

    if QA_DIR:
        dec = _decode_f32(OUT_SWEET_SEP)
        two_loops = np.vstack([dec, dec])
        seam_path = os.path.join(QA_DIR, "verify_sweet_sep_2loops.wav")
        _write_wav_f32(seam_path, two_loops)
        print(f"  QA 2-Loop WAV: {seam_path} ({len(two_loops)/SR:.2f}s)")


def main() -> None:
    os.makedirs(OUT_MUSIC_DIR, exist_ok=True)
    if QA_DIR:
        os.makedirs(QA_DIR, exist_ok=True)
    work_dir = QA_DIR if QA_DIR else OUT_MUSIC_DIR
    build_classical_7(work_dir)
    build_sweet_september(work_dir)


if __name__ == "__main__":
    main()
