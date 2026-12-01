"""Generates the music tracks in music_jobs.json with ACE-Step 1.5 through the local ComfyUI.

Saves FLAC from ComfyUI, then (with --encode, run under ComfyUI's own Python, which has
PyAV) encodes MP3 into assets/audio/music/. Usage, from the project root:
  python tools/comfy/gen_music.py generate [track_id ...]
  <comfy venv python> -I tools/comfy/gen_music.py encode [track_id ...]
  python tools/comfy/gen_music.py candidates <track_id> --seeds=1,2,3   (build/raw_audio/cand_<id>_<seed>.flac)
To adopt a candidate: set its seed in music_jobs.json, copy it over build/raw_audio/<id>.flac, run encode.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW_DIR = os.path.join(ROOT, "build", "raw_audio")
OUT_DIR = os.path.join(ROOT, "assets", "audio", "music")


def load_jobs():
    with open(os.path.join(HERE, "music_jobs.json"), encoding="utf-8") as f:
        return json.load(f)


def graph(jobs, track):
    seconds = float(jobs["seconds"])
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": jobs["model"]}},
        "2": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": jobs["shift"]}},
        "3": {"class_type": "TextEncodeAceStepAudio1.5", "inputs": {
            "clip": ["1", 1], "tags": track["tags"], "lyrics": jobs["lyrics"], "seed": track["seed"],
            "bpm": track["bpm"], "duration": seconds, "timesignature": "4", "language": "en",
            "keyscale": track["key"], "generate_audio_codes": True, "cfg_scale": 2.0,
            "temperature": 0.85, "top_p": 0.9, "top_k": 0, "min_p": 0.0}},
        "4": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["3", 0]}},
        "5": {"class_type": "EmptyAceStep1.5LatentAudio", "inputs": {"seconds": seconds, "batch_size": 1}},
        "6": {"class_type": "KSampler", "inputs": {
            "model": ["2", 0], "positive": ["3", 0], "negative": ["4", 0], "latent_image": ["5", 0],
            "seed": track["seed"], "steps": jobs["steps"], "cfg": jobs["cfg"],
            "sampler_name": jobs["sampler"], "scheduler": jobs["scheduler"], "denoise": 1.0}},
        "7": {"class_type": "VAEDecodeAudio", "inputs": {"samples": ["6", 0], "vae": ["1", 2]}},
        "8": {"class_type": "SaveAudioAdvanced", "inputs": {
            "audio": ["7", 0], "filename_prefix": "idle_scifi/music_" + track["id"], "format": "flac"}},
    }


def generate(only, seeds=None):
    """Renders tracks to build/raw_audio/<id>.flac, or with `seeds`, one candidate per seed
    to build/raw_audio/cand_<id>_<seed>.flac."""
    sys.path.insert(0, HERE)
    import comfy_client
    jobs = load_jobs()
    os.makedirs(RAW_DIR, exist_ok=True)
    open(os.path.join(RAW_DIR, ".gdignore"), "a").close()  # keep Godot from importing raw files
    for track in jobs["tracks"]:
        if only and track["id"] not in only:
            continue
        for seed in seeds or [None]:
            job = dict(track, seed=seed) if seed is not None else track
            name = track["id"] if seed is None else "cand_%s_%d" % (track["id"], seed)
            dest = os.path.join(RAW_DIR, name + ".flac")
            if seed is not None and os.path.exists(dest):
                continue
            print("generating", name, flush=True)
            outputs = comfy_client.wait(comfy_client.queue(graph(jobs, job)))
            files = comfy_client.output_files(outputs, "audio")
            if not files:
                raise RuntimeError("no audio output for " + name)
            comfy_client.download(files[0], dest)
            print("  saved", dest, os.path.getsize(dest), "bytes", flush=True)


RATE = 44100
SILENCE = 0.01          # about -40 dBFS
TARGET_RMS = 0.17       # every track at a similar loudness
PEAK_LIMIT = 0.97
FADE_IN_S = 0.03
FADE_OUT_S = 1.5
FRAME = 1152


def _decode(av, np, path):
    """Decodes to planar float32 stereo at RATE: shape (2, samples)."""
    resampler = av.AudioResampler(format="fltp", layout="stereo", rate=RATE)
    chunks = []
    with av.open(path) as inp:
        for frame in inp.decode(audio=0):
            for res in resampler.resample(frame):
                chunks.append(res.to_ndarray())
    for res in resampler.resample(None):
        chunks.append(res.to_ndarray())
    return np.concatenate(chunks, axis=1).astype(np.float32)


def _shape(np, audio):
    """Trims silence at both ends, matches loudness, and fades the edges."""
    level = np.abs(audio).max(axis=0)
    loud = np.nonzero(level > SILENCE)[0]
    audio = audio[:, loud[0]:loud[-1] + 1]
    rms = float(np.sqrt((audio ** 2).mean()))
    gain = min(TARGET_RMS / max(rms, 1e-6), PEAK_LIMIT / max(float(np.abs(audio).max()), 1e-6))
    audio = audio * gain
    fade_in = int(FADE_IN_S * RATE)
    fade_out = int(FADE_OUT_S * RATE)
    audio[:, :fade_in] *= np.linspace(0.0, 1.0, fade_in, dtype=np.float32)
    audio[:, -fade_out:] *= np.linspace(1.0, 0.0, fade_out, dtype=np.float32)
    return audio


def encode(only=None):
    import av  # Available in ComfyUI's Python environment.
    import numpy as np
    jobs = load_jobs()
    os.makedirs(OUT_DIR, exist_ok=True)
    for track in jobs["tracks"]:
        if only and track["id"] not in only:
            continue
        src = os.path.join(RAW_DIR, track["id"] + ".flac")
        if not os.path.exists(src):
            print("missing", src)
            continue
        audio = _shape(np, _decode(av, np, src))
        dest = os.path.join(OUT_DIR, track["id"] + ".mp3")
        with av.open(dest, "w", format="mp3") as out:
            stream = out.add_stream("libmp3lame", rate=RATE, layout="stereo")
            stream.bit_rate = jobs["mp3_bitrate"]
            for start in range(0, audio.shape[1], FRAME):
                frame = av.AudioFrame.from_ndarray(np.ascontiguousarray(audio[:, start:start + FRAME]), format="fltp", layout="stereo")
                frame.sample_rate = RATE
                for packet in stream.encode(frame):
                    out.mux(packet)
            for packet in stream.encode(None):
                out.mux(packet)
        print("encoded %s  %.1fs  %d bytes" % (dest, audio.shape[1] / RATE, os.path.getsize(dest)))


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else "generate"
    if command == "generate":
        generate(sys.argv[2:])
    elif command == "encode":
        encode(sys.argv[2:])
    elif command == "candidates":
        seed_args = [a for a in sys.argv[2:] if a.startswith("--seeds=")]
        seeds = [int(x) for x in seed_args[0].split("=", 1)[1].split(",")] if seed_args else [1, 2, 3]
        generate([a for a in sys.argv[2:] if not a.startswith("--")], seeds)
    else:
        print(__doc__)
