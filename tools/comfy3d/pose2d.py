"""2D body and hand joints for a front render, with DWPose on ComfyUI.

    python tools/comfy3d/pose2d.py front.png out.json
    python tools/comfy3d/pose2d.py --from-prompt <prompt_id> out.json   # collect an earlier run

Writes the first detected person as pixel coordinates:
{"size": [w, h], "body": [[x, y, conf] x 18], "left_hand": [... x 21], "right_hand": [... x 21]}
Body order is OpenPose COCO-18 (0 nose, 1 neck, 2-4 right arm, 5-7 left arm, 8-10 right leg,
11-13 left leg, 14-17 eyes and ears). "right" is the character's right, on the image's left.
"""

import argparse
import json
import sys
import urllib.parse
from pathlib import Path

import comfy_client as cc


def triples(flat, w, h):
    pts = [flat[i:i + 3] for i in range(0, len(flat or []), 3)]
    # controlnet_aux emits pixels; some versions emit 0-1. Scale those up.
    if pts and max(max(p[0], p[1]) for p in pts) <= 1.0:
        pts = [[p[0] * w, p[1] * h, p[2]] for p in pts]
    return pts


def frames_from(server, hist):
    """DWPose keypoints from a history entry: the node's UI JSON when it ran, else the saved file."""
    raw = hist["outputs"].get("2", {}).get("openpose_json")
    if raw:
        return json.loads(raw[0])
    for f in cc.output_files(hist):
        if f["filename"].endswith(".json"):
            q = urllib.parse.urlencode({"filename": f["filename"], "subfolder": f.get("subfolder", ""), "type": "output"})
            return json.loads(cc.http(server, f"/view?{q}"))
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image", nargs="?", type=Path)
    ap.add_argument("out", type=Path)
    ap.add_argument("--from-prompt")
    ap.add_argument("--server", default=cc.DEFAULT_SERVER)
    a = ap.parse_args()
    server = a.server

    if a.from_prompt:
        hist = json.loads(cc.http(server, f"/history/{a.from_prompt}")).get(a.from_prompt)
    else:
        name = cc.upload(server, a.image, "trellis")
        prompt = {
            "1": {"class_type": "LoadImage", "inputs": {"image": name}},
            "2": {"class_type": "DWPreprocessor", "inputs": {
                "image": ["1", 0], "detect_hand": "enable", "detect_body": "enable", "detect_face": "disable",
                # No person detector: the render holds one centred character, and YOLOX
                # rejected a stylised one with a head a quarter of its height.
                "resolution": 1024, "bbox_detector": "None",
                "pose_estimator": "dw-ll_ucoco_384_bs5.torchscript.pt", "scale_stick_for_xinsr_cn": "disable"}},
            "3": {"class_type": "SaveImage", "inputs": {"images": ["2", 0], "filename_prefix": "trellis_pose/" + a.image.stem}},
            "4": {"class_type": "SavePoseKpsAsJsonFile", "inputs": {"pose_kps": ["2", 1], "filename_prefix": "trellis_pose/" + a.image.stem}},
        }
        hist = cc.run(server, prompt, timeout=900)
    if hist is None:
        return 1
    frame = frames_from(server, hist)
    if frame is None:
        print("no keypoints in outputs:", {k: list(v) for k, v in hist["outputs"].items()}, file=sys.stderr)
        return 2
    frame = frame[0] if isinstance(frame, list) else frame
    w, h = frame.get("canvas_width"), frame.get("canvas_height")
    people = frame.get("people") or []
    if not people:
        print("no person detected", file=sys.stderr)
        return 3
    p = people[0]
    result = {"size": [w, h],
              "body": triples(p.get("pose_keypoints_2d"), w, h),
              "left_hand": triples(p.get("hand_left_keypoints_2d"), w, h),
              "right_hand": triples(p.get("hand_right_keypoints_2d"), w, h)}
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(json.dumps(result, indent=1))
    for f in cc.output_files(hist, {"3"}):
        cc.download(server, f, a.out.parent)
    print("POSE people", len(people), "body points", sum(1 for q in result["body"] if q[2] > 0.3),
          "hands", len(result["left_hand"]), len(result["right_hand"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
