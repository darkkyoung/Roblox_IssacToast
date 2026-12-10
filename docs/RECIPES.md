# 메뉴·식재료·조리 계약

**1-E:** 마가린 도포 후 즉시 빵 통을 클릭하면 도구가 자동 반납되고 새 빵을 든다. Q로 손에 든 도구를 반납하거나 음식을 폐기할 수 있다. 조리 시간, 속재료, 필요 수량, 익힘과 제출 판정은 기존 햄치즈와 동일하다.

### 현재 플레이 가능: 햄치즈 1종 · Sprint 1

새 식빵은 마가린 도포 1회가 필요하다. 한 도포구로 여러 칸을 준비할 수 있고 도포한 빵은 회수 후 다시 올려도 된다. 햄은 바로 굽는다. 옥수수 계란물은 빈 사각 틀에만 부을 수 있으며 첫 면 기준 시간(5초)의 75%에서 틀을 뺄 수 있다. 틀을 회수하기 전에는 계란 회수·뒤집기가 불가하다. 이후 빈손으로 뒤집고 두 면의 익힘 막대를 확인한다. 구운 빵에 첫 속재료를 얹으면 단열 받침에 올라가며 그 작업물은 더 이상 가열되지 않는다. 다시 내려놓은 개별 빵·햄·계란은 활성 면 가열을 재개한다. 포장·손님 제출까지 [실행 가이드](../README.md)를 따른다.

## Phase 1-B 게임 내 레시피북

현재 등록한 햄치즈 한 종만 표시한다. 권장 순서는 아래 빵 → 옥수수 계란 → 햄 → 체다치즈 → 기본 소스 → 위 빵 → 포장이다. 공식 조리법이 아니며 내부 순서는 판정 조건이 아니다. 조리 대상과 시간은 Catalog의 seconds, 수량은 recipe.ingredients를 참조한다. 소스통에서 한 회분을 집어 열린 조립물에 E로 바르면 손이 빈다. 덮은 뒤 포장대에 놓고 E로 포장한 다음 집어 손님에게 E로 준다. 아래 8종은 장기 기획이다.

실제 이삭토스트의 공개 메뉴 구성을 참고한 **게임용 재해석**. 공식 조리 순서/비법 소스/정확한 배합을 검증한 문서가 아니다. 아래 수량과 순서는 게임 설계용 초기값이며 공식 메뉴의 최신 구성과 출시 전 재대조한다.
공식 메뉴 참고: https://www.isaac-toast.co.kr/menu/menu.php?catcode=10101000&ptype=list

## 1. 초기 목표 메뉴 8종
모든 메뉴에 Bread ×2 및 SweetSauce ×1을 게임 공통 규칙으로 가정한다. CornEgg는 옥수수 계란 사각 지단 1개. 나머지 수량은 별도 표기 없으면 각 1개.
| ID | 메뉴 참고명 | 추가 재료 | 소스 추가 | 기본 점수(임시) |
|---|---|---|---|---:|
| ham_cheese | 햄치즈 | Ham, Cheddar, CornEgg | — | 100 |
| ham_special | 햄 스페셜 | Ham, Cheddar, CornEgg, Cabbage, Pickle | — | 130 |
| ham_cheese_potato | 햄치즈 포테이토 | Ham, Cheddar, CornEgg, HashBrown | — | 130 |
| bacon_best | 베이컨 베스트 | Bacon, Cheddar, CornEgg, Cabbage, RadishWrap | — | 150 |
| deep_cheese_bacon | 딥치즈 베이컨 | Bacon, Mozzarella, CornEgg | DeepCheese | 140 |
| deep_cheese_bacon_potato | 딥치즈 베이컨 포테이토 | Bacon, Mozzarella, CornEgg, HashBrown | DeepCheese | 170 |
| bacon_potato_pizza | 베이컨 포테이토 피자 | Bacon, Mozzarella, Cheddar, CornEgg, HashBrown, RadishWrap | Pizza | 180 |
| grilled_bulgogi | 그릴드 불갈비 | BulgogiPatty, Cheddar, CornEgg, Cabbage, Pickle | Chili, BBQ | 200 |

명칭은 레시피 참조명. 실제 게임 공개 명칭은 권리/사용 허용 여부 확인 후 확정한다.

## 2. 재료 카탈로그
| ID | 명칭 | 조리 | 면별 목표 시간(초, 임시) | 비고 |
|---|---|---|---:|---|
| Bread | 식빵 | 양면 | 3 | 2장 |
| Butter | 버터 | 철판 준비 | — | 초기 자동 도포 연출, 수량 검증 제외 |
| CornEgg | 옥수수 계란 | 양면 | 5 | 사각 모양, 초기 계란틀 생략 |
| Ham | 햄 | 양면 | 3 | 1장 |
| Bacon | 베이컨 | 양면 | 4 | 1회분 모델 |
| Cheddar | 체다 | 없음 | — | 1장 |
| Mozzarella | 모차렐라 | 없음 | — | 1회분 |
| Cabbage | 양배추 | 없음 | — | 1회분 |
| Pickle | 피클 | 없음 | — | 1회분 |
| HashBrown | 해시브라운 | 양면 | 6 | 1개 |
| RadishWrap | 무쌈 | 없음 | — | 1회분 |
| BulgogiPatty | 불갈비 패티 | 양면 | 6 | 1개 |
| SweetSauce / DeepCheese / Pizza / Chili / BBQ | 기본/딥치즈/피자/칠리/바비큐 소스 | 없음 | — | 1회 클릭당 1회분 |

모든 조리 가능한 재료는 raw/undercooked/ready/burnt 시각 상태를 공유. 모델 교체보다 텍스처/색상 및 UI 상태 변경 권장. 양면 익힘 타이머는 각각 누적하며 뒤집기 전 면만 가열된다. 목표시간 t 기준 제안: 덜 익음 <0.8t; 쉬움 완성 [0.8t,1.7t], 보통 [0.9t,1.5t], 어려움 [1.0t,1.25t], 상한 초과 시 해당 면 탐(실제 테스트로 조정). 양면 모두 유효해야 ready. 이동 중 열 누적 정지, 다시 철판에 올리면 계속. 서버 시간 사용; 클라이언트 색/게이지는 표시용. raw 재료와 cooked 재료는 고유 ID로 추적. 구운 재료는 폐기 또는 조립 가능, 포장 후 재료 수정 불가.

## 3. 조립/제출 규칙
- 조립 슬롯에 구운 Bread 1장을 놓아 샌드위치 시작. 재료와 소스를 추가. 마지막 Bread로 덮음. 식빵 2장 필수. 조립된 순서는 저장하되 첫 버전은 내부 재료 순서 무관, 재료 종류와 수량 및 익힘 상태를 정확히 비교.
- 소스 1회분을 같은 소스 2회로 중복 적용하면 오조립. 지정 포장대에서만 wrap. 잘못 넣은 재료는 초기에는 폐기 후 재제작; undo는 후순위.
- 제출 시 orderId를 선택; 서버에서 해당 라운드/주문 상태, recipeId, 수량, 두 빵, 조리 상태, 포장 상태를 검증. 성공하면 토스트와 주문을 동시에 소비하여 중복 점수 차단.
- 같은 레시피 주문 두 개가 있어도 선택한 orderId에만 처리. 임의의 다른 방이나 만료 주문은 거부.

## 4. 데이터 구조 예시
```lua
Recipes.ham_cheese = {
    displayKey = "menu.ham_cheese",
    ingredients = { Bread = 2, CornEgg = 1, Ham = 1,
        Cheddar = 1, SweetSauce = 1 },
    baseScore = 100,
    minDifficulty = "easy",
}
Ingredients.Bread = { cookable = true, sides = 2, targetSeconds = 3 }
```
가격/표시명/수량/시간은 모듈로 관리하고 UI나 모델 이름에 하드코딩하지 않는다. 카탈로그에 없는 ID 또는 음수/비정상 수량은 서버 거부.

## 5. 업데이트
초기 8종 이후 계란후라이/스크램블, 새우/치킨, 프렌치/브리오슈, 베이글 순서 검토. 공식 메뉴의 실제 세부 조리법을 추정하여 사실처럼 홍보하지 않는다. 새 조리 메커니즘 없이는 레시피 데이터와 에셋만 추가할 수 있게 한다.
