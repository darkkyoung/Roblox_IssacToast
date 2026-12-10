# Toast Rush! | 기능형 프롭 배치 안내

**처음 작업한다면** Studio에서 `build/ToastRush-P1F-Sandbox.rbxl`을 열고 **Save to File As**로 자기 매장 파일을 만든다. F5를 누르면 Baseplate에서 시작한다. 토스트 1개를 제출할 때마다 점수가 오르고 다음 주문이 생긴다. 영업 종료, 주문 만료, 매칭, 저장, 튜토리얼은 없다. 음식 자체는 계속 익고 탄다.

## 모델 고르기

Explorer에서 **Workspace → FunctionalProps**를 펼친다. 필요하면 Studio의 Model 이동/회전 도구와 **Ctrl+D**를 사용한다. 개별 Part가 아니라 아래의 **Model 전체**를 선택한다. 이름이나 Explorer 폴더를 바꿔도 Workspace 안이면 등록된다.

| Model | 조작 / 역할 |
|---|---|
| Griddle | 12칸을 가진 철판 한 대. 도포→빵, 틀→계란물, 또는 햄을 올린다. 빈손 클릭은 뒤집기, E는 회수. 완전히 구운 아래 빵 위에 준비된 재료를 얹으면 단열 받침의 조립 상태로 바뀐다. |
| BreadDispenser, HamDispenser | 식빵 또는 햄을 하나 꺼낸다. 빵은 도포한 구역에서 굽는다. |
| EggBatterDispenser | 완성 계란 대신 옥수수 계란물 용기를 꺼낸다. 철판에 놓아둔 틀을 클릭해 붓는다. |
| CheeseDispenser, SauceDispenser | 치즈와 소스 1회분. 열린 토스트를 클릭해 쌓거나 바른다. |
| GreaserRack, MoldRack | 도포구와 계란틀을 공급한다. 같은 선반 클릭 또는 Q로 반납. 도포구를 든 채 빵을 꺼내면 도포구는 반납된다. 굳은 계란에서 E로 틀을 빼고 양면을 굽는다. |
| AssemblyStation | 준비된 아래 빵을 놓고 속재료·소스·윗빵을 추가. E로 작업물이나 완성품을 든다. |
| WrappingStation | 닫은 토스트를 클릭해 놓기 → 클릭해 포장 → E로 회수. |
| TransferTable | 두 개의 독립된 민트색 보관 위치. 클릭으로 놓고 본인 또는 동료가 E로 회수한다. 식빵을 먼저 집었어도 버릴 필요 없다. |
| TrashBin | 클릭해 현재 손의 물품을 폐기. Q는 휴대 도구 반납 또는 음식 폐기. |
| ServingCounter | 포장된 토스트를 들고 클릭해 현재 햄치즈 주문을 처리. 잘못된 레시피는 점수에 반영되지 않는다. |
| CustomerSpawn / CustomerQueue / CustomerHandoff | **세 개의 별도 모델**. 손님이 시작점에서 대기점을 거쳐 인도 위치로 이동한다. 도착한 손님을 직접 클릭해도 제출된다. 여러 세트라면 각 종류를 RuntimeId 순으로 정렬해 주문 번호에 따라 순환한다. |
| PlayerSpawn | 플레이어의 시작·리스폰 위치와 방향. 여러 모델이면 순환 배정하고 같은 모델을 사용하는 사람은 서로 다른 로컬 위치에 선다. |

**PC:** 좌클릭 = 기본 작업, E = 회수/틀 제거, Q = 손 비우기, V = 시점. **터치:** 대상 직접 탭, 화면 중앙을 겨냥해 회수 버튼, 시점/버리기 버튼. 우상단 책에서 수량·조리 시간을 확인한다.

## 최소 모델 계약

| 유지할 것 | 용도 |
|---|---|
| Model의 CollectionService 태그 `ToastStation` | 서버·클라이언트의 자동 탐색 기준. 모델/폴더 이름으로 탐색하지 않는다. |
| 문자열 Attribute `StationId` | 1~32자의 영문/숫자/하이픈/밑줄 권장. 사람이 관리하는 ID. |
| `StationType`, `Capabilities` | 소문자 타입과 공백으로 구분한 허용 작업. 타입별 허용 집합은 `sandbox/shared/PropContract.lua`. 클라이언트에서 속성을 바꿔도 서버 권한이 생기지 않는다. |
| `IngredientId` / `ProductId` | 공급기는 Catalog 재료 ID, 수령대·인도점은 등록된 레시피 ID. 장식 색이나 이름으로 재료를 정하지 않는다. |
| Model.PrimaryPart = `Pivot` | 바닥 중앙의 투명하고 고정된 기준 Part. Model 단위로 움직이면 자식과 함께 이동·회전한다. |
| `Slots/Slot01`, `Slot02`, … | 각 슬롯은 Anchored, CanQuery인 BasePart. 한 모델 내부에서 이름이 고유해야 한다. 서버 접근 거리는 **현재 슬롯 CFrame 기준의 회전된 박스**로 검사한다. |
| 각 슬롯의 `InteractionTarget` | Attachment. 로컬 +Y가 위이며, 실제 놓이는 표면에 둔다. 모델은 이 Attachment의 WorldCFrame에서 높이를 더해 배치한다. |
| `Visual` | 교체 가능한 외형. 기본 프롭에는 스크립트가 없다. 슬롯을 직접 클릭하거나 같은 모델의 외형을 클릭하면 가장 가까운 슬롯을 찾는다. |

**복제:** Ctrl+D로 복제하면 StationId가 같아도 정상이다. 첫 등록에는 원래 ID, 다음에는 `~2`, `~3`가 붙는다. 서버가 부여하는 `RuntimeId`는 편집하지 않는다. 런타임 키는 재사용하지 않는다. 번호는 세션별 등록 순서이므로 특정 설치물에 고정된 이름이 필요하면 **편집 중 별도의 StationId**를 준다.

**외형 교체:** Stop → 해당 모델의 Visual 안만 교체 → 새 Part/MeshPart를 Anchored로 설정 → Pivot·태그·Attributes·Slots를 유지 → 슬롯 크기/방향 및 Attachment를 새 상판에 맞춤 → F5. 장식이 옆 프롭을 덮지 않게 한다. 불필요한 장식은 CanCollide와 CanQuery를 모두 끌 수 있다. 모델 전체를 교체할 때는 기능 계약도 함께 복사한다.

**새 공급기:** BreadDispenser를 복제 → 이름은 자유롭게 변경 → IngredientId를 예컨대 `Ham`으로 설정 → Visual 견본 교체 → F5. 음식 공급기는 `StationType=bin, Capabilities=Take`. 재사용 도구 공급기는 `Take ReturnTool`. 공급 가능한 ID는 Bread, Ham, Batter, Cheddar, SweetSauce, Greaser, EggMold의 7종이다. CornEgg는 완성 계란이므로 공급기에 지정하지 않는다.

**새 시설:** 기존 공정이면 같은 StationType의 모델을 복제하고 슬롯을 추가·배치한다. 새로운 공정이 필요할 때만 서버 액션/검증기, PropContract의 허용 capability, 클라이언트 안내·표시와 테스트를 함께 추가한다. Attribute만으로 새로운 조리 규칙이 만들어지지는 않는다.

**편집 vs Play:** 배치·이름·외형·재료 종류는 Stop 상태에서 바꾼 뒤 파일로 저장한다. 실행 중에도 모델 전체 이동·회전 및 완성 모델 추가·삭제는 추적한다. 타입이나 슬롯 구조를 변경하는 도중에는 등록이 거부될 수 있으므로 구조 변경은 편집 모드를 권장한다. 실패 이유는 서버 Output의 `[ToastProps] Invalid prop`에 표시된다. 실행 중 시설을 제거하면 놓인 물품은 서버가 보관했다가 빈 TransferTable 슬롯으로 옮긴다. 회수할 받침이 없으면 다음 빈칸까지 대기한다. 보관은 해당 서버 세션 안에서만 유지된다.

## 다른 Place에서 사용

`build/FunctionalProps.rbxmx`는 전체 모델 묶음, `build/props/`는 개별 모델 파일 17개다. Explorer의 Workspace에 **Insert from File**로 넣는다. 모델만 가져가면 시각 오브젝트만 생긴다. 조리하려면 Sandbox Place의 **ReplicatedStorage → ToastRules와 PropContract**, **ServerScriptService → PropWorkbench**, **StarterPlayer → StarterPlayerScripts → PropWorkbench**도 각각 같은 서비스에 한 번씩 복사한다. ToastSandboxNet은 서버가 생성하므로 복사하지 않는다. 기존 게임과 충돌을 피하려면 비어 있는 로컬 Place에서 확인한다. 이 테스트 진입점은 Studio 전용이다.

Rojo 사용자는 `sandbox.project.json`이 프롭용, `default.project.json`이 기존 매장용이다. Studio에서 직접 편집한 배치에 기본 Rojo 전시장을 다시 동기화하면 덮일 수 있으므로 **별도 .rbxl로 저장**한다.
