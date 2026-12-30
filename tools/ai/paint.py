"""얼굴 그림을 그린다: FLUX.2 klein 4B(Apache 2.0), 그래픽 카드 없이 CPU만으로 한 장에 약 40초(네 코어 · AMX).

    python paint.py order 주문.json [인물…]          portraits.py의 LOOK과 guest_faces.json에서 주문을 만든다(안 적으면 새 사람 모두)
    python paint.py 모델폴더 주문.json 나올폴더       그린다. 이미 있는 그림은 건너뛰니 끊겨도 다시 돌리면 된다

주문 한 줄: {"id", "seed", "prompt"[, "w", "h", "steps", "ref": 본으로 삼을 그림]} — alt_jobs.py가 만든 jobs.json도 그대로 받는다.
글을 읽는 모델과 그리는 모델을 차례로 올려 기억 공간 15GB 안에서 돈다. 받는 법은 README.md 「얼굴을 새로 그릴 때」.
"""
import gc
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))


def order(out, who):
    sys.path.insert(0, HERE)
    import portraits as P
    g = json.load(open(os.path.join(HERE, "guest_faces.json"), encoding="utf-8"))
    jobs = []
    for cid in who or g["faces"]:
        if cid in g["faces"]:
            seed, text = g["faces"][cid]
            prompt = P.STYLE_A + text + "." + g["clothes"] + P.STYLE_B2
        else:
            seed, prompt = P.LOOK[cid][0], P.prompt(cid)
        jobs.append({"id": cid, "seed": seed, "prompt": prompt, "w": 640, "h": 832, "steps": 4})
    json.dump(jobs, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("주문", len(jobs))


def paint(model, order_file, out):
    import torch
    from diffusers import Flux2KleinPipeline
    from PIL import Image
    os.makedirs(out, exist_ok=True)
    torch.set_num_threads(os.cpu_count())
    jobs = [j for j in json.load(open(order_file, encoding="utf-8")) if not os.path.exists(f"{out}/{j['id']}.png")]
    p = Flux2KleinPipeline.from_pretrained(model, transformer=None, vae=None, torch_dtype=torch.bfloat16)
    emb, seen = {}, {}
    with torch.no_grad():
        for j in jobs:                                # 같은 글(눈 감은 얼굴의 주문)은 한 번만 읽는다
            if j["prompt"] not in seen:
                seen[j["prompt"]] = p.encode_prompt(prompt=j["prompt"], device="cpu", num_images_per_prompt=1)[0].clone()
            emb[j["id"]] = seen[j["prompt"]]
    del p
    gc.collect()
    p = Flux2KleinPipeline.from_pretrained(model, text_encoder=None, tokenizer=None, torch_dtype=torch.bfloat16)
    for j in jobs:
        t = time.time()
        kw = {"image": Image.open(j["ref"]).convert("RGB")} if j.get("ref") else {}
        with torch.no_grad():
            im = p(prompt_embeds=emb[j["id"]], width=j.get("w", 640), height=j.get("h", 832), num_inference_steps=j.get("steps", 4),
                   guidance_scale=1.0, generator=torch.Generator("cpu").manual_seed(j["seed"]), **kw).images[0]
        im.save(f"{out}/{j['id']}.png")
        print(j["id"], round(time.time() - t, 1), "초", flush=True)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "order":
        order(sys.argv[2], sys.argv[3:])
    else:
        paint(*sys.argv[1:4])
