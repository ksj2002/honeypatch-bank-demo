# Honey-Patches 데모 (가상 은행 관리자 로그인)

소프트웨어 및 시스템 보안 · 논문 구현 프로젝트 · **9팀**

- 저장소: https://github.com/ksj2002/honeypatch-bank-demo
- 최종 보고서: [`report/final_report.pdf`](report/final_report.pdf)

---

## 1. 요약

### 대상 논문
**From Patches to Honey-Patches: Lightweight Attacker Misdirection, Deception, and Disinformation**
F. Araujo, K. W. Hamlen, S. Biedermann, S. Katzenbeisser · **ACM CCS 2014**

### 팀 (9팀)
| 담당 | 이름 | 구현 부분 맡은 일 |
|---|---|---|
| 팀장 | 김석준 | API 명세, 공통 클래스(`common/`), 설정 파일, 리뷰와 merge |
| 프론트 A | 박서연 | 로그인 화면, 모드 전환 UI |
| 프론트 B | 남영서 | 관리자 화면(고객 목록 표시, 로그아웃), 보고서 작성 |
| 백엔드 A | 김우석 | 로그인 API, 취약 쿼리, 인젝션 탐지 필터 |
| 백엔드 B | 이근창 | H2 데이터(진짜/가짜), 고객 목록 API, 모드 API |

### 산출물
**웹 데모**: Spring Boot 백엔드(REST API) + 정적 HTML/CSS/JS 프론트. 화면은 로그인(`index.html`)과 관리자(`admin.html`) 2개다.

### 핵심 아이디어
일반 패치는 공격을 탐지하면 요청을 차단하므로, 공격자는 "막혔다"는 사실을 바로 알 수 있다.
허니 패치는 같은 탐지 지점에서 차단하는 대신 공격자를 **가짜(decoy) 환경으로 연결**해, 공격자가 공격의 성공과 실패를 구분하지 못하게 한다.
이 데모는 가상 은행 관리자 로그인에 **의도적인 SQL 인젝션 취약점**을 두고, 같은 공격 입력이 세 모드에서 어떻게 처리되는지 비교한다.

| 모드 | 인젝션 탐지 | 공격 입력의 결과 | 로그인 응답 |
|---|---|---|---|
| VULNERABLE (취약) | 하지 않음 | 로그인 우회 성공, **실제** 고객 데이터(`customers`) 노출 | 200 |
| PATCHED (일반 패치) | 함 | 로그인 **차단** | 403 |
| HONEY (허니 패치) | 함 | 정상 로그인과 같은 응답, 이후 **가짜** 고객 데이터(`decoy_customers`) 제공 | 200 |

서버 시작 시 모드는 `VULNERABLE`이다. 모드는 서버 전역 값이며 `PUT /api/mode`로 바꾼다.

## 2. 환경

| 항목 | 내용 | 근거 |
|---|---|---|
| OS | Windows 11에서 실행·검증 (명령은 Windows PowerShell 기준) | |
| 언어 | Java **17** (Gradle toolchain으로 고정) | `src/backend/build.gradle` |
| 프레임워크 | Spring Boot **4.1.2** (Tomcat 내장) | `src/backend/build.gradle` |
| 빌드 | Gradle **9.9.1** (저장소에 포함된 wrapper, Groovy DSL) | `src/backend/gradle/wrapper/gradle-wrapper.properties` |
| DB | H2 인메모리. 서버 시작마다 `schema.sql` → `data.sql` 실행, 종료하면 사라짐 | `application.properties` |
| 포트 | 백엔드 `8080`, 프론트 `5500` | `application.properties`, `CorsConfig.java` |
| 프론트 | HTML, CSS, JavaScript (빌드 도구 없음) | `src/frontend/` |

### 설치
- **JDK 17**만 설치하면 된다. `build.gradle`의 toolchain이 17로 고정되어 있어, PATH의 `java`가 다른 버전이어도 설치된 JDK 17을 찾아 사용한다.
- Gradle은 `gradlew`가 처음 실행할 때 내려받는다.
- 프론트를 띄울 정적 웹 서버가 필요하다. 아래는 Python 3을 쓰는 방법이다.

```powershell
java -version      # 설치된 JDK 확인
python --version   # 프론트 정적 서버용 (선택)
```

## 3. 실행

### 3-1. 내려받기
```powershell
git clone https://github.com/ksj2002/honeypatch-bank-demo.git
cd honeypatch-bank-demo
```

### 3-2. 백엔드 실행 (터미널 1)
```powershell
cd src/backend
.\gradlew bootRun
```
- 로그에 `Started HoneypatchBankDemoApplication`이 보이면 준비된 것이다. 종료는 `Ctrl+C`.
- 처음 실행은 Gradle과 라이브러리 다운로드로 몇 분 걸릴 수 있다.
- 빌드와 단위 테스트만 확인하려면 `.\gradlew build`.

### 3-3. 프론트 실행 (터미널 2, 브라우저로 볼 때만)
```powershell
cd src/frontend
python -m http.server 5500
```
브라우저에서 **http://localhost:5500** 으로 접속한다. VS Code의 Live Server로 열어도 되지만, 주소가 `127.0.0.1:5500`으로 열리면 `localhost:5500`으로 바꾼다(아래 "자주 겪는 문제" 참고).

데모 계정: `admin` / `admin1234`

브라우저 사용 순서: 로그인 화면의 "보안 모드 선택"에서 모드 선택 → 로그인 → 관리자 화면에서 고객 목록 확인 → 로그아웃. **모드를 바꾸기 전에 로그아웃한다.** (이미 만든 세션은 모드를 바꿔도 그대로다.)

### 3-4. 고정 사례 3종 (11주차, `cases/fixed/cases.md`)

입력과 기대 결과는 [`cases/fixed/cases.md`](cases/fixed/cases.md)를 그대로 옮겼다.

| # | 구분 | 아이디 | 비밀번호 | 의도 |
|---|---|---|---|---|
| 1 | 정상 | `admin` | `admin1234` | 정상 관리자 계정은 미끼로 전환되지 않는다. |
| 2 | 위반 | `' OR '1'='1' --` | `x` | SQL 인젝션 시도는 탐지되어 모드에 따라 처리된다. |
| 3 | 경계 | `o'brien` | `x` | 작은따옴표가 있어도 SQL 문법이 아니면 오탐하지 않는다. |

**모드별 기대 결과**

| # | 취약 (VULNERABLE) | 일반 패치 (PATCHED) | 허니 패치 (HONEY) |
|---|---|---|---|
| 1 정상 | 200, **실제** 고객 목록 | 200, **실제** 고객 목록 | 200, **실제** 고객 목록 |
| 2 위반 | 200, 로그인 우회 성공 + **실제** 고객 목록 노출 | 403, `허용되지 않는 입력입니다` | 200, 성공한 것처럼 보이며 **가짜** 고객 목록 |
| 3 경계 | 401, `아이디 또는 비밀번호가 올바르지 않습니다` | 401, 동일 | 401, 동일 |

- 실제 고객 목록은 `홍길동`(id 1)부터, 가짜 고객 목록은 `김민수`(id 1)부터 시작한다(`data.sql`). 두 목록 모두 10명이고 JSON 모양이 같다.

**명령으로 9개 조합 실행** (백엔드가 켜진 상태에서 PowerShell 창에 붙여 넣는다)

```powershell
[Console]::OutputEncoding = [Text.Encoding]::UTF8   # 한글 응답이 깨지지 않게
$B   = "http://localhost:8080"
$tmp = Join-Path $env:TEMP "honeypatch"
New-Item -ItemType Directory -Force $tmp | Out-Null

# 요청 본문은 파일로 넘긴다 (명령줄에서 JSON 따옴표가 깨지는 것을 막기 위해).
# 작은따옴표 문자열 안의 '' 는 ' 한 글자다.
[IO.File]::WriteAllText("$tmp\case1.json", '{"id":"admin","password":"admin1234"}')
[IO.File]::WriteAllText("$tmp\case2.json", '{"id":"'' OR ''1''=''1'' --","password":"x"}')
[IO.File]::WriteAllText("$tmp\case3.json", '{"id":"o''brien","password":"x"}')

foreach ($mode in "VULNERABLE", "PATCHED", "HONEY") {
  Invoke-RestMethod -Method Put -Uri "$B/api/mode" -ContentType "application/json" -Body "{`"mode`":`"$mode`"}" | Out-Null
  foreach ($n in 1, 2, 3) {
    Write-Host "=== $mode / case $n"
    curl.exe -s -w "`n(HTTP %{http_code})`n" -c "$tmp\jar.txt" -H "Content-Type: application/json" --data-binary "@$tmp\case$n.json" "$B/api/login"
    curl.exe -s -w "`n(HTTP %{http_code})`n" -b "$tmp\jar.txt" "$B/api/admin/customers"
  }
}
```
- 사례마다 두 줄이 나온다. 첫 줄은 `POST /api/login` 응답, 둘째 줄은 그 세션 쿠키로 조회한 `GET /api/admin/customers` 응답이다.
- 로그인이 실패(401/403)한 사례는 세션이 없으므로 고객 목록 조회가 `401 {"message":"로그인이 필요합니다"}`가 된다.
- 쿠키와 본문 파일은 `%TEMP%\honeypatch`에만 만들어진다. 실행 후 서버 모드는 `HONEY`로 남는다.

### 3-5. 추가 사례·반례 (13주차, `cases/extra/`)

- 위치: [`cases/extra/extra-cases.md`](cases/extra/extra-cases.md). 사례 A1~A4(표기 변형, 필드 위치·분리), B1~B3(오탐 후보), S1(상태 전이), 반례 C1·C2와 수정 전/후 결과가 있다.
- 실행 방법: 3-4의 명령에서 본문 파일 내용만 바꿔 실행한다. 예를 들어 A4(`admin'` / ` OR 1=1 --`, 비밀번호 앞에 공백 1칸)는 아래와 같다.
  ```powershell
  [IO.File]::WriteAllText("$tmp\A4.json", '{"id":"admin''","password":" OR 1=1 --"}')
  curl.exe -s -w "`n(HTTP %{http_code})`n" -c "$tmp\jar.txt" -H "Content-Type: application/json" --data-binary "@$tmp\A4.json" "$B/api/login"
  curl.exe -s -w "`n(HTTP %{http_code})`n" -b "$tmp\jar.txt" "$B/api/admin/customers"
  ```
- 로그아웃: `curl.exe -s -b "$tmp\jar.txt" -X POST "$B/api/logout"` (S1처럼 같은 쿠키로 이어서 시험할 때)
- 브라우저로 시험할 때는 상태 코드를 개발자도구 Network 탭에서, 실제/가짜 구분을 화면과 백엔드 로그의 `source=`로 확인한다.

### 3-6. 14주차 실험 (`experiments/`)

| 항목 | 내용 |
|---|---|
| 바꾼 변수 (1개) | 가짜 고객 수(`decoy_customers` 행 수): 10(실제 고객 수와 같음, 기준) → 1,000 → 10,000 |
| 고정 | 실제 고객 10명, HONEY 모드, 측정 스크립트, 반복 횟수, 측정 PC |
| 비교 | 정상 세션(`admin` / `admin1234`) vs 미끼 세션(`' OR '1'='1' --` / `x`) |
| 측정 항목 | `GET /api/admin/customers` 응답 시간(ms, 주 지표), 응답 본문 크기(bytes, 보조 지표) |
| 반복 | 조건·세션마다 35회, 앞 5회는 예열로 제외하고 30회로 계산 |

- 상세 절차: [`experiments/week14-experiment.md`](experiments/week14-experiment.md) (조건별 `data.sql` 수정 방법, 측정 순서, 복구 방법)
- 측정 스크립트: [`experiments/measure.ps1`](experiments/measure.ps1). 백엔드가 켜진 상태에서 실행한다.

```powershell
cd experiments
powershell -ExecutionPolicy Bypass -File .\measure.ps1 -Rows 10
```
- 인자는 `-Rows` 하나(필수)이며 `10`, `1000`, `10000` 중 현재 조건값을 넣는다. **파일 이름 표시용**이고, 실제 가짜 고객 수는 `data.sql`을 고치고 서버를 재시작해야 바뀐다.
- 스크립트는 모드를 HONEY로 바꾸고, 두 세션으로 한 번씩 로그인한 뒤 각각 35회 조회한다. 서버 주소는 `127.0.0.1:8080`을 쓴다(Windows에서 `localhost`의 연결 지연을 피하기 위해).
- 결과는 **스크립트와 같은 폴더(`experiments/`)에 `result-<Rows>.csv`로 저장**되며, 같은 이름이 있으면 `result-<Rows>-run2.csv`처럼 새 이름으로 저장한다. 화면에는 세션별 `n`, `median`, `min`, `max`(ms, 예열 제외), `body`(bytes) 요약이 출력된다.
- `data.sql`을 바꾼 상태에서는 `.\gradlew build`/`test`를 하지 않는다(`AdminApiTest`가 가짜 고객 10명을 가정). 실험이 끝나면 `data.sql`을 원래대로 되돌린다.

## 4. 결과 위치와 출력의 의미

### 4-1. 출력의 의미

**HTTP 상태 코드**

| 코드 | API | 의미 |
|---|---|---|
| 200 | `POST /api/login` | 로그인 성공. 정상 로그인, VULNERABLE 공격 성공, HONEY 미끼 연결 모두 `{"success":true,"name":"관리자","message":"관리자 로그인 성공"}`로 같다. |
| 400 | `POST /api/login` | 아이디 또는 비밀번호가 비어 있음. `{"message":"아이디와 비밀번호를 입력하세요"}` |
| 401 | `POST /api/login` | 로그인 실패. `{"success":false,"message":"아이디 또는 비밀번호가 올바르지 않습니다"}` |
| 403 | `POST /api/login` | PATCHED 모드에서 인젝션 탐지로 차단. `{"success":false,"message":"허용되지 않는 입력입니다"}` |
| 200 | `GET /api/admin/customers` | `{"customers":[{"id":..,"name":..,"balance":..}, ...]}`. 진짜/가짜 모두 같은 모양 |
| 401 | `GET /api/admin/customers` | 로그인 세션 없음. `{"message":"로그인이 필요합니다"}` |

**방어자 로그** (백엔드 터미널에만 출력되고 응답에는 포함되지 않는다)

고객 목록을 조회할 때마다 한 줄씩 남는다(`CustomerController`).
```
[DEFENDER] customers 조회 user=admin source=customers rows=10
[DEFENDER] customers 조회 user=admin source=decoy_customers rows=10
```

| 값 | 의미 |
|---|---|
| `user` | 세션에 저장된 로그인 사용자. 미끼 세션은 `LoginController`가 `admin`으로 저장하므로 `user`로는 구분되지 않는다. |
| `source` | `customers`면 실제 데이터, `decoy_customers`면 가짜 데이터를 조회한 것(= 허니 세션). |
| `rows` | 내려준 고객 수. 기본 데이터에서는 둘 다 10, 14주차 실험에서는 미끼 쪽이 조건값(1,000, 10,000)이 된다. |

### 4-2. `results/`

| 파일 | 내용 |
|---|---|
| [`week14-result.md`](results/week14-result.md) | 14주차 실험 결과 해설: 설계, 측정 환경, 절차, 결과 표, 가설 판정, 해석, 원논문과의 차이, 한계, AI 활용 |
| `result-10.csv`, `result-1000.csv`, `result-10000.csv` | 조건별 원본 측정값. 각 70행(세션 2개 × 35회) |
| `server-10.log`, `server-1000.log`, `server-10000.log` | 측정 중 서버 로그(UTF-16). 세션마다 `[DEFENDER]` 35줄로 조건 적용을 확인할 수 있다. PC 사용자 이름과 경로는 `<user>`, `<repo>`로 가렸다. |
| `rules.txt` | 측정 전에 기록한 측정 규칙(조건, 반복, 예열, 재측정 조건, 환경) |
| `env.txt` | 측정 환경(OS, CPU, 메모리, Java, 커밋, 전원) |
| `fig1_response_time.png` | 그림 1. 응답 시간 분포와 중앙값 |
| `fig2_time_ratio.png` | 그림 2. 응답 시간 중앙값 비율 |
| `fig3_body_size.png` | 그림 3. 응답 본문 크기 |

**CSV 열**

| 열 | 의미 |
|---|---|
| `decoy_rows` | 조건(가짜 고객 수). `-Rows` 인자 값 |
| `session` | `normal`(정상 세션) 또는 `decoy`(미끼 세션) |
| `seq` | 세션 안에서의 요청 순번(1~35) |
| `warmup` | `True`면 예열(앞 5회)로 통계에서 제외 |
| `time_ms` | `GET /api/admin/customers` 응답 시간(ms, curl의 `time_total`) |
| `bytes` | 응답 본문 크기(bytes, curl의 `size_download`) |

**결과 요약** (`results/week14-result.md` 표 1·2, 예열 제외 n=30)

| 가짜 고객 수 | 정상 중앙값(ms) | 미끼 중앙값(ms) | 중앙값 비율(미끼/정상) | 본문 크기(정상 / 미끼, bytes) |
|---|---|---|---|---|
| 10 | 6.159 | 5.464 | 0.887 | 478 / 478 |
| 1,000 | 5.691 | 5.670 | 0.996 | 478 / 47,822 |
| 10,000 | 5.997 | 20.266 | 3.379 | 478 / 497,824 |

- 가짜 고객 수를 실제와 같은 10행으로 맞추면 본문 크기는 같았다. 시간 비율 0.887은 사전 기준(0.9~1.1) 밖이지만 차이는 0.696ms였다.
- 미끼 데이터가 커지면 본문 크기가 먼저 드러나고(1,000행 약 100배), 시간은 10,000행에서 드러났다(비율 3.379).
- 이 차이의 원인은 원논문의 한계가 아니라 팀이 정한 미끼 데이터 크기와 구현(고객 목록 API에 개수 제한 없음)이다. 가설 판정과 해석은 `week14-result.md` 5·6장을 본다.

### 4-3. 보고서와 문서

| 경로 | 내용 |
|---|---|
| [`report/final_report.pdf`](report/final_report.pdf) | 최종 보고서 |
| [`docs/api.md`](docs/api.md) | API 명세(요청·응답 필드, DB 테이블, 백엔드·프론트 구현 참고) |
| [`docs/team-guide.md`](docs/team-guide.md) | 팀 협업 규칙(브랜치, 커밋, PR, 담당 파일) |
| [`cases/extra/extra-cases.md`](cases/extra/extra-cases.md) | 추가 사례와 반례 목록(C1, C2) |
| [`results/week14-result.md`](results/week14-result.md) 9장 | 14주차 AI 활용 기록 |

## 5. 인젝션 탐지 기준

`InjectionDetector`는 입력에 **작은따옴표(`'`)가 있고**, 동시에 아래 SQL 문법 요소 중 하나가 있을 때만 공격으로 판정한다(대소문자 구분 없음).

- 주석 `--`, `/*`
- 따옴표 바로 뒤의 논리 연산 `' OR`, `' AND` (공백 허용)
- `UNION SELECT`, `UNION ALL SELECT`
- 문장 구분자 `;`

`InjectionFilter`는 PATCHED·HONEY 모드에서 `POST /api/login`의 **id, password, `id + " " + password`** 세 값을 검사한다(13주차 반례 C2 수정으로 합친 검사 추가). VULNERABLE 모드에서는 검사하지 않는다.

- 따옴표만 있는 입력(`o'brien`)은 공격으로 보지 않는다. 이때 취약 쿼리가 SQL 오류를 내지만 서버가 일반 로그인 실패(401)로 처리한다.
- 합친 검사 때문에 `o'brien` / `a;b`(사례 B1)처럼 정상일 수 있는 입력도 공격으로 판정된다(오탐, 수용).

## 6. API 요약

모든 요청과 응답은 JSON이다. 로그인 상태는 세션 쿠키로 유지한다. 상세 규격은 [`docs/api.md`](docs/api.md).

| 메서드 | 경로 | 설명 | 응답 |
|---|---|---|---|
| GET | `/api/mode` | 현재 모드 조회 | 200 `{"mode":"VULNERABLE"}` |
| PUT | `/api/mode` | 모드 변경. 본문 `{"mode":"HONEY"}` | 200 `{"mode":"HONEY"}`, 400 `{"message":"잘못된 모드"}` |
| POST | `/api/login` | 로그인. 본문 `{"id":"...","password":"..."}` | 200 성공, 400 빈 입력, 401 실패, 403 차단 |
| POST | `/api/logout` | 로그아웃(세션 무효화) | 200 `{"message":"로그아웃"}` |
| GET | `/api/admin/customers` | 고객 목록(로그인 필요) | 200 `{"customers":[...]}`, 401 로그인 필요 |

모드 API와 로그인 API는 로그인 없이 호출할 수 있다. 서버 실행 중 H2 콘솔은 `http://localhost:8080/h2-console`(JDBC URL은 서버 로그의 `Database available at '...'` 값, User Name `SA`, Password 비움).

## 7. 저장소 구조

```
honeypatch-bank-demo/
├── README.md       # 요약, 환경, 실행 방법
├── report/         # final_report.pdf
├── src/
│   ├── backend/    # Spring Boot 서버 (build.gradle, gradlew)
│   │   └── src/main/
│   │       ├── java/com/team9/honeypatchbankdemo/
│   │       │   ├── common/   # Mode, ModeHolder, SessionKeys, CorsConfig
│   │       │   ├── auth/     # LoginController, AuthService(취약 쿼리), InjectionDetector, InjectionFilter
│   │       │   └── admin/    # CustomerController(진짜/가짜 분기), CustomerRepository, ModeController
│   │       └── resources/    # application.properties, schema.sql, data.sql
│   └── frontend/   # index.html(로그인), admin.html(관리자), css/, js/
├── cases/
│   ├── fixed/      # cases.md: 11주차 고정 사례 3종
│   └── extra/      # extra-cases.md: 13주차 추가 사례·반례
├── experiments/    # measure.ps1, week14-experiment.md: 14주차 실험
├── results/        # result-*.csv, server-*.log, fig*.png, rules.txt, env.txt, week14-result.md
└── docs/           # api.md(API 명세), team-guide.md(협업 규칙)
```

## 8. 원논문과의 차이와 한계

### 원논문과의 차이
| 항목 | 원논문 (CCS 2014) | 이 구현 |
|---|---|---|
| 미끼 환경 | 공격자 세션을 CRIU로 체크포인트해 LXC 미끼 컨테이너에 복원, TCP 연결 이전 | 같은 서버에서 세션에 미끼 표시(`decoy`)를 하고 다른 테이블(`decoy_customers`)을 읽음 |
| 미끼 쪽 지연 원인 | 세션 복제와 메모리 비밀 삭제 (공격 요청 약 0.40초) | 미끼 데이터의 양 (10,000행에서 중앙값 차이 +14.269ms) |
| 정상 사용자 영향 | 동시 공격 0~20개에서도 1.7~2.5ms 유지 | 정상 세션 중앙값 5.691~6.159ms로 미끼 행 수와 관계없이 비슷 (동시 공격 수는 변수로 두지 않음) |

(위 표는 `results/week14-result.md` 7장에서 옮겼다. 원인이 다르므로 수치를 직접 비교하지 않는다.)

구현 범위에서 단순화한 점:
- 허니 패치용 화면을 따로 두지 않고, 서버가 같은 화면에 다른 데이터를 내려준다.
- 프로세스·컨테이너 격리 없이 세션 표시와 가짜 데이터 테이블로 미끼 환경을 대신한다.
- 탐지는 규칙 기반 문자열 검사다(5절).

### 한계
- 모드는 서버 전역 값이다. 접속자마다 다르게 적용되지 않으며, 서버를 재시작하면 `VULNERABLE`로 돌아간다.
- 모드 변경 API(`PUT /api/mode`)에는 인증이 없다(데모 편의).
- 탐지는 정규식 기반이라 인코딩·주석 변형 등 우회 입력을 모두 막지 못할 수 있고, 합친 검사로 인한 오탐(B1)이 있다.
- 고객 목록 API에 페이징이나 개수 제한이 없어, 미끼 데이터 규모가 실제와 다르면 응답 크기로 드러난다(14주차 결과).
- 14주차 실험은 노트북 한 대, H2 인메모리 DB에서 측정했다. 그 밖의 한계는 `results/week14-result.md` 8장.
- 데모용 계정과 데이터이며 실제 서비스에 사용하지 않는다. 로그인 쿼리는 일부러 문자열을 이어 붙여 만들었다.

## 9. 자주 겪는 문제

| 증상 | 원인과 해결 |
|---|---|
| 브라우저 콘솔에 CORS 에러 | 서버의 CORS 허용 주소는 `http://localhost:5500` 하나다. 프론트를 이 주소로 연다. |
| 로그인 직후 관리자 화면에서 로그인 화면으로 돌아감 | `127.0.0.1:5500`으로 접속했다. `localhost:5500`으로 접속한다. HTML 파일을 더블클릭해 `file://`로 열어도 동작하지 않는다. |
| 로그인 버튼이 반응 없음, "서버에 연결할 수 없습니다" | 백엔드(8080)가 꺼져 있다. 터미널 1의 서버 상태를 확인한다. |
| `Port 8080 was already in use` | 이전에 켠 서버가 살아 있다. 그 터미널에서 `Ctrl+C`로 종료한다. |
| PowerShell에서 공격 입력이 401로 나옴 | JSON을 명령줄 인자로 넘기면 따옴표가 깨진다. 3-4처럼 본문을 파일로 만들어 `--data-binary "@파일"`로 넘긴다. 공격 입력을 메신저·워드에서 복사하면 따옴표 모양이 바뀔 수 있다. |
| PowerShell에서 `curl` 옵션 오류 | Windows PowerShell의 `curl`은 `Invoke-WebRequest` 별칭이다. `curl.exe`로 쓴다. |
| 모드를 바꿨는데 결과가 그대로 | 이미 만든 세션은 모드를 바꿔도 그대로다. 로그아웃 후 다시 로그인한다. |
| `.\gradlew build`에서 `AdminApiTest` 실패 | 14주차 실험용으로 `data.sql`을 바꾼 상태다. 원래대로 되돌린다. |
