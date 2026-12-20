---
name: visionmpv-ai-watch
description: Control the VisionMPV (视界 MPV) home-cinema player through its vision-ai/1 HTTP API or visionmpv:// links. Use when the user asks to play a film or episode on their VisionMPV computer, pick from a result list ("play the second one" / 播放第二个), go to the next episode, switch versions, subtitles or audio tracks, continue watching, or pause, seek, change volume or mute ("暂停", "下一集", "快进一分钟", "音量调到 30%", "打开中文字幕").
---

# VisionMPV: find, play and control (vision-ai/1)

Full contract, in three languages: [docs/语音与助手接口.en.md](https://github.com/sunweike/VisionMPV/blob/main/docs/语音与助手接口.en.md) (English), [docs/语音与助手接口.md](https://github.com/sunweike/VisionMPV/blob/main/docs/语音与助手接口.md) (简体中文).

Prefer the structured endpoints: **you** turn the user's sentence into fields, which works in any language. `POST /say {"text": …}` also accepts one Chinese sentence as said (rule-based, no language model); use it only to pass a Chinese sentence through unchanged, and check `understood` / `error.code == "not_understood"` in the answer.

## 0. Setup the user does once (you can't do it for them)

- On the computer: **Settings & Security › Voice and assistant playback** → turn on **Allow finding and controlling by voice**. Off by default; while off, every call returns `disabled`.
- For HTTP from another device: turn on **Let phones and TVs connect to this computer** (address `http://COMPUTER-IP:17889`), then create a family member with the **co-admin** role and give you its token. A watch-only token cannot play or control.
- Ask the user for the computer's IP and the token. Read the token from an environment variable or secret store (for example `VISION_TOKEN`). **Never print the token, write it into files you commit, or send it anywhere except that computer.**
- Without a token, on the same computer only, use `visionmpv://` links (section 4).

## 1. Every HTTP call

- Base: `http://COMPUTER-IP:17889/api/v1/ai`
- Headers: `X-Vision-Token: <token>`, `X-Vision-AI-Client: <stable name for you>`, `Content-Type: application/json`.
- First `GET /capabilities`: stop if `enabled` is false (tell the user to turn it on) or `minVersion` > 1. Keep `device.id` and send it as `targetDeviceId` on every call.
- Send a fresh `requestId` for each user command; reuse it only when retrying the same command after a network error.

## 2. Sentence → request

| User says | Request |
| --- | --- |
| Play *Interstellar* / 播放《星际穿越》 | `POST /watch {"title":"星际穿越","mode":"ask","waitMs":8000}` |
| Play *Dune* 2021 | `POST /watch {"title":"沙丘","year":2021}` |
| Season 2 episode 13 of 繁花 | `POST /watch {"title":"繁花","season":2,"episode":13}` |
| Continue what I watched yesterday / 继续昨天看的 | `POST /watch {"intent":"resume"}` |
| Play the second one / 播放第二个 | `POST /select {"sessionId":…,"snapshotVersion":<from that list>,"index":2}` |
| Just play the best one / 直接播放最合适的 | `POST /select {"sessionId":…,"action":"best"}` |
| A smoother version / 换一个更流畅的 | `POST /select {"sessionId":…,"action":"next_source","prefer":"smooth"}` |
| Next / previous episode / 下一集 | `POST /select {"sessionId":…,"action":"next_episode"}` / `"prev_episode"` |
| Cancel / 取消 | `POST /select {"sessionId":…,"action":"cancel"}` |
| Pause / resume / stop | `POST /control {"action":"pause"}` / `"resume"` / `"stop"` |
| Forward a minute / back 30 s | `POST /control {"action":"seek","mode":"relative","value":60}` / `-30` |
| Quieter / volume 30% | `POST /control {"action":"volume","mode":"relative","value":-10}` / `{"mode":"absolute","value":30}` |
| Mute / unmute | `POST /control {"action":"mute","on":true}` / `false` |
| Chinese subtitles / subtitles off | `POST /control {"action":"subtitle","mode":"language","language":"zh"}` / `{"action":"subtitle","mode":"off"}` (only when `features.tracks`) |
| Cantonese / original audio | `POST /control {"action":"audio","mode":"language","language":"yue"}` / `"original"`; `"mode":"next"` cycles |
| What's playing? | `GET /state?targetDeviceId=…` |
| Search my cloud drives too | Only after the user **explicitly agrees**: `watch` with `"allowExternal":true` |

All `watch` / `select` / `control` bodies also carry `requestId` and `targetDeviceId`. Titles: use the title as the user said it; Chinese titles match best when the library is scraped in Chinese.

## 3. Reading the answer

- **HTTP 200 is not success.** Playback succeeded only when `state == "playing"` and `playing.verified == true`. A control succeeded only when `verified == true`.
- 202 or `state` `searching` / `starting`: poll `GET /sessions/{sessionId}?waitMs=8000` until it settles.
- `awaiting_choice`: read the `candidates` to the user with their `index` (or read `speech`), then wait for their choice. Keep the `snapshotVersion`. On `snapshot_stale`, read the new list again; never guess.
- `speech` is a short Chinese sentence you may read out or translate; never parse it for logic.
- `no_match` with `externalAvailable: true`: ask whether to search the cloud drives; don't do it unasked.
- `verified: false` on a control: say the command was sent but not confirmed yet.
- `unsupported` on volume/mute: the computer uses passthrough; tell the user to use the receiver or TV remote.
- `track_not_found`: the file has no subtitle or audio track in that language; say so, don't pick another language unasked.
- `disabled`: the switch is off. `forbidden` / HTTP 401: wrong or watch-only token, or IP not allowed. `session_expired` / `session_not_found` / `target_mismatch`: ask the user to say it again.
- Never move playback to another device on your own, and never claim a device that is off or asleep can be woken.

## 4. Same computer, no token: `visionmpv://` links

Only while the switch is on. Open with `start "" "<link>"` (Windows) or `open "<link>"` (macOS); URL-encode the title.

- `visionmpv://play?q=<title>[&year=][&season=][&episode=]`: a single reliable match plays; otherwise the search page opens for the user.
- `visionmpv://resume`
- `visionmpv://control?action=pause|resume|toggle|stop`
- `visionmpv://control?action=seek&value=60` (`mode=absolute&value=660` jumps to 11:00)
- `visionmpv://control?action=volume&value=-10` (`mode=absolute&value=30`)
- `visionmpv://control?action=mute&on=1|0`

Links give no result back. If the user needs confirmation, use the HTTP API.

## 5. Example (Python, standard library)

```python
import json, os, urllib.error, urllib.request, uuid

BASE = "http://192.168.1.20:17889/api/v1/ai"
HDR = {"X-Vision-Token": os.environ["VISION_TOKEN"], "X-Vision-AI-Client": "my-agent",
       "Content-Type": "application/json"}

def call(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, headers=HDR, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        return json.load(e)

cap = call("GET", "/capabilities")
assert cap.get("enabled"), "Turn on voice and assistant playback on the computer"
dev = cap["device"]["id"]
r = call("POST", "/watch", {"requestId": str(uuid.uuid4()), "targetDeviceId": dev,
                            "title": "星际穿越", "mode": "ask", "waitMs": 8000})
while r.get("state") in ("accepted", "searching", "starting"):
    r = call("GET", f"/sessions/{r['sessionId']}?waitMs=8000")
if r.get("state") == "playing" and r["playing"].get("verified"):
    print("playing:", r["playing"]["title"])
elif r.get("state") == "awaiting_choice":
    for c in r["candidates"]:
        print(c["index"], c["title"], c.get("year"))
else:
    print(r.get("speech") or r.get("error"))
```
