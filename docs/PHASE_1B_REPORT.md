# Toast Rush! · Phase 1-B 구현 및 검증

2026-12-08 KST · [Draft PR #1](https://github.com/darkkyoung/Roblox_IssacToast/pull/1) · `feature/phase-1-functional-slice`

기준 HEAD `f3525d0c92a3236952652d9331dfef1cf5ad702e` · main `10016a16ec4bb342f917dad05c1d7a8626eed342`. 기존 P1·P1A 실행 파일 네 개와 두 검사 로그를 보존했다. 새 검수 파일명은 **ToastRush-P1B**다. main 병합·Roblox 공개 배포 없음.

## 무엇이 바뀌었나

- **좌클릭 / 물체 직접 탭**은 재료 집기, 배치, 옮기기에 사용한다. 익힘 단계에 따라 뒤집기로 자동 전환하지 않는다. **E / 상황별 기능 버튼**은 뒤집기·소스 도포·포장·전달·폐기에 사용한다. Q와 주문 번호 키 연결을 제거했다. 가능한 동작만 대상 옆에 안내한다.
- 서버는 소스 전용 ApplySauce와 일반 Stack을 구별한다. 소스 한 회분의 기존 ID를 조립물로 옮기고 손을 비운다. 공급대는 다음 번에 새 ID를 발급한다. 잘못된 요청은 소비하지 않는다.
- 포장대는 Rest → Wrap → Pick이다. 포장 전에도 집을 수 있다. E로 포장할 때 작업대의 같은 ID를 유지하고 점유·개체 버전을 올린다. 경쟁 요청은 한 번만 확정되고 기여도도 한 번만 증가한다.
- 주문 카드를 선택한 뒤 카운터에 제출하거나 손님을 직접 조준해 그 주문에 전달한다. 기존 점수·조리·레시피·방·고객·이벤트 판정, 햄치즈 한 종과 기존 3D 표현을 유지했다.
- 책과 재료 아이콘은 기본 GUI 도형으로 그린다. Catalog의 수량과 면별 조리 시간에서 페이지를 생성한다. 권장 순서는 게임 안내이며 속재료 순서를 강제하지 않는다. 등록된 공유 메뉴를 순회하며 추가 등록 시 페이지 이동이 나타난다.
- 1인칭 PC는 위를 보고 중앙 책 클릭 또는 빈 곳 E로 연다. 커서가 풀리고 시점과 월드 입력만 잠긴다. 닫기·E·카드 선택·라운드 종료 시 복원한다. 주문·조리는 서버에서 계속 진행된다.

## 검사별 결과

| 항목 | 판정 | 범위 |
|---|---|---|
| 변경 전 기준선 | PASS | 지정 SHA에서 42건 및 두 P1A 파일 해시 일치 |
| Luau 분석·컴파일 | PASS | Luau 0.743, 소스 33개, 최종 경고 없음 |
| Rojo 7.7.1 RBXL/RBXLX | PASS | 두 파일 모두 내장 소스 33개, 서버와 클라이언트 진입점 각 1개 |
| 좌표 직렬화 | PASS | rbxmk 0.9.1로 바이너리 별도 디코딩. 각 228개 CFrame 12성분·크기·고정 비교. Position 단독과 변위 오류 거부 |
| 기존 42개 시나리오 | PASS | 새 입력·소스·포장 계약에 맞춰 갱신. 3난이도 × 1~4인, 소유권, 방 격리, 중복 제출, 표시 모델, 확장성 포함 |
| 신규 9개 | PASS | 고정 입력/안내, 덜 익은 재료 인계, 소스 거부·경쟁, 포장 경쟁·재배치, 카탈로그와 권장 순서, 책과 실시간 타이머, 고정 커서·작은 화면, 모바일 분기, 직접 손님 제출 전체 흐름 |
| 서버 부팅·클라이언트 흐름 | 모의 PASS | 실제 진입 코드와 모듈에 모의 API, 사용자 이벤트, 광선 적중 및 좌표를 제공 |
| Studio F5·실제 1/2/4인·모바일 | **미실행** | 실행 환경에 Studio 없음. 실제 마우스 잠금, 터치 좌표, 가림, 네트워크 복제·지연은 실기 검수 필요 |

**51/51 자동 검사 통과.** [원문](../build/checks-1B.txt) · [실기 절차](STUDIO_PHASE_1B.md). 재현: toolchain.lock.json의 도구를 PATH에 둔 뒤 `python3 scripts/check.py` 실행. 실제 엔진 플레이 성공 여부는 아직 판정하지 않았다.

## SHA-256

- ToastRush-P1B.rbxl · `9b07df20297949e79d8a6f66303bed0965ee4a2d34ff22a892956dad6f234fed`
- ToastRush-P1B.rbxlx · `700a9ec410f8bd3b57c206e211c732315337e0d466a566314e20dd9c171e29c4`

## 변경 파일

- 입력과 표시: src/client/{CameraController,Main.client,WorldInput,RecipeBook}.lua
- 공용: src/shared/{Catalog,Interaction,Layout,RecipeGuide,Strings}.lua
- 서버: src/server/{ItemService,StationRegistry}.lua
- 빌드/검증: default.project.json, scripts/{check,validate}.py, tests/{spec,interactive,phase1b}.luau, build/ToastRush-P1B.rbxl, build/ToastRush-P1B.rbxlx, build/checks-1B.txt
- 문서: README, ROADMAP, DEVLOG 및 docs의 GAME_DESIGN, ARCHITECTURE, RECIPES, EXTENSIBILITY, QA, PHASE_1B_REPORT, STUDIO_PHASE_1B.
