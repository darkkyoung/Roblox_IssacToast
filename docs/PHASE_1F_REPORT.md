# Phase 1-F | Studio 실기 실패에 대한 수정 보고서

**판정:** P1E는 사용자의 Windows Studio 검수에서 실패했다. P1F는 원인 수정, 재빌드와 자동 회귀까지 완료한 재검수 후보이다. 엔진 실기 합격이나 Phase 2 착수가 아니다.

출발점은 Draft PR #1의 1cb2969d93c5a102fd4a61bba77d2413292a8728, main은 7598290ce2a1c0e0396d517a1e4d33d800c5efe6. 이전 빌드는 보존한다. 이번 요청에 새 스크린샷 원본이 전달되지 않아 스크린샷을 직접 측정하지 않았다. 사용자가 보고한 스택 및 “HUD에는 생식빵, 손에는 안 보임” 증상을 조사했다.

### C0와 보이지 않는 식재료

1. P1E의 WorkMotion은 어깨 이름과 C0 값의 존재만 확인하고 동작 및 복원 때 C0에 대입했다. 기존 검사는 쓰기 제한이 없는 Lua 테이블 하나로 어깨를 흉내 냈다. 읽을 수 있는 속성이 쓸 수 있는 속성이라는 잘못된 가정을 검출할 수 없었다.
2. KitchenView는 팔 동작을 먼저 그린 **같은 호출**의 뒷부분에서 들고 있는 모델을 위치시키고 Parent를 설정했다. 어깨 쓰기 예외가 나면 이 단계에 도달하지 못했다. HUD는 이미 별도 snapshot에서 채워졌기 때문에 빈손처럼 보이는 상태에서도 서버가 추가 재료를 거부하는 것이 가능했다.
3. P1F는 캐릭터 관절을 조작하지 않는다. R6는 Right Arm 하단, R15는 RightHand를 읽고, 손 파트가 준비되기 전에는 HumanoidRootPart가 있을 때 임시 위치를 쓴다. Motor6D와 AnimationConstraint의 애니메이터는 그대로 둔다. 1인칭 전용 손, 동료의 조리 장갑과 도구는 별도 시각 모델이다. 도구만 움직이고 관절·RigAttachment를 쓰지 않는다. AJU 설정 변경도 없다.
4. 식재료와 고객은 카메라 갱신 직후 그린다. 선택적인 장갑/도구 연출은 **별도 프레임 콜백과 폴더**를 쓴다. 그 연출에서 예기치 않은 오류가 나면 매치당 한 번 스택을 경고하고 해당 연출만 중단한다. 에러를 매 프레임 삼키지 않는다. 권위 snapshot, 식재료 모델, 고객, HUD와 입력은 계속 동작한다.
5. 좌클릭/E는 기존 action 경로, Q는 자기 손의 revision과 소유권 검사를 유지한다. 받침에서 도구를 든 채 E를 누르면 **모든 거부 조건을 검사한 뒤** 도구를 반납하고 놓여 있던 물품의 원래 ID를 같은 명령에서 손으로 옮긴다. 식재료끼리 암묵적으로 교환하거나 삭제하지 않는다. 튜토리얼은 받침 → 도포 → 같은 빵 회수 순서를 안내한다.

Roblox 근거: [AJU 전환 지침](https://devforum.roblox.com/t/4656414), [AnimationConstraint](https://create.roblox.com/docs/reference/engine/classes/AnimationConstraint), [Motor6D](https://create.roblox.com/docs/reference/engine/classes/Motor6D). 이 구현은 관절 Transform을 갱신할 필요가 없는 별도 시각 모델 방식을 선택했다.

### 검사 결과

| 대상 | 판정 | 근거 / 한계 |
|---|---|---|
| 수정 전 기준선 | 74/74 자동 통과 | [실행 로그](qa/P1F-baseline.txt). 기존 실기 실패와 양립한다. |
| 수정 후 서버·클라이언트 계약 | 80/80 자동 통과 | [실행 로그](qa/P1F-checks.txt). 기존 74개 + 신규 6개. 가짜 Roblox API에서 실제 Luau 모듈을 실행했다. |
| AJU 및 장애 격리 | 자동 통과 | C0/C1/Part0/Part1 쓰기를 거부하는 proxy, 기존 Motor6D와의 차이, R6/R15/AJU 손, 오류 주입 후에도 고객·음식·배치·폐기 지속과 로그 1회. |
| 손 상태·조리·멀티 | 자동 통과 | PC/터치 모의 입력으로 HUD·식빵 ID·3D 모델·V·E·Q 비교. 잘못 집은 빵 보관 및 도구 반납. 2인 동시 회수 시 패자 손 보존. 1~4인 조리·제출, 분리된 주방, 튜토리얼 및 거리 복귀 회귀 포함. |
| 두 빌드 | 통과 | 39개 소스 분석·컴파일. RBXL 독립 해독 및 RBXLX에서 466개 CFrame·회전·크기, 내장 스크립트와 조준 관련 속성 검사. [게임 파일 해시](qa/P1F-SHA256.txt) |
| 주방 배치 | 기하 모의 통과 | 26개 대상의 보행·광선 및 4개 스폰 검사. [치수·평면도·참고 출처](KITCHEN_PHASE_1F.md) |
| Windows Roblox Studio F5, 실제 R6/R15/AJU, 1/2/4 클라이언트, 모바일·실 DataStore | **미실행** | 이 Linux 환경에 Studio가 없다. [재현·승인 절차](STUDIO_PHASE_1F.md)에 기록했다. |

주요 변경 파일: world.py, map.json과 생성된 월드·Markers, FoodModels, WorkMotion, KitchenView, Main.client, ItemService, Interaction, PracticeGuide, Strings, 빌드 검증기·기하 검사·Luau 회귀. 로비 12개 가게, 난이도·정원, 점수·주문·레시피 및 프로필 저장 계약은 바꾸지 않았다. 보행 검사와 통로 너비만으로 체감 편의성까지 통과 처리하지 않았다.
