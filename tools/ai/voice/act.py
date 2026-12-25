"""연기 지시를 붙여 대사를 녹음한다(VoxCPM2): act.py 주문.json 나갈폴더 [묶음]

주문 한 줄 = {"id": 파일 이름, "text": 대사, "style": 연기 지시(영어), "ref": 본 목소리 wav(없으면 글로 적은 새 목소리), "seed": 씨앗,
             "prompt": 앞에 이어 말할 녹음 wav와 "ptext": 그 녹음의 글(있으면 그 감정과 숨을 그대로 이어서 말한다),
             "cfg": 지시를 따르는 세기(기본 2.0), "steps": 소리를 다듬는 걸음 수(기본 22 — 10걸음보다 자연스럽고 외침이 덜 새됨, 그만큼 더 걸림)}
이미 있는 파일은 건너뛴다. 길이가 비슷한 줄끼리 한 묶음으로 돌려 CPU에서도 한 줄씩보다 몇 배 빠르다.
"""
import json, os, sys, time
import numpy as np, soundfile as sf, torch
from common import MODELS, THREADS, precise, syl

torch.set_num_threads(THREADS)


STEPS = 22
FULL = precise()          # 반 정밀도를 바로 셈하지 못하는 CPU면 온 정밀도로(기억 공간 10GB쯤)
LEAD = 4          # 이어 말할 때 앞 녹음의 끝 몇 칸을 함께 풀까(한 칸 0.16초)


class Actor:
    def __init__(self):
        from voxcpm.model.voxcpm2 import VoxCPM2Model
        import voxcpm.model.voxcpm2 as mod
        path = os.path.join(MODELS, "voxcpm2")
        # 한 줄용 기억칸(8192칸)은 쓰지 않으므로 아주 작게 잡는다
        old = mod.MiniCPMModel.setup_cache
        mod.MiniCPMModel.setup_cache = lambda s, b, n, d, t: old(s, 1, 8, d, t)
        self.m = VoxCPM2Model.from_local(path, optimize=False, device="cpu")
        mod.MiniCPMModel.setup_cache = old
        if FULL: self.m.float(); self.m.config.dtype = "float32"
        self.dt = next(self.m.base_lm.parameters()).dtype
        self.refs = {}

    def ref(self, wav):
        if wav not in self.refs:
            self.refs[wav] = self.m._encode_wav(wav, padding_mode="right")
        return self.refs[wav]

    def lead(self, wav):
        """이어 말할 녹음(왼쪽을 채워 끝이 대사 바로 앞에 붙는다)"""
        if ("lead", wav) not in self.refs:
            self.refs[("lead", wav)] = self.m._encode_wav(wav, padding_mode="left")
        return self.refs[("lead", wav)]

    def prefix(self, job):
        """한 줄의 앞머리: [본 목소리] (연기 지시)대사 [소리 시작]"""
        m = self.m
        text = (job["ptext"] + " " if job.get("prompt") else "") + job["text"]
        if job.get("style"): text = f"({job['style']}){text}"
        tk = torch.cat([torch.LongTensor(m.text_tokenizer(text)), torch.tensor([m.audio_start_token])]).to(torch.int32)
        n = len(tk)
        feat = torch.zeros((n, m.patch_size, m.audio_vae.latent_dim))
        tm, am = torch.ones(n, dtype=torch.int32), torch.zeros(n, dtype=torch.int32)
        if job.get("ref"):
            a, f, t, u = m._make_ref_prefix(self.ref(job["ref"]), torch.device("cpu"))
            tk, feat, tm, am = torch.cat([a, tk]), torch.cat([f, feat]), torch.cat([t, tm]), torch.cat([u, am])
        if job.get("prompt"):
            p = self.lead(job["prompt"]); k = len(p); one = torch.ones(k, dtype=torch.int32)
            tk, feat, tm, am = torch.cat([tk, 0 * one]), torch.cat([feat, p]), torch.cat([tm, 0 * one]), torch.cat([am, one])
        return tk, feat, tm, am

    @torch.inference_mode()
    def run(self, jobs):
        """여러 줄을 한꺼번에. 왼쪽을 채워 길이를 맞추고, 끝난 줄은 묶음에서 뺀다."""
        m, dt = self.m, self.dt
        B = len(jobs)
        ps = [self.prefix(j) for j in jobs]
        L = max(len(p[0]) for p in ps)
        pad = torch.tensor([L - len(p[0]) for p in ps])
        P, D = m.patch_size, m.audio_vae.latent_dim
        tk = torch.zeros((B, L), dtype=torch.int32); fe = torch.zeros((B, L, P, D), dtype=dt)
        tm = torch.zeros((B, L), dtype=torch.int32); am = torch.zeros((B, L), dtype=torch.int32)
        for i, (a, f, t, u) in enumerate(ps):
            k = int(pad[i]); tk[i, k:] = a; fe[i, k:] = f.to(dt); tm[i, k:] = t; am[i, k:] = u
        limit = torch.tensor([int(syl(j["text"]) / 2.0 * 6.25) + 12 for j in jobs])        # 가장 느린 말(1초 두 음절)보다 길면 그만
        cap = int(limit.max())
        cfg = m.config.lm_config
        scale = cfg.scale_emb if cfg.use_mup else 1.0
        # 앞머리는 소리 칸이 드물어서 있는 칸만 셈한다
        emb = m.base_lm.embed_tokens(tk) * scale * tm.unsqueeze(-1).to(dt)
        idx = am.nonzero()
        fe_emb = torch.zeros((B, L, cfg.hidden_size), dtype=dt)
        if len(idx):
            fe_emb[idx[:, 0], idx[:, 1]] = m.enc_to_lm_proj(m.feat_encoder(fe[idx[:, 0], idx[:, 1]].unsqueeze(0)))[0]
        x = emb + fe_emb
        pos = (torch.arange(L).unsqueeze(0) - pad.unsqueeze(1)).clamp(min=0)
        real = torch.arange(L).unsqueeze(0) >= pad.unsqueeze(1)                       # B, L
        mask = torch.tril(torch.ones(L, L, dtype=torch.bool)).unsqueeze(0) & real.unsqueeze(1)
        mask |= torch.eye(L, dtype=torch.bool).unsqueeze(0)
        cb = Cache(m.base_lm, B, L + cap + 1, dt); cr = Cache(m.residual_lm, B, L + cap + 1, dt)
        valid = torch.zeros((B, L + cap + 1), dtype=torch.bool); valid[:, :L] = real
        h = cb.fill(x, pos, mask)
        h = m.fsq_layer(h) * am.unsqueeze(-1).to(dt) + h * tm.unsqueeze(-1).to(dt)
        lm = h[:, -1]
        r = cr.fill(m.fusion_concat_proj(torch.cat((h, fe_emb), -1)), pos, mask)[:, -1]
        cond = torch.zeros((B, P, D), dtype=dt)
        tail = [self.lead(j["prompt"])[-LEAD:].to(dt) if j.get("prompt") else None for j in jobs]
        for i, t in enumerate(tail):
            if t is not None: cond[i] = t[-1]
        live = torch.arange(B); out = [[] for _ in range(B)]
        steps, cf = int(jobs[0].get("steps", STEPS)), float(jobs[0].get("cfg", 2.0))
        n = 0
        while len(live):
            mu = torch.cat((m.lm_to_dit_proj(lm), m.res_to_dit_proj(r)), -1)
            pf = m.feat_decoder(mu=mu, patch_size=P, cond=cond.transpose(1, 2).contiguous(), n_timesteps=steps, cfg_value=cf).transpose(1, 2)
            for a, i in enumerate(live.tolist()): out[i].append(pf[a].clone())
            stop = m.stop_head(m.stop_actn(m.stop_proj(lm))).argmax(-1).bool() if n > 2 else torch.zeros(len(live), dtype=torch.bool)
            keep = ~(stop | (n + 1 >= limit[live]))
            if not keep.all():
                live, pf = live[keep], pf[keep]; cb.keep(keep); cr.keep(keep); valid = valid[keep]; pad = pad[keep]
            if not len(live): break
            cond = pf
            e = m.enc_to_lm_proj(m.feat_encoder(pf.unsqueeze(1)))[:, 0]
            valid[:, L + n] = True
            p = L + n - pad
            lm = m.fsq_layer(cb.step(e, p, L + n, valid))
            r = cr.step(m.fusion_concat_proj(torch.cat((lm, e), -1)), p, L + n, valid)
            n += 1
            if n % 25 == 0: print("  …%.0f초째, 남은 줄 %d" % (n * 0.16, len(live)), flush=True)
        res = []
        for f, t in zip(out, tail):
            f = f if t is None else [p for p in t] + f                                  # 앞 녹음의 끝을 붙여 풀어야 이음매가 자연스럽다
            z = torch.cat(f, 0).transpose(0, 1).unsqueeze(0).to(torch.float32)          # 1, D, T·P
            w = m.audio_vae.decode(z).squeeze().cpu().numpy()
            res.append(w if t is None else w[len(t) * P * m._decode_chunk_size:])
        return res


class Cache:
    """묶음으로 도는 기억칸. MiniCPM 층을 그대로 쓰되 줄마다 다른 자리와 가림을 넣는다."""
    def __init__(self, lm, b, n, dt):
        c = lm.config; hd = c.kv_channels or c.hidden_size // c.num_attention_heads
        self.lm, self.hd, self.kh, self.nh = lm, hd, c.num_key_value_heads, c.num_attention_heads
        self.k = [torch.zeros((b, self.kh, n, hd), dtype=dt) for _ in lm.layers]
        self.v = [torch.zeros((b, self.kh, n, hd), dtype=dt) for _ in lm.layers]

    def rope(self, pos):
        if self.lm.rope_emb is None: return None
        c, s = self.lm.rope_emb(pos)                                                   # B, (L,) D
        return (c.unsqueeze(1), s.unsqueeze(1)) if pos.dim() == 2 else (c[:, None, None], s[:, None, None])

    def att(self, a, x, rope, i, at, mask):
        from voxcpm.modules.minicpm4.model import apply_rotary_pos_emb
        b, q, _ = x.shape
        Q = a.q_proj(x).view(b, q, self.nh, self.hd).transpose(1, 2)
        K = a.k_proj(x).view(b, q, self.kh, self.hd).transpose(1, 2)
        V = a.v_proj(x).view(b, q, self.kh, self.hd).transpose(1, 2)
        if rope is not None: Q, K = apply_rotary_pos_emb(Q, K, *rope)
        self.k[i][:, :, at:at + q] = K; self.v[i][:, :, at:at + q] = V
        e = at + q; g = self.nh // self.kh
        ks = self.k[i][:, :, :e].repeat_interleave(g, 1); vs = self.v[i][:, :, :e].repeat_interleave(g, 1)
        o = torch.nn.functional.scaled_dot_product_attention(Q.contiguous(), ks, vs, attn_mask=mask)
        return a.o_proj(o.transpose(1, 2).reshape(b, q, -1))

    def go(self, x, rope, at, mask):
        for i, l in enumerate(self.lm.layers):
            s = l.scale_depth / l.num_hidden_layers ** 0.5 if l.use_mup else 1.0
            x = x + s * self.att(l.self_attn, l.input_layernorm(x), rope, i, at, mask)
            x = x + s * l.mlp(l.post_attention_layernorm(x))
        return self.lm.norm(x)

    def fill(self, x, pos, mask): return self.go(x, self.rope(pos), 0, mask.unsqueeze(1))

    def step(self, x, p, at, valid): return self.go(x.unsqueeze(1), self.rope(p.unsqueeze(1)), at, valid[:, None, None, :at + 1])[:, 0]

    def keep(self, k):
        self.k = [t[k] for t in self.k]; self.v = [t[k] for t in self.v]


if __name__ == "__main__":
    jobs = json.load(open(sys.argv[1])); out = sys.argv[2]; os.makedirs(out, exist_ok=True)
    N = int(sys.argv[3]) if len(sys.argv) > 3 else 12
    jobs = [j for j in jobs if not os.path.exists(f'{out}/{j["id"]}.wav')]
    # 같은 세기끼리, 길이가 비슷한 것끼리
    jobs.sort(key=lambda j: (j.get("cfg", 2.0), j.get("steps", STEPS), syl(j["text"])))
    A = Actor(); sr = A.m.sample_rate; print("녹음할 것", len(jobs), flush=True)
    i = 0
    while i < len(jobs):
        b = [j for j in jobs[i:i + N] if (j.get("cfg", 2.0), j.get("steps", STEPS)) == (jobs[i].get("cfg", 2.0), jobs[i].get("steps", STEPS))]
        i += len(b); s = int(b[0].get("seed", 1)) * 1000 + i; torch.manual_seed(s); np.random.seed(s); t = time.time()
        tot = 0.0
        for j, w in zip(b, A.run(b)):
            sf.write(f'{out}/{j["id"]}.wav', w, sr); tot += len(w) / sr
        print(len(b), "줄 · 소리", round(tot, 1), "초 / 걸림", round(time.time() - t, 1), "초", flush=True)
    print("ACT DONE", flush=True)
