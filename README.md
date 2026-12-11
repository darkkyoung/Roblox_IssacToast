# FILAMENT — Toast Rush! (가칭)

**최신 수정 후보:** [SharedGriddle V2 XML Place](build/ToastRush-SharedGriddle-V2.rbxlx) · [조작 안내 및 한계](rebuild/PLAY-V2.md). 실제 Studio 및 신규 Luau 검증 대기. 아래 기존 빌드는 이전 조작 계약 기록입니다.

> Roblox 1~4인 협동 토스트 조리 게임. 기획 기준 v0.2 · 2026-12-07 (KST).
> **Phase 1-F · Windows Studio 재검수 후보** — P1E 실기에서 드러난 C0 오류와 손 모델 누락을 수정하고 주방을 일체형 작업대로 교체했습니다. 80개 자동 검사 통과. Studio 실기 미실행; Phase 2 보류.

## 공유 불판 리빌드

[Studio 실행 파일](build/ToastRush-SharedGriddle.rbxl) · [XML](build/ToastRush-SharedGriddle.rbxlx) · [소스·빌드 ZIP](build/ToastRush-SharedGriddle-project.zip) · [첫 주문과 검수 안내](rebuild/PLAY.md)

일반 이동 중 도마에서 재료를 손질해 바스켓을 채웁니다. 불판 앞에서 E를 눌러 개인 조리 뷰를 열고, 좌클릭을 누른 채 재료를 옮기고 E로 뒤집으세요. 움직이면 일반 이동으로 돌아갑니다. 햄치즈 한 개분의 초기 재고, 완성대 두 칸과 포장·전달, 세션 내 불판 확장을 검수할 수 있습니다.

## 직접 매장을 배치하려면: 기능형 프롭 Sandbox

[ToastRush-P1F-Sandbox.rbxl](build/ToastRush-P1F-Sandbox.rbxl) 또는 [XML](build/ToastRush-P1F-Sandbox.rbxlx)을 열고 F5. Baseplate에서 최대 4인이 공유하는 무제한 조리와 테스트 주문으로 바로 시작한다. **Explorer → Workspace → FunctionalProps**에서 Model 전체를 이동·회전·복제할 수 있다. [프롭 라이브러리](build/FunctionalProps.rbxmx), [개별 모델 17종](build/props), [배치 가이드](docs/FUNCTIONAL_PROPS.md), [검사 보고](docs/PROP_SANDBOX_REPORT.md), [Studio 검수표](docs/STUDIO_PROP_SANDBOX.md). Rojo 재빌드: `python3 scripts/check_props.py`.

## 기존 매장 게임을 실행하려면

1. [ToastRush-P1F.rbxl](build/ToastRush-P1F.rbxl) 또는 [XML 빌드](build/ToastRush-P1F.rbxlx)를 Roblox Studio에서 열고 **Play(F5)**. Rojo나 수동 배치가 필요 없습니다. 처음에는 자기 교실에서 시작합니다.
2. WASD/스틱으로 걸어 보세요. 주방은 **1인칭**, 거리는 **3인칭**으로 시작합니다. V/시점 버튼으로 전환합니다. **클릭·직접 탭은 작업, E·회수 버튼은 회수, Q·버리기 버튼은 자기 손의 물품만 폐기/도구 반납**입니다. 모바일 회수는 화면 중앙 점으로 겨냥합니다.
3. 교실의 초록 강조와 짧은 안내에 따라 첫 햄치즈 토스트를 만드세요. 마가린을 바른 후 바로 빵 통을 클릭해도 됩니다. 빵을 먼저 집었다면 민트색 PARK에 놓고 마가린을 바르세요. 받침에서 E를 누르면 도포구가 반납되고 같은 빵이 돌아옵니다. 빵·햄은 한 면 약 3초, 계란은 5초입니다. 계란틀은 약 3.75초부터 회수할 수 있습니다. 익은 재료를 조립대나 구운 아래 빵에 쌓고, 소스·위 빵을 얹으세요. 포장대에 놓기 → 클릭해 포장 → E로 회수 → 손님 클릭으로 제출합니다. 개인 연습에는 주문 만료나 영업 종료가 없습니다.
4. 거리에 나오면 간판의 난이도와 **현재 인원/정원**을 보세요. 원하는 가게 건물을 클릭합니다. 1인점은 바로 출발합니다. 2~4인점은 방장이 먼저 시작할 수 있고 정원이 차면 5초 후 출발합니다. 영업은 180초입니다. 연습은 거리에서 다시 할 수 있습니다.

**완료 기록:** Studio 기본은 현재 서버 메모리에만 저장합니다. Stop 후 새로 시작하면 처음부터 연습할 수 있습니다. 일반 서버는 별도 완료 플래그를 DataStore에 저장하도록 구현했으며 실제 서버 쓰기는 검증하지 않았습니다.

[새 주방 도면·치수](docs/KITCHEN_PHASE_1F.md) · [C0와 손 모델 원인 분석](docs/PHASE_1F_REPORT.md) · [Studio 재검수표](docs/STUDIO_PHASE_1F.md) · [자동 검사 로그](docs/qa/P1F-checks.txt) · [해시](docs/qa/P1F-SHA256.txt). P1부터 P1E까지의 이전 빌드는 보존했습니다.

## 개발용 재빌드

Python 3.10+ 및 [Rojo 7.7.1](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1), [Luau 0.743](https://github.com/luau-lang/luau/releases/tag/0.743)의 luau / luau-analyze / luau-compile, [rbxmk 0.9.1](https://github.com/Anaminus/rbxmk/releases/tag/v0.9.1)을 PATH에 두고 저장소 루트에서 `python scripts/check.py`를 실행하세요. Linux는 `python3 scripts/check.py`입니다. `toolchain.lock.json`에 검증한 도구 버전과 Linux 실행 파일 해시를 고정했습니다. Python -O 금지. 별도 로그인 없이 월드 생성, 분석·컴파일, 두 형식 빌드, 독립 바이너리 검사, Luau 테스트를 수행합니다. 개발 중 동기화는 `rojo serve default.project.json`으로 선택 가능합니다.

원본 문서의 8개 메뉴·예약 서버·성장/사건 관련 내용은 장기 기획입니다. 현재 실행 범위는 이 절과 Phase 1-F 보고서를 기준으로 합니다.

실제 한국식 토스트 메뉴 구성에서 영감을 얻어 주문을 받고, 철판에서 재료를 굽고, 조립·포장하여 손님에게 제공한다. 공용 로비에서 쉬움/보통/어려움 방을 선택하고 최대 4명이 같은 주방에서 협력한다. 혼자서도 시작할 수 있다.

## 문서 읽는 순서

| 문서 | 내용 |
|---|---|
| [게임 기획서](docs/GAME_DESIGN.md) | 목표, 플레이 루프, 조작, 난이도, 점수 |
| [메뉴·조리 설계](docs/RECIPES.md) | 8개 초기 메뉴, 재료 및 조리 규칙, 확장 |
| [기술 아키텍처](docs/ARCHITECTURE.md) | 서버 권위형 룸·주방, 상태 모델, 네트워크, 저장 |
| [확장 아키텍처](docs/EXTENSIBILITY.md) | NPC 행동, 상품, 돌발 사건, 매장/모드 확장 |
| [아트·에셋 설계](docs/ART_ASSETS.md) | 로비·주방 배치, 모델링 목록, 반입 계약 |
| [ROADMAP](ROADMAP.md) | Phase별 개발 순서 및 완료 기준 |
| [QA 체크리스트](docs/QA.md) | 실제 Studio/멀티/모바일/게시 테스트 |
| [Work 실행 지시서](work/PHASE_1.md) | 첫 기능 프로토타입 구현 요청 |
| [AGENTS](AGENTS.md) | 개발자 및 AI 작업 규칙 |
| [개발 이력](DEVLOG.md) | 결정·변경 기록 |

## 핵심 범위

- 공용 로비 → 난이도별 대기방 → 독립 주방(1~4명) → 조리 → 결과 → 로비 복귀.
- 공유 철판/재료/조립대, 역할 자율 분담, PC 및 모바일.
- 메뉴 8종을 초기 목표로 하고 햄치즈 1종으로 먼저 검증.
- 원본 브랜드의 로고·공식 이미지·매장 외관을 복제하지 않는다. 실제 메뉴의 재료 조합은 참고하되 공개 명칭과 상표 사용은 별도 검토.
- 긴 개발보다 실행 가능한 작은 단위의 검증을 우선한다. 낚시 프로젝트와 저장소/자산/코드를 분리한다.

## 확정 vs 제안

**확정:** 공용 로비, 난이도 쉬움/보통/어려움, 최대 4명 협동, 실제 토스트 메뉴 구성 참고, 가벼운 소형 프로젝트.

**설계 제안:** 가칭 Toast Rush!, 1인 시작 허용, 방장 시작/자동 출발, 자유 역할, 라운드 시간·목표·레시피 세부 수치, 초기 8종, 동일 Place 내 기능 검증 후 별도 Game Place로 출시. 사용자 승인 또는 플레이테스트로 조정한다.

현재 저장소 이름은 요청된 `Roblox_IssacToast`를 유지한다. 공식 이삭토스트 게임이라는 의미가 아니다. Roblox 계정/Place ID/결제 설정은 미정이며 공개 배포는 승인 전 수행하지 않는다.

## 장기 확장 방향
조리 게임에서 출발해 손님 행동·음식/음료 절도·진상 손님·특수 사건을 독립 모듈로 추가한다. 초기 MVP의 실제 콘텐츠는 유지하고 확장 기반만 Phase 1부터 적용한다. 세부 규칙은 미확정이다.

## 장기 제품 비전 (2026-12-09)
[PRODUCT_VISION.md](docs/PRODUCT_VISION.md): 전체 토스트 메뉴·다양한 조리 공정·배달/매장 성장·햄버거/피자/치킨/카페·협업 굿즈 팝업까지 확장하는 1~4인 매장 운영 게임 방향. 현재 P1B 범위 및 빌드는 그대로 유지한다.

[개인 설정 및 매장 운영 품질](docs/STORE_QUALITY.md): 개인별 감도·밝기·사운드·키 설정과 장기 위생/청소/별점/사건 대응 설계. 현재 구현은 아님.
