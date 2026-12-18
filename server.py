"""착한상조 웹 서버: 화면(index.html)을 보여주고 견적 신청을 MySQL에 저장합니다."""
import os
import re
import threading
import time
from pathlib import Path

import pymysql
from flask import Flask, jsonify, request, send_file

ROOT = Path(__file__).resolve().parent

REGIONS = {"서울", "경기", "인천", "부산", "대구", "광주", "대전", "울산", "세종",
           "강원", "충북", "충남", "전북", "전남", "경북", "경남", "제주"}
GUESTS = {"0", "50", "100", "200", "unknown"}
URGENCY = {"0", "1", "2", "3"}
PHONE = re.compile(r"01[016789][0-9]{7,8}|0[2-8][0-9]{7,9}")


def load_env(path):
    """.env 값을 읽습니다. 이미 설정된 환경 변수가 우선합니다."""
    if not path.exists():
        return
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        key, sep, value = line.strip().partition("=")
        if sep and not key.startswith("#"):
            os.environ.setdefault(key.strip(), value.strip())


load_env(ROOT / ".env")

app = Flask(__name__, static_folder=None)
app.config["MAX_CONTENT_LENGTH"] = 16 * 1024


def connect():
    return pymysql.connect(
        host=os.environ.get("DB_HOST", "127.0.0.1"),
        port=int(os.environ.get("DB_PORT", "3306")),
        user=os.environ.get("DB_USER", "chakhan_app"),
        password=os.environ.get("DB_PASSWORD", ""),
        database=os.environ.get("DB_NAME", "chakhan_sangjo"),
        charset="utf8mb4",
        connect_timeout=5,
        read_timeout=10,
        write_timeout=10,
        autocommit=True,
    )


# 같은 IP에서 10분 동안 받는 최대 신청 수. 통신사 공유 IP를 고려해 여유를 둡니다.
RATE_LIMIT, RATE_WINDOW = 10, 600
_recent = {}
_recent_lock = threading.Lock()


def too_many_requests(ip):
    now = time.monotonic()
    with _recent_lock:
        for key in [k for k, times in _recent.items() if now - times[-1] > RATE_WINDOW]:
            del _recent[key]
        times = [t for t in _recent.get(ip, []) if now - t <= RATE_WINDOW]
        if len(times) >= RATE_LIMIT:
            return True
        _recent[ip] = times + [now]
        return False


def error(message, status):
    return jsonify(error=message), status


@app.get("/")
def index():
    return send_file(ROOT / "index.html")


@app.post("/api/estimate-requests")
def create_estimate_request():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error("요청 형식이 올바르지 않습니다.", 400)

    def text(key):
        value = data.get(key)
        return value.strip() if isinstance(value, str) else ""

    name = text("name")
    phone = re.sub(r"[\s-]", "", text("phone"))
    region, guests, urgency = text("region"), text("guests"), text("urgency")

    if not name or len(name) > 50:
        return error("성함을 50자 이내로 입력해 주세요.", 400)
    if not PHONE.fullmatch(phone):
        return error("연락처를 정확히 입력해 주세요. 예: 010-0000-0000", 400)
    if region not in REGIONS or guests not in GUESTS or urgency not in URGENCY:
        return error("지역, 조문객 수, 현재 상황을 다시 선택해 주세요.", 400)
    if data.get("agreed") is not True:
        return error("개인정보 수집·이용에 동의해 주세요.", 400)
    if too_many_requests(request.remote_addr):
        return error("신청이 너무 많습니다. 잠시 후 다시 시도하거나 전화로 문의해 주세요.", 429)

    try:
        conn = connect()
        try:
            with conn.cursor() as cur:
                cur.execute(
                    "INSERT INTO estimate_requests"
                    " (name, phone, region, guests, urgency, agreed_at)"
                    " VALUES (%s, %s, %s, %s, %s, NOW())",
                    (name, phone, region, guests, int(urgency)),
                )
        finally:
            conn.close()
    except pymysql.MySQLError as exc:
        # 개인정보가 로그에 남지 않도록 오류 번호만 기록합니다.
        app.logger.error("견적 신청 저장 실패: %s %s", type(exc).__name__,
                         exc.args[0] if exc.args else "")
        return error("지금은 접수할 수 없습니다. 잠시 후 다시 시도하거나 전화로 문의해 주세요.", 503)

    return jsonify(ok=True), 201


if __name__ == "__main__":
    from waitress import serve

    host = os.environ.get("HOST", "127.0.0.1")
    port = int(os.environ.get("PORT", "8000"))
    print(f"착한상조: http://{host}:{port}", flush=True)
    options = {}
    if os.environ.get("TRUST_PROXY") == "1":
        # 앞단 Caddy가 알려주는 실제 방문자 IP를 사용합니다. 공개 서버에서만 켭니다.
        options = dict(trusted_proxy="127.0.0.1", trusted_proxy_count=1,
                       trusted_proxy_headers={"x-forwarded-for"},
                       clear_untrusted_proxy_headers=True)
    serve(app, host=host, port=port, **options)
