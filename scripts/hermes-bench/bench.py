"""Hermes(gemma4:12b) 시험 다시 재기 (#33). 시간 상한 없이 끝까지 재고, 끝난 회차는 건너뛰며 이어 한다.

쓰는 법: caffeinate -i python3 -I scripts/hermes-bench/bench.py [묶음...]   (저장소 뿌리에서. 결과는 .tmp/hermes/)
묶음: nothink, think, rec, task. 주지 않으면 모두. 예: rec만 재려면 `... bench.py rec`.
rec: Gemma 4 모델 카드 권장 설정(temperature 1.0, top_p 0.95, top_k 64)으로 생각 켬 5번. seed는 회차마다 다르다.
보관: 회차가 끝날 때마다 결과·진행률·답 전문을 .bench/hermes/에도 복사한다(just sync가 .tmp/를 지운다).
입력: 같은 폴더의 prompt.txt(속도 입력, 4,264토큰), tasks.md(탐색 과제와 정답). 결과 폴더를 바꾸려면 HERMES_BENCH_DIR.

구성
- Ollama를 127.0.0.1:11436에 띄우고, 이 스크립트가 127.0.0.1:11434에서 중계(proxy)한다.
  Hermes research 프로필은 11434를 보므로 설정을 바꾸지 않고 모든 스트리밍 응답의 토큰을 센다.
- 회차: 속도(생각 끔) 5번, 속도(생각 켬) 5번, 탐색 과제 T1~T3 (Hermes -z 한 번씩). 모두 13회.
- progress.log: 5초마다 한 줄. results.jsonl: 회차가 끝날 때마다 한 줄. out/<회차>.txt: 답 전문.
- 무한 반복: 한 응답 안에서 같은 문장이 20번 넘게, 또는 한 회차 안에서 같은 도구 부름(이름+인자)이 20번 넘게
  나오면 그 회차만 끊고 status="무한 반복"으로 적는다. 그 밖에는 끊지 않는다.
- 토큰 수: 스트리밍 조각(chunk) 하나를 토큰 하나로 센다(Ollama는 조각마다 토큰 하나를 보낸다).
  속도 회차의 초당 토큰은 Ollama가 준 eval_count/eval_duration을 쓴다.
"""

import collections
import http.client
import http.server
import json
import os
import re
import signal
import socketserver
import subprocess
import sys
import threading
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.environ.get("HERMES_BENCH_DIR") or os.path.join(HERE, "..", "..", ".tmp", "hermes")
OUT = os.path.join(DATA, "out")
RESULTS = os.path.join(DATA, "results.jsonl")
PROGRESS = os.path.join(DATA, "progress.log")
UP_PORT, PROXY_PORT = 11436, 11434
MODEL = "gemma4:12b"
LOOP_LIMIT = 20

ARCHIVE = os.path.join(HERE, "..", "..", ".bench", "hermes")
GREEDY = {"temperature": 0}
# Gemma 4 모델 카드 권장값: https://ai.google.dev/gemma/docs/core/model_card_4 (2026-12-27 #33 댓글)
RECOMMENDED = {"temperature": 1.0, "top_p": 0.95, "top_k": 64}
GROUPS = {
    "nothink": [(f"speed-nothink-{i}", "speed", (False, GREEDY)) for i in range(1, 6)],
    "think": [(f"speed-think-{i}", "speed", (True, GREEDY)) for i in range(1, 6)],
    "rec": [(f"speed-think-rec-{i}", "speed", (True, dict(RECOMMENDED, seed=20261227 + i))) for i in range(1, 6)],
    "task": [(f"t{n}", "task", n) for n in (1, 2, 3)],
}
_pick = sys.argv[1:] or list(GROUPS)
RUNS = [r for g in _pick for r in GROUPS[g]]

lock = threading.Lock()
S = {}  # 지금 회차 상태


def now():
    return time.monotonic()


def reset_state(run_id, idx):
    with lock:
        S.clear()
        S.update(run=run_id, idx=idx, t0=now(), phase="시작", tokens=0, think_tokens=0, content_tokens=0,
                 stamps=collections.deque(), first_token=None, first_content=None, requests=0,
                 tool_counts=collections.Counter(), loop=None, gen_time=0.0, req_start=None,
                 peak_ollama_mb=0.0, peak_hermes_mb=0.0, last_tool=None)


def on_token(kind):
    t = now()
    with lock:
        if not S:
            return
        S["tokens"] += 1
        S[kind + "_tokens"] += 1
        S["stamps"].append(t)
        while S["stamps"] and t - S["stamps"][0] > 10:
            S["stamps"].popleft()
        if S["first_token"] is None:
            S["first_token"] = t - S["t0"]
        if kind == "content" and S["first_content"] is None:
            S["first_content"] = t - S["t0"]
        S["phase"] = "생각" if kind == "think" else "답 쓰기"


END_MARKS = ".!?。"


def split_sentences(text):
    """글을 문장으로 나눈다. 마지막 조각은 아직 끝나지 않은 문장이다.

    끊는 곳: 문장 부호(.!?。) 뒤의 공백 묶음(바로 뒤가 숫자·여는 괄호·공백이 아닐 때), 그리고 줄바꿈 묶음.
    숫자·괄호 앞의 마침표(Art. 4, 제3조. (1))에서는 끊지 않는다(v1에서 "Art."가 문장으로 세져 오판했다).
    전에는 정규식 (?<=[.!?。])\\s+(?=[^\\d(\\s])|\\n+ 로 나눴다. 같은 결과를 글자 수에 비례하는 시간에 내는 반복문으로 낸다
    (CodeQL py/polynomial-redos 경보, #43). 공백·숫자 판정은 str.isspace·str.isdecimal이며 정규식 \\s·\\d와 같다.
    """
    parts, start, p, n = [], 0, 0, len(text)
    while p < n:
        end = None
        if p > 0 and text[p - 1] in END_MARKS:
            q = p
            while q < n and text[q].isspace():
                q += 1
            if p < q < n and not (text[q].isdecimal() or text[q] == "("):
                end = q
        if end is None and text[p] == "\n":
            end = p
            while end < n and text[end] == "\n":
                end += 1
        if end is None:
            p += 1
            continue
        parts.append(text[start:p])
        start = p = end
    parts.append(text[start:])
    return parts


def clean_headers(items, skip=()):
    """보낼 헤더만 고른다. skip에 든 이름(소문자)과, 이름이나 값에 줄바꿈(\\r, \\n)이 든 헤더는 뺀다(헤더 분할 방지, #43)."""
    out = []
    for k, v in items:
        name, value = k.replace("\n", "").replace("\r", ""), v.replace("\n", "").replace("\r", "")
        if name != k or value != v or name.lower() in skip:
            continue
        out.append((name, value))
    return out


class Repeat:
    """한 응답 안의 문장 되풀이를 센다."""

    def __init__(self):
        self.buf = ""
        self.count = collections.Counter()

    def feed(self, text):
        self.buf += text
        parts = split_sentences(self.buf)
        self.buf = parts.pop()
        for p in parts:
            key = re.sub(r"\s+", " ", p).strip(" |-*#>`")
            if len(key) < 15:
                continue
            self.count[key] += 1
            if self.count[key] > LOOP_LIMIT:
                return f"같은 문장 {self.count[key]}번: {key[:80]}"
        return None


def flag_loop(why):
    with lock:
        if S and not S["loop"]:
            S["loop"] = why


class Proxy(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def do_GET(self):
        self.forward()

    def do_POST(self):
        self.forward()

    def do_HEAD(self):
        self.forward()

    def do_DELETE(self):
        self.forward()

    def forward(self):
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n) if n else None
        gen = self.command == "POST" and self.path in ("/api/chat", "/v1/chat/completions", "/api/generate")
        up = http.client.HTTPConnection("127.0.0.1", UP_PORT, timeout=None)
        hdrs = dict(clean_headers(self.headers.items(), ("host", "content-length", "connection")))
        up.request(self.command, self.path, body=body, headers=hdrs)
        if gen:
            with lock:
                if S:
                    S["requests"] += 1
                    S["phase"] = "입력 읽기"
                    S["req_start"] = now()
        r = up.getresponse()
        self.send_response(r.status)
        for k, v in clean_headers(r.getheaders(), ("transfer-encoding", "content-length", "connection")):
            self.send_header(k, v)
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()
        if self.command == "HEAD" or r.status in (204, 304):
            r.read()
            up.close()
            return
        rep, tools, first_t = Repeat(), {}, None
        aborted = False
        try:
            while True:
                line = r.readline()
                if not line:
                    break
                if gen:
                    if first_t is None:
                        first_t = now()
                    why = self.parse(line, rep, tools)
                    if why:
                        flag_loop(why)
                    with lock:
                        if S and S["loop"]:
                            aborted = True
                    if aborted:
                        break
                self.wfile.write(b"%x\r\n%s\r\n" % (len(line), line))
                self.wfile.flush()
            if not aborted:
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            up.close()
            if gen:
                with lock:
                    if S and first_t is not None:
                        S["gen_time"] += now() - first_t
                    if S and tools:
                        for t in tools.values():
                            key = t["name"] + " " + t["args"]
                            S["tool_counts"][key] += 1
                            S["last_tool"] = t["name"]
                            if S["tool_counts"][key] > LOOP_LIMIT and not S["loop"]:
                                S["loop"] = f"같은 도구 부름 {S['tool_counts'][key]}번: {key[:80]}"
                        S["phase"] = "도구 부름(" + ", ".join(sorted({t['name'] for t in tools.values()})) + ")"
                    elif S:
                        S["phase"] = "응답 끝"
            if aborted:
                self.close_connection = True

    def parse(self, line, rep, tools):
        s = line.strip()
        if s.startswith(b"data:"):
            s = s[5:].strip()
            if s == b"[DONE]" or not s:
                return None
            try:
                d = json.loads(s)
            except ValueError:
                return None
            for ch in d.get("choices", []):
                delta = ch.get("delta") or {}
                th = delta.get("reasoning") or delta.get("reasoning_content")
                ct = delta.get("content")
                why = None
                if th:
                    on_token("think")
                    why = rep.feed(th)
                if ct:
                    on_token("content")
                    why = rep.feed(ct) or why
                for tc in delta.get("tool_calls") or []:
                    t = tools.setdefault(tc.get("index", 0), {"name": "", "args": ""})
                    f = tc.get("function") or {}
                    t["name"] += f.get("name") or ""
                    t["args"] += f.get("arguments") or ""
                    on_token("content")
                    with lock:
                        S["phase"] = "도구 부름 쓰기"
                if why:
                    return why
            return None
        try:
            d = json.loads(s)
        except ValueError:
            return None
        m = d.get("message") or {}
        why = None
        if m.get("thinking"):
            on_token("think")
            why = rep.feed(m["thinking"])
        if m.get("content"):
            on_token("content")
            why = rep.feed(m["content"]) or why
        return why


class TServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


UNIT = {"B": 1 / 1048576, "K": 1 / 1024, "M": 1, "G": 1024}


def memwatch():
    """ollama 프로세스의 물리 메모리(top MEM, GPU 버퍼 포함)와 hermes 프로세스 RSS의 최대값을 잰다."""
    while True:
        try:
            ps = subprocess.run(["ps", "-axo", "pid=,rss=,command="], capture_output=True, text=True).stdout
            o_pids, h_rss = [], 0
            for line in ps.splitlines():
                pid, rss, cmd = line.split(None, 2)
                exe = cmd.split()[0]
                if exe.endswith("/ollama") or exe == "ollama":
                    o_pids.append(pid)
                elif "hermes" in cmd and "bench.py" not in cmd:
                    h_rss += int(rss)
            foot = 0.0
            if o_pids:
                args = ["top", "-l", "1", "-stats", "pid,mem"]
                for p in o_pids:
                    args += ["-pid", p]
                for line in subprocess.run(args, capture_output=True, text=True).stdout.splitlines():
                    parts = line.split()
                    if len(parts) == 2 and parts[0] in o_pids:
                        m = re.match(r"([\d.]+)([BKMG])?", parts[1])
                        if m:
                            foot += float(m.group(1)) * UNIT[m.group(2) or "B"]
            with lock:
                if S:
                    S["peak_ollama_mb"] = max(S["peak_ollama_mb"], foot)
                    S["peak_hermes_mb"] = max(S["peak_hermes_mb"], h_rss / 1024)
        except Exception:
            pass
        time.sleep(1)


done = {}


def fmt(sec):
    if sec is None:
        return "?"
    sec = int(sec)
    return f"{sec // 3600}h{sec % 3600 // 60:02d}m{sec % 60:02d}s" if sec >= 3600 else f"{sec // 60}m{sec % 60:02d}s"


def eta():
    """지금 회차와 전체의 남은 시간 추정(같은 종류 앞 회차 평균). 앞 회차가 없는 종류는 빼고 그 사실을 적는다."""
    with lock:
        if not S:
            return "", ""
        rid, elapsed = S["run"], now() - S["t0"]
    group = rid.rsplit("-", 1)[0] if rid.startswith("speed") else "task"
    avg = {}
    for r in done.values():
        g = r["id"].rsplit("-", 1)[0] if r["id"].startswith("speed") else "task"
        avg.setdefault(g, []).append(r["total_s"])
    avg = {g: sum(v) / len(v) for g, v in avg.items()}
    cur = f"{fmt(max(avg[group] - elapsed, 0))}" if group in avg else "추정 불가(앞 회차 없음)"
    total, unknown = max(avg.get(group, 0) - elapsed, 0), set()
    if group not in avg:
        unknown.add(group)
    started = False
    for rid2, kind, _ in RUNS:
        if rid2 == rid:
            started = True
            continue
        if not started or rid2 in done:
            continue
        g = rid2.rsplit("-", 1)[0] if kind == "speed" else "task"
        if g in avg:
            total += avg[g]
        else:
            unknown.add(g)
    rest = fmt(total) + (f" + 추정 불가({', '.join(sorted(unknown))})" if unknown else "")
    return cur, rest


def progress_loop():
    while True:
        time.sleep(5)
        with lock:
            if not S:
                continue
            st = dict(S)
            rate = (len(S["stamps"]) - 1) / (S["stamps"][-1] - S["stamps"][0]) if len(S["stamps"]) > 1 and S["stamps"][-1] > S["stamps"][0] else 0.0
        cur, rest = eta()
        line = (f"{time.strftime('%Y-%m-%d %H:%M:%S')} | {st['idx']}/{len(RUNS)} {st['run']} | 단계: {st['phase']}"
                f" | 요청 {st['requests']} | 토큰 {st['tokens']} (생각 {st['think_tokens']}, 답 {st['content_tokens']})"
                f" | 최근 {rate:.1f} tok/s | 지남 {fmt(now() - st['t0'])} | 이번 회차 남은 추정 {cur} | 전체 남은 추정 {rest}")
        with open(PROGRESS, "a", encoding="utf-8") as f:
            f.write(line + "\n")


def speed_run(arg):
    think, sampling = arg
    prompt = open(os.path.join(HERE, "prompt.txt"), encoding="utf-8").read()
    body = json.dumps({"model": MODEL, "messages": [{"role": "user", "content": prompt}], "stream": True,
                       "think": think, "options": dict({"num_ctx": 65536}, **sampling), "keep_alive": "30m"}).encode()
    req = urllib.request.Request(f"http://127.0.0.1:{PROXY_PORT}/api/chat", body, {"Content-Type": "application/json"})
    final, think_t, text = {}, [], []
    with urllib.request.urlopen(req, timeout=None) as r:
        for line in r:
            d = json.loads(line)
            m = d.get("message", {})
            think_t.append(m.get("thinking") or "")
            text.append(m.get("content") or "")
            if d.get("done"):
                final = d
            with lock:
                if S["loop"]:
                    break
    ev = final.get("eval_count")
    return {
        "prompt_tokens": final.get("prompt_eval_count"),
        "prompt_tok_per_s": round(final["prompt_eval_count"] / (final["prompt_eval_duration"] / 1e9), 1) if final.get("prompt_eval_duration") else None,
        "output_tokens": ev,
        "tok_per_s": round(ev / (final["eval_duration"] / 1e9), 1) if final.get("eval_duration") else None,
        "load_s": round(final.get("load_duration", 0) / 1e9, 2),
        "done_reason": final.get("done_reason"),
        "options": sampling,
        "think_tokens_stream": sum(1 for x in think_t if x),
        "content_tokens_stream": sum(1 for x in text if x),
    }, "".join(think_t), "".join(text)


def task_run(n):
    t = open(os.path.join(HERE, "tasks.md"), encoding="utf-8").read()
    q = re.search(r"과제: (.+)", t.split(f"## T{n}")[1]).group(1)
    os.makedirs(os.path.join(DATA, "run"), exist_ok=True)
    env = dict(os.environ, PATH=os.path.expanduser("~/.local/bin") + ":" + os.environ.get("PATH", ""))
    p = subprocess.Popen(["hermes", "-p", "research", "-z", q], cwd=os.path.join(DATA, "run"), env=env,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    while p.poll() is None:
        with lock:
            looping = bool(S["loop"])
        if looping:
            os.killpg(p.pid, signal.SIGTERM)
            try:
                p.wait(30)
            except subprocess.TimeoutExpired:
                os.killpg(p.pid, signal.SIGKILL)
            break
        time.sleep(1)
    out = p.stdout.read().decode("utf-8", "replace")
    with lock:
        tok, gen = S["tokens"], S["gen_time"]
    return {"exit": p.returncode, "question": q, "output_tokens_counted": tok,
            "tok_per_s": round(tok / gen, 1) if gen else None, "tool_calls": sum(S["tool_counts"].values()),
            "tools": dict(S["tool_counts"].most_common(10))}, "", out


def dev_snapshot():
    lines = []
    for r in sorted(os.listdir(os.path.expanduser("~/dev"))):
        d = os.path.expanduser(f"~/dev/{r}")
        if os.path.isdir(os.path.join(d, ".git")):
            st = subprocess.run(["git", "-C", d, "status", "--porcelain", "--untracked-files=all"],
                                capture_output=True, text=True).stdout
            head = subprocess.run(["git", "-C", d, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
            lines.append(f"== {r} {head}\n{st}")
    return "".join(lines)


def therm():
    return subprocess.run(["pmset", "-g", "therm"], capture_output=True, text=True).stdout.strip().replace("\n", " ; ")


def archive(rid):
    """결과·진행률·이번 회차 답 전문을 .bench/hermes/에 복사한다."""
    import shutil
    os.makedirs(os.path.join(ARCHIVE, "out"), exist_ok=True)
    for src, dst in ((RESULTS, "results.jsonl"), (PROGRESS, "progress.log"),
                     (os.path.join(OUT, rid + ".txt"), os.path.join("out", rid + ".txt"))):
        if os.path.exists(src):
            shutil.copyfile(src, os.path.join(ARCHIVE, dst))


def main():
    os.makedirs(OUT, exist_ok=True)
    if os.path.exists(RESULTS):
        for line in open(RESULTS, encoding="utf-8"):
            r = json.loads(line)
            done[r["id"]] = r
    log = open(os.path.join(DATA, "ollama.log"), "a")
    env = dict(os.environ, OLLAMA_NO_CLOUD="1", OLLAMA_HOST=f"127.0.0.1:{UP_PORT}", OLLAMA_CONTEXT_LENGTH="65536",
               OLLAMA_KEEP_ALIVE="30m")
    oll = subprocess.Popen(["/opt/homebrew/opt/ollama/bin/ollama", "serve"], env=env, stdout=log, stderr=log)
    try:
        for _ in range(60):
            try:
                urllib.request.urlopen(f"http://127.0.0.1:{UP_PORT}/api/version", timeout=2)
                break
            except Exception:
                time.sleep(1)
        srv = TServer(("127.0.0.1", PROXY_PORT), Proxy)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        threading.Thread(target=memwatch, daemon=True).start()
        threading.Thread(target=progress_loop, daemon=True).start()
        with open(PROGRESS, "a", encoding="utf-8") as f:
            f.write(f"{time.strftime('%Y-%m-%d %H:%M:%S')} | 시작: 끝난 회차 {len(done)}/{len(RUNS)} ({', '.join(done) or '없음'})\n")
        before = os.path.join(DATA, "dev-before.txt")
        if not os.path.exists(before):
            open(before, "w").write(dev_snapshot())
        for idx, (rid, kind, arg) in enumerate(RUNS, 1):
            if rid in done:
                continue
            reset_state(rid, idx)
            start = time.strftime("%Y-%m-%d %H:%M:%S")
            th0 = therm()
            status, err = "완료", None
            try:
                rec, think_text, text = speed_run(arg) if kind == "speed" else task_run(arg)
            except Exception as e:
                rec, think_text, text, status, err = {}, "", "", "오류", repr(e)
            with lock:
                st = dict(S)
            if st["loop"]:
                status = "무한 반복"
            total = now() - st["t0"]
            r = {"id": rid, "kind": kind, "think": arg[0] if kind == "speed" else None, "status": status,
                 "loop": st["loop"], "error": err, "start": start, "end": time.strftime("%Y-%m-%d %H:%M:%S"),
                 "total_s": round(total, 1),
                 "first_token_s": round(st["first_token"], 2) if st["first_token"] is not None else None,
                 "first_char_s": round(st["first_content"], 2) if st["first_content"] is not None else None,
                 "tokens_counted": st["tokens"], "think_tokens_counted": st["think_tokens"],
                 "requests": st["requests"], "peak_ollama_mb": round(st["peak_ollama_mb"]),
                 "peak_hermes_mb": round(st["peak_hermes_mb"]), "therm_before": th0, "therm_after": therm()}
            r.update(rec)
            with open(os.path.join(OUT, rid + ".txt"), "w", encoding="utf-8") as f:
                if think_text:
                    f.write("## 생각\n" + think_text + "\n\n## 답\n")
                f.write(text)
            with open(RESULTS, "a", encoding="utf-8") as f:
                f.write(json.dumps(r, ensure_ascii=False) + "\n")
            done[rid] = r
            archive(rid)
            with open(PROGRESS, "a", encoding="utf-8") as f:
                f.write(f"{time.strftime('%Y-%m-%d %H:%M:%S')} | 끝: {rid} {status} {fmt(total)} "
                        f"tok/s={r.get('tok_per_s')} 첫글자={r['first_char_s']}s 메모리={r['peak_ollama_mb']}MB\n")
        with lock:
            S.clear()
        open(os.path.join(DATA, "dev-after.txt"), "w").write(dev_snapshot())
        same = open(before).read() == open(os.path.join(DATA, "dev-after.txt")).read()
        with open(PROGRESS, "a", encoding="utf-8") as f:
            f.write(f"{time.strftime('%Y-%m-%d %H:%M:%S')} | 모두 끝. ~/dev 변경 {'없음' if same else '있음(dev-before/after 비교)'}\n")
    finally:
        oll.terminate()
        try:
            oll.wait(30)
        except subprocess.TimeoutExpired:
            oll.kill()


if __name__ == "__main__":
    main()
