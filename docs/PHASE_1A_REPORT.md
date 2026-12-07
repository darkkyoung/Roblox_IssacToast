# Toast Rush! · Phase 1-A 구현 및 검증

2026-12-08 KST · [Draft PR #1](https://github.com/darkkyoung/Roblox_IssacToast/pull/1) · `feature/phase-1-functional-slice`

기준 HEAD `eb7a106d3e1126d64b84b10224a1fe00d12df9dc` · main `10016a16ec4bb342f917dad05c1d7a8626eed342`. 이번 검수 파일은 **ToastRush-P1A**다. 이전 P1 두 파일과 checks.txt는 그대로 보존했다. main 병합, Roblox 게시, 수익화 없음.

## 플레이 방식과 변경 범위

- 세 난이도 주방을 각각 실내 매장으로 구성했다. 출입구와 대기 구역, 카운터, 2×6 철판, 식재료와 소스, 조립대 두 곳, 양도용 받침대 두 곳, 포장대와 폐기통이 있다. 별도 에셋은 없다.
- 고정 캐릭터·상공 카메라·조리 버튼 패널을 제거했다. 기본 1인칭 이동, 중앙 조준과 클릭/E, Q 보조 동작, 직접 탭을 사용한다. 조준 광선은 캐릭터와 손에 든 모형을 무시한다. 실제 식품과 재료통, 조립물, 철판 틈, 손님 몸체를 작업 키로 해석한다.
- 서버가 부여한 ID별로 현재 손과 작업대에 필요한 모형만 표시한다. 내 손은 카메라 기준, 동료 손은 R6/R15 손 기준이다. 식빵·햄·옥수수 계란은 각 면이 독립적으로 변색하며 뒤집기와 탄 연기를 표시한다. 버터는 자동 도포, 종이는 포장대 사용 시 자동 적용한다. 소스는 병에서 조립물 위 줄무늬로 바뀐다.
- 기본 블록 아바타형 손님은 주문 번호를 달고 입장한다. 직접 상호작용은 그 손님의 주문, 카운터는 선택된 주문이다. 서버 수령 기록이 있는 손님만 포장품을 받고 퇴장한다.
- 한 매치에서 작업 키 24개를 허용한다. 실제 캐릭터 생존·방 배정·작업대 가장자리 거리(수평 6.5 studs, 수직 5 이내), 손/슬롯 점유 버전과 각 아이템 revision, 시설 능력, 주문과 재료를 서버가 검증한다. 같은 키 충돌은 먼저 처리된 한 요청만 유효하다. 클라이언트는 점수·레시피·지급 결과를 정할 수 없다.
- 기존 햄치즈 수량, 양면 조리 기준, 점수·인원 보정, 주문 만료, 180초 라운드, 사건 비활성 정책 유지. 캐릭터 이동 자체의 부정행위 탐지, 물리 드래그, 추가 콘텐츠와 외부 사운드는 범위 밖이다.

## 검증 결과

| 검사 | 결과 | 근거와 범위 |
|---|---|---|
| 변경 전 기준선 | PASS | 지정 HEAD의 35건, 123개 좌표. 사용자 확인은 P1의 Windows READY / Client connected에 한정 |
| Luau 분석·컴파일 | PASS | 31개 소스, Luau 0.743 |
| Rojo 7.7.1 빌드 및 rbxmk 0.9.1 독립 디코드 | PASS | 두 파일 각 228개 CFrame 12성분·크기·고정 및 소스 31개 일치. 서버·클라이언트 진입점 각 1개. Position 단독/변위 결함 거부 |
| 기존 시나리오 35개 | PASS | 이전 고정 위치·화면 버튼·부품 수·버전 전제를 새 입력과 월드에 맞춤. 3난이도 × 1~4인, 방 격리, 레시피 오류, 타이머, 점수, 재전송, 확장 계약 포함 |
| 추가 7개 | PASS | 대상 등록, 거리/생존, 인계 경쟁과 버전 위조, 4인 분업과 단일 수령, 양면·뒤집기·연기·폐기, 스택·포장·손님 퇴장, 마우스·터치 분기와 카메라 복원 |
| 서버 부팅·클라이언트·표시 모델 | 모의 PASS | 실제 진입 코드와 표시 모듈을 Luau CLI에서 API 대체 객체로 실행. 좌표·입력 이벤트는 테스트가 제공 |
| Studio F5, 실제 1/2/4인, 모바일, 화면·음향 | 미실행 | 이 환경에는 Roblox Studio가 없다. 렌더링, 조준선과 탭 위치, 캐릭터 충돌, 네트워크 복제·지연은 실기 확인 필요 |

총 **42/42**. [검사 원문](../build/checks-1A.txt) · [실기 검수](STUDIO_PHASE_1A.md). 재현: 잠금 파일의 도구를 PATH에 둔 뒤 저장소 루트에서 `python3 scripts/check.py`.

## 빌드 SHA-256

- ToastRush-P1A.rbxl: `b8ccbf2173d490c8e1c9623a652632c066edbfd1f22165a3dc5fbb01c79bf674`
- ToastRush-P1A.rbxlx: `3cea97484b2579002ef8ec6d08423fff6ffa613c60edbaa37304493a6a3e1e17`

## 변경 파일

- 월드/빌드: `config/map.json`, `scripts/{world,validate,check}.py`, `src/world.model.json`, `default.project.json`, `.luaurc`, `build/ToastRush-P1A.rbxl[x]`, `build/checks-1A.txt`.
- 클라이언트: `src/client/{Main.client,CameraController,InputController,WorldInput,KitchenView,FoodModels,CustomerView,OrderView}.lua`.
- 공용/서버: `src/shared/{Interaction,Layout,Markers,Strings}.lua`, `src/server/{Bootstrap,Main.server,LocalTransport,RoomService,MatchContext,ItemService,OrderService,StationRegistry}.lua`.
- 검증/문서: `tests/{spec,interactive}.luau`, README, ROADMAP, DEVLOG, docs의 ARCHITECTURE, QA, PHASE_1A_REPORT, STUDIO_PHASE_1A.
