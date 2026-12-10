# 확장 아키텍처 v0.2 — 매장 운영과 돌발 사건

### 1-E에서 추가된 경계

storeId와 업종/난이도/정원/템플릿/필지는 config/stores.json에서 정의한다. 공개 매장과 개인 교실의 물리 복제는 KitchenInstances, 회원 자격은 RoomService, 지속되는 최초 완료 여부는 PlayerProfile의 read/write 어댑터가 담당한다. 지도·조작 설정을 바꿔도 아이템·주문 검증 방식은 같다. 신규 업종, 예약 서버 및 설정 저장은 구현하지 않는다.

### Sprint 1에서 검증한 확장점

Catalog의 직접 가열·도포 선행·틀에서 굳히기는 같은 철판의 서로 다른 공정이다. StationRegistry가 허용 액션을 등록하며 검사는 해당 서버 핸들러에서 수행한다. 햄치즈의 시작/끝 빵 규칙은 해당 조립 프로파일(edge) 속성이다. 재료 수량, 권장 순서, 가열 시간이 없는 품목도 카탈로그에서 별도로 표현한다. 등록용 테스트 품목은 플레이 메뉴가 아니다. 향후 다른 가열기나 조립 방식은 해당 시설과 작업 핸들러를 추가한다. 현재 실제 영업 품목은 햄치즈 하나다.

2026-12-07. 사용자 요구: 향후 음식 가로채기, 음료 절도 단속, 진상 손님 및 보스 사건을 쉽게 추가할 수 있는 구조. 초기에는 기존 1~4인 조리 MVP를 유지하며 실제 사건의 규칙/보상/전투 방식은 미확정이다.

## 1. 확장 지도

| 콘텐츠 | 독립 확장 지점 |
|---|---|
| 토스트, 음료, 사이드 | Product/RecipeCatalog, StationRegistry |
| 다른 손님의 음식 가로채기 | CustomerBehavior, ItemService, IncidentRegistry |
| 음료 몰래 가져가기 | 상품 결제/수령, 진열대, CustomerBehavior |
| 진상 손님과 보스전 | IncidentRegistry, RoundService, InteractionRegistry |
| 정전, 철판 고장, 단체 주문 | 사건 모듈, 시설/주문 공개 API |
| 새 매장, 팀 배틀 | MapDefinition, ModeDefinition |

## 2. 모듈 경계

```mermaid
flowchart TD
 P[플레이어 입력 / 서버 NPC] --> A[ActionRouter / 검증]
 A --> K[Item / Cooking / Assembly]
 A --> O[Customer / Order / Handoff]
 A --> I[Interaction / Incident]
 K --> E[커밋 후 DomainEvents]
 O --> E
 I --> E
 E --> U[상태 복제 / UI]
 E --> D[선택적 사건 감독]
 D --> A
 K --> R[Round / Score API]
 O --> R
 I --> R
```

- MatchContext: 매치별 상태, 시간, 모드, 서비스 수명 및 정리. 모듈 전역 mutable 상태 금지.
- ItemService: 고유 물품 ID, 위치, 점유, 이동/소비. Phase 1 IngredientService가 이 책임을 수행해도 됨. 완성 음식/음료/상품으로 확장 가능.
- CookingRules / AssemblyRules: 고객/사건 모듈에 의존하지 않는 순수 조리 규칙.
- CustomerService / OrderService: customerId, orderId를 각각 관리하고 연결. 초기에는 고객 등록/대기/퇴장만 필요하며 AI는 후속.
- StationRegistry / InteractionRegistry: 안정 ID, 시설 유형/능력 및 명령 등록. PC/터치 입력과 서버 NPC는 공통 도메인 API 사용, NPC 명령은 서버 내부 권한으로만 수행.
- IncidentRegistry / Director: 후속 사건 등록/스케줄링. Phase 1은 빈 등록소 또는 비활성 테스트 fixture만. 범용 ECS/플러그인 엔진이나 보스 AI를 선행 구현하지 않는다.
- ScoreService / RecordStore: 점수와 기록의 단일 소유자. 사건 모듈은 명시적 API로 보상/벌점 요청.
- Client: 카메라/입력/조리 화면/고객 알림 분리. 표시용 3D 모델과 권위 데이터 분리.

서비스는 공개 API와 안정 ID로 통신하며 원본 mutable table 공유 및 순환 require 금지. 의존성은 생성 시 주입한다. 기존 로비/예약 서버/Studio LocalTransport 계약 보존.

## 3. 최소 데이터 계약

| 개체 | 필드 예시 |
|---|---|
| Customer | customerId, matchId, status, orderId, behaviorId |
| Order | orderId, customerId, recipeId, deadline, state |
| Item | itemId, definitionId, kind, locationRef, revision |
| Station | stationId, type, capabilities, slotIds, enabled |
| Incident | incidentId, definitionId, matchId, state, deadline, revision |
| Match | matchId, modeId, rulesVersion, difficulty, roster, phase |

물품의 현재 점유(heldBy), 지정 고객(reservedForCustomerId), 결제 및 수령 상태는 서로 다르다. 같은 메뉴를 주문한 고객도 ID로 구분한다. Phase 1은 기존 Ingredient/Sandwich 구조에 공통 ID/위치/점유 계약을 적용하고 고객/주문을 연결하면 충분하다. 미래 필드와 재고/결제 엔진을 모두 선행 구현하지 않는다. 직접 제출은 이후 handoff/결제 단계를 추가할 수 있는 서비스 API로 유지한다.

## 4. 명령과 이벤트
- ActionRouter는 기존 remote envelope를 재사용. actionId, payload validator, handler 등록. 서버에서 요청자/매치/대상/상태/거리 또는 조리 뷰 권한/빈도를 검증하고 상태 변경은 yield 없이 확정. 클라이언트가 NPC 신원을 주장할 수 없음.
- 커밋 후 이벤트 후보: CustomerArrived, OrderCreated, ItemMoved, OrderServed, OrderExpired, RoundStarted, RoundEnded. envelope: matchId, eventId, type, serverTime, revision, payload. 안정 ID만 공유.
- 구독자는 다른 서비스 상태를 직접 바꾸지 않고 공개 command API 또는 후속 큐 사용. 이벤트는 이미 발생한 사실이며 재실행 명령이 아님. 중복/무한 재귀 방지, 구독 오류 격리, 매치 종료 시 타이머/구독 해제. 전체 Event Sourcing은 불필요.
- UI는 snapshot/delta/알림 소비. 새 액션은 서버 검증 우회 금지.

## 5. 향후 사건 사례 (미구현)
### 음식 가로채기
B의 주문 완성품을 수령대에 둔다. A의 NPC 행동이 AttemptTakeItem을 요청. 정상 수령은 예약/소유권 검증으로 차단되고, 사건 권한이 있는 NPC만 별도의 도난 시도 상태를 만든다. 팀에 제지 기회가 생겨 Intervene으로 해결. 성공/실패 단일 확정, 물품과 점수는 기존 API 이용. 다른 고객 주문이 완료된 것으로 오인하지 않는다.
### 음료 절도
Drink 제품과 DisplayShelf 시설, 결제/수령 상태 추가. 미결제 상품을 들고 나가려는 NPC에 사건 경고 및 제지 목표 생성. 결제와 절도 확정의 경쟁은 서버에서 단 한 번 결론. 토스트 조리 규칙 변경 불필요.
### 진상 손님 보스 사건
과장된 만화풍 난동과 반복 민원, 협동 대응/제지 미니게임. 사건 자체는 Prepare → Active → Resolved/Failed → Cleanup. 주문 지속/일시 중지, 타이머/시설/카메라 복구 정책을 정의. 실제 전투 방식은 별도 기획·Roblox 콘텐츠 정책 검토 후 결정. 기존 조리 루프에 보스 로직 삽입 금지.

## 6. 모드/버전/맵
Catalog/registry에 명시적 등록, 중복 ID/누락 참조 검사. modeId, rulesVersion, difficulty, menuPool, enabledIncidentIds는 서버가 매치 시작에 고정. 기본 classic 모드에서 사건 OFF. 이후 chaos/event 모드 및 기록을 분리. 영속 기록은 modeId/rulesVersion 포함 또는 비랭크 처리하며 기존 기록을 삭제/혼합하지 않는다. 맵과 시설의 안정 ID/marker/capability 유지; 음료 진열대, 고객 수령대, 출구, 사건 대응 공간은 실제 필요 시 추가.

## 7. Phase 1의 최소 확장성 검증
기존 1~4인 조리 구현 + 매치별 MatchContext + 고객/주문 연결 + 공통 ID/위치 + 등록형 action/시설 + 최소 커밋 후 이벤트 + classic 모드/빈 사건 등록소.
테스트 전용 incident subscriber가 OrderServed 뒤 알림 한 번만 발생하는 예제로 확장 계약을 검증한다. 실패/중복 제출 알림 없음, 두 매치 격리, 구독 오류 격리 및 종료 해제, 기능 OFF 시 기존 결과 동일. 테스트 fixture는 라이브에서 등록 금지.
새 레시피와 테스트 사건 등록 시 기존 CookingRules/AssemblyRules/Order 판정을 수정하지 않아야 한다. 실제 절도/음료/진상/보스/시설 고장 콘텐츠는 이번 단계에 구현하지 않는다. 실제 Studio 조리와 1~4인 QA 우선. 새 모듈 등록 방법을 문서화한다.

## 8. Phase 1 구현의 등록 방법

1. 기존 재료로 메뉴를 추가하려면 shared/Catalog.new의 register에 고유 recipeId, 수량표, 기본 점수를 등록하고 Config.menuPool과 Strings의 양 언어에 ID를 넣습니다. 기본 빵 2장 규칙을 유지합니다. 다른 조리 방식은 별도 설계가 필요합니다.
2. 새 시설은 config/map.json 및 scripts/world.py에 안정 marker를 정의하고 StationRegistry에 시설 유형, action capability, slot 경로를 등록합니다. ActionRouter.register(id, validator, handler)에 검증과 동기 처리기를 주입합니다. validateLinks가 미등록 명령을 거부합니다. 클라이언트는 InputController를 통해서만 요청하며 서버가 정한 사용자·match·좌석 검사를 통과해야 합니다.
3. 테스트에서만 D의 얕은 복사본에 install(catalog, stations, router, incidents)을 주입합니다. IncidentRegistry.register(id, function(subscribe) ... end)에서 subscribe("OrderServed", observer)로 등록하고 복사한 Config.enabledIncidentIds에 id를 넣습니다. 테스트 예시는 tests/spec.luau의 test-only incident 항목입니다. 실제 Main은 install이나 fixture를 싣지 않고 classic의 활성 목록도 비어 있습니다.
4. 관찰자는 커밋이 끝난 뒤 동결된 이벤트의 ID만 받습니다. yield/오류를 격리하며 콜백 도중 재진입을 막습니다. subscribe의 반환 함수로 해제하거나 종료 시 일괄 해제합니다. 영속 저장이나 외부 I/O를 콜백 안에 넣지 않습니다. 별도 서버 NPC 입력 경로는 아직 없고 클라이언트 신원 필드는 거부합니다.
5. scripts/check.py로 전체 회귀를 실행하세요. 신규 레시피·시설·액션·구독의 정상/거부, 서로 다른 매치와 종료 정리, 기능 OFF 결과까지 확인합니다.

## 9. Phase 1-B 레시피북 등록

공유 Catalog의 register(id, counts, base, guide)에 기존 재료로 레시피를 등록한다. guide는 빵을 제외한 재료 ID의 선택적 우선순위다. 누락한 재료는 ID 순으로 뒤에 붙고 잘못된 참조와 중복은 거부된다. 두 빵과 각 재료의 반복 횟수는 counts로 구성한다. 클라이언트는 ids()로 모든 공유 등록을 열거하며 두 번째 메뉴부터 이전/다음 이동을 표시한다. 서버 전용 테스트 fixture는 클라이언트에 전파되지 않는다. 주문 후보는 계속 Config.menuPool로 지정한다. 게임 규칙은 guide를 참조하지 않는다.

## 장기 다중 매장/상품 확장 (2026-12-09)
[PRODUCT_VISION.md](PRODUCT_VISION.md) §4의 공통 Product/Recipe/Process/Station/Order/Store/Progression/Event 계약은 후속 승인 단계의 목표다. 현재 빵 2장/양면 조리/단일 메뉴 주문은 초기 토스트 구현 전용 제약으로 유지하며 이후 제품별 공정과 복수 품목 주문, 비식품 포장에 맞춰 점진적으로 일반화한다. 기존 조리와 멀티플레이 회귀 방지, 권리 검토 및 실제 검수를 유지한다.

## 개인 설정·위생·평점 확장 계약 (2026-12-10)
[STORE_QUALITY.md](STORE_QUALITY.md)의 개인 설정/위생/평점 계약을 후속 승인 단계에서 적용한다. 개인 설정과 매장 상태를 분리하고, 청소·사건·주문 결과는 커밋 후 이벤트를 통해 운영 품질 평가에 연결한다. 실제 구현은 해당 기능 승인 이후이며 현재 P1B 범위 유지.

## 기능형 프롭 Sandbox · P1F 후속

Studio 전용 모델 교체·재료 공급기 추가·슬롯 확장은 [기능형 프롭 계약](FUNCTIONAL_PROPS.md)을 따른다. 서버 허용 작업 집합 외에는 Attribute로 권한을 추가할 수 없다.
