# AWS Lightsail(서울)에 올리기

서버 1대에 웹 서버(Python), MySQL, HTTPS(Caddy)를 함께 설치합니다.

## 1. 서버 만들기 (AWS 화면에서)

1. [Lightsail](https://lightsail.aws.amazon.com)에 로그인하고 **인스턴스 생성**을 누릅니다.
2. 리전은 **서울(ap-northeast-2)**, 플랫폼은 **Linux/Unix**, **OS 전용 → Ubuntu 24.04 LTS**를 고릅니다.
3. 요금제는 퍼블릭 IPv4가 포함된 **메모리 1GB 이상**을 권합니다. 월 요금은 이 화면에 표시됩니다.
4. 만들어지면 인스턴스의 **네트워킹** 탭에서 두 가지를 설정합니다.
   - **고정 IP 연결**: 이 IP가 아래 명령의 `-Ip` 값입니다.
   - **IPv4 방화벽**에 **HTTPS(443)** 규칙 추가. HTTP(80)와 SSH(22)는 그대로 두고, MySQL(3306)은 열지 않습니다.
5. **계정 → SSH 키**에서 서울 리전의 기본 키(`.pem`)를 내려받아 `C:\Users\내이름\.ssh\` 폴더에 둡니다. 이 파일은 서버 열쇠이므로 공유하지 않습니다.

## 2. 설치 (내 PC의 PowerShell에서)

프로젝트 폴더에서 IP와 키 경로를 바꿔 실행합니다.

```powershell
powershell -ExecutionPolicy Bypass -File deploy\deploy.ps1 -Ip 1.2.3.4 -Key C:\Users\내이름\.ssh\키파일.pem
```

처음 접속할 때 나오는 질문에는 `yes`를 입력합니다. 끝나면 `http://서버IP`로 화면을 볼 수 있습니다. **도메인을 연결하기 전에는 암호화가 되지 않으므로 연락처 접수를 막아 둡니다.**

## 3. 도메인 연결

1. 도메인을 구입합니다(가비아, 후이즈, Route 53 등).
2. 도메인 업체의 DNS 설정에서 **A 레코드**를 추가하고 값으로 고정 IP를 넣습니다.
3. `nslookup 도메인`으로 고정 IP가 나오는지 확인합니다.
4. 도메인을 붙여 다시 실행합니다. HTTPS 인증서는 자동으로 발급되고 갱신됩니다.

```powershell
powershell -ExecutionPolicy Bypass -File deploy\deploy.ps1 -Ip 1.2.3.4 -Key C:\Users\내이름\.ssh\키파일.pem -Domain 도메인.co.kr
```

`www.도메인`은 포함되지 않습니다. 입력한 주소 하나만 연결됩니다.

## 화면이나 코드를 고친 뒤

2번 명령을 다시 실행하면 업데이트됩니다. 저장된 연락처와 연결한 도메인은 유지됩니다.

## 운영

서버에 접속: `ssh -i 키파일 ubuntu@서버IP`

| 할 일 | 서버에서 실행할 명령 |
|---|---|
| 신청 내역 보기 | `sudo mysql -e "SELECT * FROM chakhan_sangjo.estimate_requests ORDER BY id DESC"` |
| 웹 서버 로그 | `sudo journalctl -u chakhan-sangjo -n 50` |
| HTTPS 로그 | `sudo journalctl -u caddy -n 50` |
| 백업 목록 | `sudo ls -l /var/backups/chakhan-sangjo` |

매일 새벽 4시에 1년이 지난 신청을 지우고 DB를 백업합니다(7일 보관). 백업이 서버 안에만 있으므로, 서버 자체의 장애에 대비해 Lightsail의 **자동 스냅샷**도 켜 두세요. 지운 신청도 백업에는 최대 7일, 스냅샷에는 스냅샷 보관 기간만큼 남습니다.
