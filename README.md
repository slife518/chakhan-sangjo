# 착한상조

견적 화면(`index.html`)과, 견적 신청 연락처를 MySQL에 저장하는 서버(`server.py`)입니다.

## 처음 한 번만

준비물: Python 3.10 이상, MySQL 8 이상. 명령은 PowerShell 기준입니다.

1. 패키지 설치

   ```powershell
   py -m venv .venv
   .venv\Scripts\python -m pip install -r requirements.txt
   ```

2. DB 만들기: MySQL에 root로 접속해서 실행합니다. 비밀번호는 직접 정하세요.

   ```sql
   SOURCE schema.sql;
   CREATE USER 'chakhan_app'@'localhost' IDENTIFIED BY '직접_정한_비밀번호';
   GRANT INSERT ON chakhan_sangjo.* TO 'chakhan_app'@'localhost';
   ```

   서버 계정에는 저장 권한만 줍니다. 조회는 관리자 계정으로 합니다.

3. `.env.example`을 `.env`로 복사하고 `DB_PASSWORD`에 위 비밀번호를 적습니다.

## 실행

```powershell
.venv\Scripts\python server.py
```

브라우저에서 http://127.0.0.1:8000 을 엽니다. `index.html`을 파일로 직접 열면 접수가 되지 않습니다.

## 신청 내역 보기

```sql
SELECT * FROM chakhan_sangjo.estimate_requests ORDER BY id DESC;
```

## 보유 기간이 지난 개인정보 삭제

화면에 보유 기간을 1년으로 안내하므로 정기적으로 실행해야 합니다.

```sql
DELETE FROM chakhan_sangjo.estimate_requests WHERE created_at < NOW() - INTERVAL 1 YEAR;
```

## 외부에 공개하기

[deploy/README.md](deploy/README.md)를 따라 AWS Lightsail에 올립니다. 공개 서버에서는 위의 삭제 작업이 매일 자동으로 실행됩니다.
