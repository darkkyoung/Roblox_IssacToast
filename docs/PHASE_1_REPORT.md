# Toast Rush! · Phase 1 구현 및 테스트 보고서

2026-12-07 KST · 기준 10016a16ec4bb342f917dad05c1d7a8626eed342 · feature/phase-1-functional-slice

**구현·두 형식 재빌드·자동 검사 통과. 실제 Studio 승인 대기.** 독립된 기본 Part만 사용한 단일 Place입니다. 로비와 난이도별 고정 주방 3개, 방당 1~4인입니다. 예약 서버, DataStore, 공개 게시, 수익화, 추가 메뉴 및 사건은 포함하지 않습니다.

## 파일 및 책임

| 경로 | 변경 |
|---|---|
| default.project.json, config/map.json, scripts/world.py, src/world.model.json | 로비 입구와 Spawn, 각 주방 37개 Part, 카메라/좌석/고객/시설 기준점, 스트리밍 비활성 |
| src/shared | Config, Catalog, CookingRules, Markers, Layout, Strings. 난이도/레시피/양면 시간/배치/표시 규칙 |
| src/server | Main·Bootstrap, RoomService·LocalTransport, MatchContext, ActionRouter·StationRegistry, ItemService·AssemblyRules, CustomerService·OrderService, RoundService·ScoreService, DomainEvents·IncidentRegistry |
| src/client | Main·Widgets, 개인 CameraController, InputController, KitchenView, OrderView. PC·모바일 동일 버튼 의도 |
| scripts/check.py, validate.py, decode.lua, tests/spec.luau | 빌드, 독립 바이너리 디코딩, 마커·내장 소스 대조, 모의 부팅·통합 검사 |
| build, toolchain.lock.json | 게임 파일·검사 로그·고정 버전 및 도구 해시 |
| README, ROADMAP, DEVLOG, docs | 실행법, 결정 기록, 실기 QA, 등록·확장 방법 |

## 동작 및 제안값

- 로비 카드 또는 입구 프롬프트로 참가. 난이도마다 한 방, 최초 방장, 4명 충원 시 5초 자동 출발. 이탈 시 카운트다운 취소, 차순위 위임. 주방은 마지막 복귀/이탈까지 잠깁니다.
- 180초, 목표는 진행 지표입니다. 4인 기준 목표/동시 주문/주문 제한시간은 쉬움 10/2/90초, 보통 16/4/60초, 어려움 24/6/45초. 시작 인원별 0.40·0.65·0.85·1.00을 곱해 올림. 도착 주기는 180/목표, 대기 주문이 없으면 다음 틱에 보충합니다.
- 양면 기준 식빵과 햄은 면당 3초, 계란은 5초. 허용 구간은 쉬움 80~170%, 보통 90~150%, 어려움 100~125%. 상한 초과는 탐. 식빵 두 장 사이에 계란·햄·체다·소스 각 하나. 손 하나당 1개, 포장대에 놓고 다른 사람도 수령 가능. 버터는 자동 표시만 합니다.
- 점수는 100 + 최저 면 품질에 따라 최대 30 + 남은 시간 비율로 최대 20. 실패 시 콤보 초기화. 마감과 같거나 늦으면 만료. 종료 시 완료/(완료+만료+오조립 시도)와 개인 조리·포장·제출을 표시하고 15초 후 자동 복귀합니다.
- 클라이언트는 명령·대상 ID·버전만 전송합니다. 서버에서 요청 순번/형식, 14회 버스트·초당 9회 보충, 소속·라운드·좌석 권한, 시설 능력, 손·슬롯 버전을 검증합니다. 개별 matchId에 종속된 ID를 발급하고 동기 처리 후 관찰자에게만 이벤트를 보냅니다. 다른 방의 조리 상태를 보내지 않습니다. 같은 Place의 지오메트리와 캐릭터는 물리적으로 같은 서버에 있습니다.
- 테스트용 확장 등록은 테스트에서만 주입하며 실제 classic은 빈 사건 목록입니다. [등록 절차](EXTENSIBILITY.md). GM·NPC 대리 명령은 제공하지 않습니다.

## 판정

| 검사 | 결과 | 범위 |
|---|---|---|
| Luau 분석 / 컴파일 | PASS | 실행 소스 27개. nonstrict, 엔진 전역 허용. Roblox API 전체 타입 보증 아님 |
| Rojo RBXL·RBXLX | PASS | 단일 Script/LocalScript, 각 형식 내장 소스 27개 일치 |
| 저장 좌표 | PASS | 123/123 Anchored Part·SpawnLocation, 12성분 CFrame/Size/회전. rbxmk로 바이너리 별도 디코딩, 0.0001 허용 오차. Position-only와 변위 오류 거부 |
| Luau 자동 검사 | PASS 35/35 | 아래 시험 및 [원문 로그](../build/checks.txt). 실제 엔진 아님 |
| 부팅·버튼 연결 | PASS (대체 객체) | XML 좌표와 production Main/Bootstrap, READY, 요청→서버, 재스폰·좌석. 별도 모의 UI로 버튼부터 결과 복귀까지. 주문 선택·카메라·렌더링은 대체 |
| 3난이도 × 1~4인 | PASS (12개 모의 시나리오) | 시간 제어, 양면 굽기·조립·포장·제출·공유 점수·자동/수동 귀환 |
| 무결성·격리 | PASS (로직) | 방장·정원·재전송·속도·잘못된 대상·타 세션·동시 배치/집기/제출·만료·이탈·인원 고정 |
| 확장 계약 | PASS (로직) | 테스트용 신규 레시피/시설/액션, 누락·중복 거부, 성공 알림 1회, 실패 무알림, 구독 오류 격리·종료 해제, OFF 동일 점수 |
| 실제 Studio 로드·F5·서버 READY | **미실행** | Linux 작업 환경에 Studio 없음. 런타임 통과를 주장하지 않음 |
| 실제 1/2/3/4인, PC·모바일 | **미실행** | 입력·물리·가독성·네트워크 지연·성능·실기 화면 미확인. 실제 스크린샷 없음 |

자동 검사에서 발견한 어려움 최소 익힘 경계 오차를 수정한 뒤 전체를 다시 실행했습니다. 서버 시각 기준이므로 실제 지연 환경에서 어려움 타이밍과 조작 편의는 검수 대상입니다. [Studio 실행표](STUDIO_PHASE_1.md)를 먼저 진행하세요.

## 빌드 SHA-256

- RBXL: `eb792fa25e3ddc2b0fbaefcbac93e14c5f30d2e4b47418bee78a59d1638ed267`
- RBXLX: `71be751189dbf65f3ca38a1f447cee7018a0ccf568d9c8cc62f52ff241d4a1d8`

최종 커밋과 PR은 전달 ZIP의 DELIVERY.md에 기록합니다.
