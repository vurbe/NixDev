"""Search NixOS options by meaning. Called by bin/lookup through nix/lookup.nix.

lookup.py <model> index <options.json> <index directory>
lookup.py <model> query <index directory> <how many>     (the text on stdin)
lookup.py <model> devices

`index` reuses the vectors of every option whose text has not changed, so only
the first one takes minutes. `query` prints JSON.
"""

import json
import os
import sys
import time

import numpy as np
import openvino as ov
from tokenizers import Tokenizer

ORDER = ("NPU", "GPU", "CPU")
# What bge was trained to see in front of a question (never in front of a text).
ASK = "Represent this sentence for searching relevant passages: "


class Embedder:
    """The model on the best device that will take it, `size` tokens a text.

    The NPU only runs fixed shapes, so every text is padded to `size`.
    """

    def __init__(self, model, size):
        self.size = size
        self.tokenizer = Tokenizer.from_file(f"{model}/tokenizer.json")
        self.tokenizer.enable_truncation(size)
        self.tokenizer.no_padding()
        core = ov.Core()
        net = core.read_model(f"{model}/openvino_model.xml")
        net.reshape({i.get_any_name(): [1, size] for i in net.inputs})
        wanted = os.environ.get("NIXDEV_LOOKUP_DEVICE")
        for device in (wanted,) if wanted else ORDER:
            try:
                self.net = core.compile_model(net, device, {"PERFORMANCE_HINT": "THROUGHPUT"})
                self.device = device
                return
            except RuntimeError as error:
                print(f"lookup: {device}: {str(error).strip().splitlines()[-1]}", file=sys.stderr)
        sys.exit("lookup: no device can run the model")

    def __call__(self, texts):
        out = np.zeros((len(texts), self.net.outputs[0].partial_shape[-1].get_length()), np.float32)

        def done(request, i):
            # bge's sentence vector is that of the first token.
            vector = request.get_output_tensor(0).data[0, 0].astype(np.float32)
            out[i] = vector / np.linalg.norm(vector)

        queue = ov.AsyncInferQueue(self.net, self.net.get_property("OPTIMAL_NUMBER_OF_INFER_REQUESTS"))
        queue.set_callback(done)
        for i, code in enumerate(self.tokenizer.encode_batch(texts)):
            ids = np.zeros((1, self.size), np.int64)
            mask = np.zeros_like(ids)
            ids[0, : len(code.ids)] = code.ids
            mask[0, : len(code.ids)] = 1
            queue.start_async({"input_ids": ids, "attention_mask": mask, "token_type_ids": np.zeros_like(ids)}, i)
        queue.wait_all()
        return out


def shown(value):
    """An option's default, description or example as plain text."""
    if isinstance(value, dict):
        value = value.get("text", "")
    return " ".join(str(value or "").split())


def load(directory):
    try:
        with open(f"{directory}/options.json") as file:
            return json.load(file), np.load(f"{directory}/vectors.npy")
    except FileNotFoundError:
        return [], np.zeros((0, 768), np.float16)


def index(model, source, directory):
    with open(source) as file:
        options = json.load(file)
    entries = [
        {
            "name": name,
            "type": option.get("type", ""),
            "default": shown(option.get("default"))[:200],
            "description": shown(option.get("description")),
        }
        for name, option in options.items()
    ]
    text = lambda e: f"{e['name']}: {e['description']}"
    old, old_vectors = load(directory)
    have = {text(e): i for i, e in enumerate(old)}
    missing = [i for i, e in enumerate(entries) if text(e) not in have]
    vectors = np.zeros((len(entries), 768), np.float16)
    for i, entry in enumerate(entries):
        if text(entry) in have:
            vectors[i] = old_vectors[have[text(entry)]]
    if missing:
        embed = Embedder(model, 128)
        print(f"lookup: reading {len(missing)} options on the {embed.device}", file=sys.stderr)
        began = time.time()
        vectors[missing] = embed([text(entries[i]) for i in missing])
        print(f"lookup: done in {time.time() - began:.0f} s", file=sys.stderr)
    os.makedirs(directory, exist_ok=True)
    np.save(f"{directory}/vectors.new.npy", vectors)
    with open(f"{directory}/options.new.json", "w") as file:
        json.dump(entries, file)
    os.replace(f"{directory}/vectors.new.npy", f"{directory}/vectors.npy")
    os.replace(f"{directory}/options.new.json", f"{directory}/options.json")


def query(model, directory, count):
    entries, vectors = load(directory)
    question = " ".join(sys.stdin.read().split())
    score = vectors.astype(np.float32) @ Embedder(model, 256)([ASK + question])[0]
    # An option named outright comes first, whatever the model thinks of it.
    for i, entry in enumerate(entries):
        if len(entry["name"]) > 8 and entry["name"] in question:
            score[i] += 1
    best = np.argsort(-score)[:count]
    found = [{**entries[i], "score": round(float(score[i]) * 100)} for i in best]
    json.dump({"options": found}, sys.stdout)
    print()


if __name__ == "__main__":
    _, model, command, *rest = sys.argv
    if command == "index":
        index(model, *rest)
    elif command == "query":
        query(model, rest[0], int(rest[1]))
    elif command == "devices":
        core = ov.Core()
        for device in core.available_devices:
            print(f"{device}\t{core.get_property(device, 'FULL_DEVICE_NAME')}")
    else:
        sys.exit(__doc__)
