# 기술 아키텍처 v0.2

### 1-E 현행 실행 경로

PlayerProfile 로드 → 개인 교실 또는 거리 배정 → 캐릭터 로드. Store 정의와 룸/매치 ID는 구분한다. KitchenInstances가 물리 주방을 대여하고 LocalTransport가 실제 방·시설까지 거리를 검사한다. 필요한 경우 손 전용 명령 DropHeld를 현재 match + 손 버전으로 검사한다. 연습은 같은 MatchContext·ItemService·OrderService를 사용하며 유효한 Serve 성공만 완료 플래그를 올린다. [교실·거리 설계](TUTORIAL_STREET_PHASE_1E.md).

### Sprint 1-C/D 실행 경로 (현행)

WorldInput은 화면 좌표 또는 터치 좌표를 Primary / Recover 의도로 바꾼다. 슬롯과 손 버전은 기존 InputController → RoomService → MatchContext에서 검사한다. ItemService는 도포 여부와 계란을 둘러싼 틀을 매치별로 소유한다. 같은 틀·식품 ID가 두 곳에 동시에 존재하지 않는다. 첫 유효 적층은 아래 빵 가열 종료와 단열 받침 생성을 한 요청에서 처리한다. 작업물은 회수 후 다른 조립대나 빈 철판에서 이어간다. 매치 스냅숏의 최근 승인 작업(작업자, 대상, 요청 번호, 서버 시각)만 WorkMotion이 최대 0.46초 동안 투영한다. 실패 요청으로 동작을 재생하지 않는다. 일시적인 팔·도구 표현은 서버 상태를 쓰지 않는다. 캐릭터 리셋은 그 사람의 손만 비우며 공용 작업물은 유지한다.

### Phase 1-B 입력과 서버 확정

WorldInput이 마우스 클릭/직접 탭을 이동, E/기능 버튼을 실행으로 구분한다. Interaction.intent는 가능한 두 명령을 반환한다. InputController의 요청 형식은 유지한다. 서버에서 Stack과 ApplySauce가 재료 유형을 구별한 뒤 동일한 원자적 적층 함수를 사용한다. Rest는 포장대에서 Closed 또는 Wrapped만 허용한다. Wrap은 빈손으로 작업대의 Closed 개체에만 적용하며 ID를 유지하고 점유 버전과 revision을 올려 ItemWrapped를 발행한다. 포장 기여도는 성공한 한 명에게만 귀속된다.

RecipeGuide는 Catalog의 수량·조리 시간·권장 순서를 화면용으로 변환한다. RecipeBook은 로컬 UI이며 서버 타이머나 상태를 바꾸지 않는다. 읽는 중 월드 입력과 닫기 직후의 같은 탭을 차단한다. 카드 선택은 로컬이고 직접 겨냥한 손님의 주문 ID가 우선이다. 실제 제출은 OrderService가 다시 검증한다.

### Phase 1-A 실행 경로

WorldInput이 실제 카메라 광선으로 대상을 찾고 Interaction이 작업 키와 상황별 명령을 결정한다. InputController는 ID와 버전만 전달한다. LocalTransport는 입장·리스폰·복귀 때만 이동시키고, 서버가 가진 방과 고정된 24개 대상의 위치로 접근 거리를 검사한다. RoomService → MatchContext → ActionRouter → ItemService/OrderService가 처리한다. 손과 대상의 점유 버전 및 각 아이템 revision을 모두 비교한다. 제출은 활성 주문 ID를 기준으로 하고 슬롯별 마지막 수령 ID를 뷰에 제공한다. KitchenView는 매치 스냅숏에서 표시물을 재구성한다. NPC·포장품·뒤집기 보간은 로컬 표현이며 소유권과 점수에는 영향을 주지 않는다. 기존 P1 고정 시점 빌드는 비교용이다.

## 1. 전략
Roblox Studio + Luau + Rojo + GitHub. **모든 플레이는 처음부터 1~4인 멀티 구조**. 실제 서버 이동을 먼저 구현해서 Studio에서 조리 검증을 막지 않도록, 초기 개발 Place에서는 공용 로비와 격리된 테스트 주방을 같은 서버에 둔다. 출시 후보는 같은 Experience 내 Lobby Place와 Game Place로 분리, 방마다 예약 서버를 사용하는 방향. 이 두 방식은 MatchTransport 인터페이스를 공유한다.

```mermaid
flowchart LR
 L[Lobby Place] --> R[RoomService]
 R --> T[MatchTransport]
 T --> S[Reserved Game Server]
 S --> K[Round / Kitchen / Order]
 K --> V[Server Validation / Score]
 V --> D[RecordStore]
 V --> L
```
실제 TeleportService 이동은 Studio 로컬 테스트로 검증할 수 없으므로 별도 비공개 게시 환경에서 확인. 공개 Place ID는 아직 미정. Studio에서 API 접근이 없어도 같은 Place 어댑터로 전체 조리 테스트 가능. 테스트 방은 별도 sessionId, geometry/slot registry를 가져 다른 방 상태와 섞이지 않는다.

[EXTENSIBILITY.md](EXTENSIBILITY.md)의 확장 계약을 아래 기본 구조에 함께 적용한다.

## 2. 제안 디렉터리
```
src/
  shared/
    Config.lua             -- 개발/라이브, 난이도
    Ingredients.lua
    Recipes.lua
    Types.lua
    CookingRules.lua      -- 순수 조리/판정
    AssemblyRules.lua
    ScoreRules.lua
    Strings.lua           -- ko/en
  lobby/server/
    Main.server.lua
    RoomService.lua
    MatchTransport.lua
    SessionTicketStore.lua
  lobby/client/
    Main.client.lua
    LobbyController.lua
  game/server/
    Main.server.lua
    MatchService.lua
    KitchenService.lua
    IngredientService.lua
    OrderService.lua
    CustomerService.lua
    StationRegistry.lua
    ActionRouter.lua
    DomainEvents.lua
    IncidentRegistry.lua
    AssemblyService.lua
    ScoreService.lua
    RecordStore.lua
  game/client/
    Main.client.lua
    CameraController.lua
    InputController.lua
    KitchenView.lua
    OrderView.lua
    ResultView.lua
  studio/                 -- 단일 Place용 조립/테스트 어댑터
assets/                   -- 자체 모델 및 manifest (큰 원본은 별도 관리)
config/                   -- 월드 좌표, 슬롯/밸런스
tests/                    -- Luau 규칙 테스트 및 통합 모의 테스트
scripts/                  -- 월드 생성/빌드/검증
build/                    -- 개발 빌드 또는 릴리스 산출물
docs/
work/
```
로비/게임/통합용 Rojo project 파일 분리. 같은 Place에서 서버 진입점 중복 로드 금지; 각 런타임 하나의 bootstrap. Bootstrap은 필수 객체를 확인하고 READY/FAIL 및 원인 출력. 아직 디렉터리/코드는 제안이며 이 문서 커밋에서 구현하지 않는다.

## 3. 상태 모델
| 상태 | 전이/소유 |
|---|---|
| Room | Waiting → Countdown → Starting → InGame/Closed; 취소/이탈 시 복구. Lobby 서버 권위. |
| Match | Preparing → Playing → Finished → Returning → Closed; matchId, roster, difficulty, start/end timestamp, revision |
| Ingredient | supply에서 생성 → held(한 플레이어) → grill(slot)/assembly(slot) → consumed/trash; sideHeat[2], facingSide, lastHeatAt, itemId, revision |
| GrillSlot | Empty / Occupied(itemId); 슬롯과 재료 위치가 일대일 |
| Sandwich | open → closed → wrapped → served 또는 discarded; sandwichId, 재료 목록, owner/slot, revision |
| Order | Pending → Served / Expired; orderId, customerId, recipeId, deadline, scoreAwarded |
| Player | roomId 또는 matchId 하나; heldItemId 최대 1; disconnect 시 held 회수/폐기 |

서버는 각 상태의 단일 진실 원천이다. 상태 변경은 yield 없는 순수 메모리 트랜잭션으로 검사 후 적용; 외부 저장은 별도 비동기 처리. 고유 UUID, action requestId와 revision으로 반복/오래된 입력을 처리. 인벤토리나 거래 경제는 첫 버전 제외.

## 4. 멀티 동기화
클라이언트는 클릭/터치 의도를 보냄: JoinRoom, LeaveRoom, StartRoom, TakeIngredient, PickUp, PlaceOnGrill, Flip, MoveToAssembly, AddSauce, CloseSandwich, Wrap, ServeOrder, Discard, ReturnLobby. 서버는 Player 인자로 참가자 신원을 확인하고 matchId/roomId/phase, 대상 슬롯, 캐릭터/시설 근접 또는 활성 조리 뷰 권한, 입력 타입/빈도, 재료 소유와 조리 상태를 검증. 클라이언트의 점수/가격/익힘 시간/타 플레이어 ID를 신뢰하지 않는다. 동일 재료 집기와 동일 슬롯 배치 경쟁은 첫 승인만 성공; 실패 클라이언트에 authoritative snapshot/delta 반환. 재료/슬롯/주문은 서버 ID로 참조. 모든 참가자가 동일한 주문 및 점수 이벤트를 받음; 로컬 드래그 ghost는 결과 확정 후 정리. 움직이는 자유 물리 오브젝트 대신 anchored visual + 슬롯 좌표를 기본으로 한다.
네트워크: RemoteEvent 기반 ActionRequest / ActionResult / StateSnapshot / StateDelta. 요청 단위 rate limiting; 스냅샷은 최초/재동기화, delta는 변경 시. 조리 게이지는 서버 기준 시각과 마지막 heat 상태로 로컬 보간, 매 프레임 remote 전송 금지. 타이머 및 제출은 서버가 최종 확정.

## 5. 예약 서버 / 로비 복귀
출발 시 서버가 matchId와 참가자 목록·난이도·만료 시간을 서버 측 MemoryStore 기록으로 보관(짧은 TTL). TeleportAsync 및 TeleportOptions 예약 서버 기능 사용; TeleportData의 matchId는 조회 힌트일 뿐 인증 자료가 아님. 게임 서버에서 ticket/roster/만료/매치 상태를 검증하고 최대 4명 허용. 예약 서버 접근 정보는 클라이언트로 보내지 않는다. 로비의 모든 참가자를 한 번에 이동 요청; 실패 또는 부분 실패 시 같은 매치로 제한 재시도, 준비 타임아웃 후 시작/취소 정책 명시(기본: 20초 기다린 후 도착 인원으로 비랭크 진행, 0명은 종료). 서버에서 정한 difficulty만 사용. 결과 후 로비 Place로 복귀; 복귀 실패 시 결과 화면에서 재시도. LocalTransport로 Studio에서 동일 룸/매치 계약 테스트. 글로벌 서버 간 매칭은 MVP 제외.

## 6. 기록 / 실패 처리
세션 결과는 서버 확정. DataStore에 영속 최고점만 저장할 때 키는 UserId + schema/difficulty/partySize, UpdateAsync로 max(old,new). 이탈/디버그/비랭크 제외. 별도 랭킹이 필요하면 후속 OrderedDataStore. 저장 실패는 사용자에게 표시, 제한 재시도; 실제로 저장하지 않았는데 저장 완료라고 표시하지 않는다. Studio 기본 메모리 모드, 라이브와 분리된 테스트 namespace. API 예산 고려. 비밀/토큰/Place ID 미정값을 하드코딩하지 않는다.
PlayerRemoving: 대기방 제거, 주방 held 잠금 해제 및 아이템 원위치/폐기; 남은 플레이어는 계속, 이탈 라운드는 비랭크. 전원 이탈 시 타이머/모델/이벤트 정리. 라운드 종료 시 미완성 조리 중지, 추가 제출 거부, 결과 단 한 번 확정.

## 7. 참고 및 필수 안전장치
- Roblox 공식 [Teleport](https://create.roblox.com/docs/projects/teleport), [서버-클라이언트 검증](https://create.roblox.com/docs/scripting/security/client-server-boundary), [Studio 테스트 모드](https://create.roblox.com/docs/studio/testing-modes).
- Rojo [CFrame 속성](https://rojo.space/docs/v7/properties/#cframe): 파일에 배치되는 Part는 12성분 CFrame으로 직렬화하고 Position 단독 저장 금지. 이전 낚시 프로젝트에서 좌표 불일치로 서버 초기화가 실패한 유형을 회귀 테스트에 포함.
- API 버전 및 도구 호환성은 구현 시작 시 확인하고 버전을 고정한다. Roblox Studio 엔진 실제 성공과 Luau/빌드 PASS를 구분한다.

## 8. 확장 계약
매치별 상태와 수명 관리, 고객-주문 ID 연결, 안정 아이템/시설 ID, 등록형 액션, 커밋 후 도메인 이벤트를 Phase 1부터 적용. classic 모드에서 사건 OFF. 미래 사건은 도메인 공개 API로만 접근하고 조리 규칙을 수정하지 않는다. 모드별 기록은 modeId/rulesVersion으로 분리. 실제 상세 계약은 EXTENSIBILITY.md를 따른다.

## Phase 1-F · 2026-12-10

손 모델과 HUD는 동일한 objects[hand:actor] 스냅샷을 투영한다. 관절 쓰기 없이 FoodModels.palm으로 손의 위치만 읽는다. 선택적 장갑/도구는 별도 콜백·폴더에 그리며 오류 시 해당 매치에서만 1회 경고 후 중단한다. 공유 받침의 Pick은 동일 revision 검사 안에서 도구 반납과 원래 물품 이동을 처리한다.

## 기능형 프롭 Sandbox · P1F 후속

sandbox.project.json은 모델 계약 → Directory(서버 발급 ID, 실제 슬롯) → Session → 기존 ActionRouter/ItemService/OrderService를 연결한다. PropIndex는 복제 중 중복 RuntimeId가 보이는 동안 입력을 막는다. 스냅샷 투영은 Attachment.WorldCFrame을 기준으로 갱신한다. 기존 매장 진입점과 샌드박스 진입점은 서로의 Place에 포함되지 않는다. [계약](FUNCTIONAL_PROPS.md).
