# Toast Rush v0.8.0 · p1 / p2 자동 측정판 Bench v1

[한 번에 받기](../build/ToastRush-v0.8.0-Bench-v1.zip) · [p1](../build/ToastRush-v0.8.0-p1-Bench-v1.rbxl) · [p2](../build/ToastRush-v0.8.0-p2-Bench-v1.rbxl) · [측정 코드](Recorder.luau) · [검사 로그](checks-v1.txt) · [SHA-256](SHA256SUMS-v1.txt)

## 가장 쉬운 사용법

1. ZIP을 풀고 p1-Bench-v1.rbxl을 Studio에서 열어 F5로 플레이하세요. 상단에 버전, 누적 평균 FPS, 최근 메모리 사용량이 나옵니다. 플레이어가 첫 게임 상태를 받고 5초가 지나면 기록을 시작합니다.
2. 같은 화면 크기, 그래픽 품질, 실시간 그림자 설정에서 **연습 토스트 1개 → 로비 → 싱글 쉬움에서 토스트 1개**를 해 보세요. P를 누르면 장면별 누적 결과가 뜨고 최신 값도 출력합니다. P를 다시 누르면 측정을 이어갑니다. 결과표를 볼 때도 주문과 조리는 계속됩니다.
3. Stop 후 p2-Bench-v1.rbxl에서 같은 방식으로 진행합니다. 한 번에 한 버전만 실행하세요. 전체 평균보다 같은 장면의 기록을 먼저 비교하세요. 4인 테스트는 활성 플레이어 창별로 세션이 달라집니다.
4. ZIP 안의 ToastRush-Compare-v1.html을 Chrome 또는 Edge로 엽니다. **로그 폴더 선택**을 누르고 Windows 폴더 선택 창의 주소창에 `%LOCALAPPDATA%\Roblox\logs`를 붙여 넣고 Enter를 누른 뒤 폴더를 선택하세요. 브라우저가 폴더 접근을 확인할 수 있습니다. 페이지는 선택한 파일을 PC에서만 처리하고 외부로 전송하지 않습니다.
5. 최근 로그 50개에서 각 버전의 최신 세션을 자동 선택합니다. 선택 상자에서 이전 기록도 고를 수 있습니다. 비교표 저장 버튼으로 CSV를 내려받을 수 있습니다. 공유할 때는 CSV나 결과표 캡처만 사용하세요. 원본 로그에는 다른 정보도 포함될 수 있습니다.

폴더에서 찾지 못하면 개별 .log 파일을 선택하거나 Studio의 출력 창에서 TRBENCH1로 검색하고 결과 줄을 복사해 HTML의 붙여넣기 칸에 추가하세요. 두 버전의 로그를 따로 추가해도 됩니다. 브라우저를 새로 고치면 다시 불러와야 합니다. Stop 시 마지막 이벤트가 실행된다는 보장이 없어 플레이 중 약 5초 간격, 구간 변경, 포커스 이탈, P 입력 때 누적 기록을 출력합니다. 마지막 수 초까지 남기려면 Stop 전에 P를 한 번 누르세요. 자동 기록에는 플러그인이나 HTTP 권한, DataStore가 필요 없습니다.

## 수치 해석

| 지표 | 계산 |
|---|---|
| 평균 FPS | 해당 구간 전체 프레임 수 ÷ 실제 집계 시간. 프레임별 FPS의 산술평균은 쓰지 않음 |
| 1초 최저 | 같은 장면에서 약 1초씩 겹치지 않게 나눈 완성 구간의 최저 FPS. 짧아서 창을 완성하지 못하면 — 표시 |
| 순간 최저 | 가장 긴 한 프레임의 시간(초)의 역수. 순간 끊김에 민감함 |
| 50ms+ | 50ms 이상 소요된 프레임 수. 길이가 다른 세션은 초당 빈도로 비교 |
| 평균·최대 MB | Stats:GetTotalMemoryUsageMb()로 약 1초마다 수집한 클라이언트 메모리 표본의 평균·최대. 모델 전용 수치가 아니며 표본 사이 순간 피크는 놓칠 수 있음 |
| 화면 조건 | 화면 크기와 그림자 설정을 확인하며 변경이 감지되면 mixed로 표시. 그래픽 품질 등 다른 설정은 직접 맞춰야 함 |

PreRender의 dt를 사용합니다. 창 포커스를 잃었을 때와 P 결과표를 보는 동안은 제외하고 복귀 첫 프레임도 건너뜁니다. 로비·대기·결과와 게임 모드, 인원, 난이도, 조리·이동·냉장고·손질 및 불판 칸수로 분류합니다. 방 또는 진행 단계(대기·플레이·결과·로비)가 바뀐 뒤 첫 1초는 장면 전환으로, 일반 게임 메뉴는 별도 구간으로 집계합니다. 전체에는 이 두 구간도 포함합니다. 냉장고처럼 짧은 장면에서는 메모리 표본이 없을 수 있습니다. P 표에는 전체와 오래 플레이한 구간 최대 10개, HTML에는 기록된 모든 구간이 나옵니다.

## 구현 및 검증

- 기존 [p1](https://github.com/darkkyoung/Roblox_IssacToast/commit/01f349d3cf3010c8ef444c380e22d9aba10dbcdf), [p2](https://github.com/darkkyoung/Roblox_IssacToast/commit/2f110133ab56c2e5f5954f8e52a850a99a607ab2) 원본과 일반 실행본을 유지했습니다. 측정본의 Main 끝에 동일한 Recorder.luau만 붙였습니다. 기존 p2의 Scenery 모듈 유무로 버전을 표시합니다. 이 코드는 Main의 지역 변수를 읽으므로 별도 LocalScript로 단독 설치하지 마세요.
- Luau VM에서 두 Main의 컴파일, 측정 수치 검증, PC 및 가로·세로 터치 대역별 14그룹 클라이언트 회귀를 통과했습니다. 생성된 바이너리와 XML의 내장 Main이 일치하고 바이너리는 각각 LocalScript 소스 1개 청크만 바뀌었습니다. ZIP에는 실행용 바이너리 두 개와 HTML 및 안내를 넣었습니다.
- Node의 DOM 대역에서 로그 파싱, 중복 제거, 최신 세션 선택, 붙여넣기, CSV, 모의 클라이언트 출력 연동을 확인했습니다. 실제 Studio, Windows 로그 수집, 브라우저 폴더 선택 UI와 실제 기기 FPS 및 메모리는 검수 대기입니다. Studio 자체 부하와 측정 표시 비용도 포함될 수 있습니다.
- 재현은 Linux에서 Python 3.10+, liblz4, Luau CLI 및 Node 22+로 진행합니다. 현재 브랜치에서 `python3 game/bench/build_bench.py`를 실행합니다. 두 버전의 game 소스를 각각 준비해 `python3 game/bench/test_recorder.py /tmp/p1/game /tmp/p2/game`을 실행합니다. 체크 결과의 입력값은 모의 데이터입니다.

[Roblox Studio 로그 위치](https://create.roblox.com/docs/studio/debugging#log-files) · [Stats](https://create.roblox.com/docs/reference/engine/classes/Stats#GetTotalMemoryUsageMb) · [PreRender](https://create.roblox.com/docs/reference/engine/classes/RunService#PreRender)
