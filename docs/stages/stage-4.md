# Stage 4 — 공유 가계부

> 상태: **승인됨**(2026-12-24, Q1~Q10 모두 추천안). 구현은 3c 병합 뒤에 시작하기로 했으나, 3c 가 준비물(도메인, 개발 서버)을 기다리는 동안 4a 를 3c 브랜치 위에서 먼저 시작했다(2026-12-30 사용자 결정). 병합 순서는 3c → 4a 다. 외부 사실의 확인일은 모두 2026-12-24 이다. "미확인" 은 문서로 확인하지 못한 것이고 T1 에서 실행해 본다.
> 관련: [architecture.md](../architecture.md), [ADR 001](../decisions/001-sync-engine.md), [stage-2.md](stage-2.md), [stage-3.md](stage-3.md), [Stage 3 QA](../qa/stage-3-report.md)

## 목표

그룹의 지출을 오프라인에서도 적고, 모든 구성원의 휴대폰이 똑같은 "누가 누구에게 얼마" 를 보여 주게 한다.

## 범위

- 지출 추가·수정·삭제: 금액, 내용, 카테고리, 날짜, 낸 사람, 나눌 사람과 몫(똑같이 / 직접 입력)
- 구성원별 잔액, 송금 제안, 송금 기록(정산)
- 나가거나 계정을 삭제한 구성원의 기록과 잔액 보존
- 하단 탭(장보기 / 가계부), 가계부의 오프라인·거부 상태
- 서버 테이블, 업로드 RPC, 스트림, 침투·충돌 시험

## 범위 밖

- 월별 차트, 카테고리별 통계, 예산과 초과 알림, 푸시(5단계). 이 단계의 가계부 화면에는 **그 달 지출 합계 숫자 하나**만 있다
- 수입, 개인 가계부(Q1), 외화와 환율(Q8), 비율·인원수 나누기(Q4), 반복 지출, 영수증 사진, 내보내기(CSV)
- 실제 송금. 앱은 "보냈다" 는 기록만 한다
- 수정 이력 화면, 장보기에서 체크한 물건을 지출로 만들기(다 담은 뒤 빈 입력 화면을 여는 [지출 적기] 는 있다)
- 정산 마감(잠금). 지난 지출을 고치면 잔액이 다시 계산된다

### 단계 나누기

| PR | 내용 | 작업 | 끝났을 때 |
| --- | --- | --- | --- |
| 4a | 서버, 스트림, 계산 규칙, 로컬 저장, 두 기기 시험 | T1~T7 | 화면 변화 없음. 시험에서만 가계부가 동기화된다 |
| 4b | 탭, 지출 목록·입력, 상태와 거부 표시 | T8~T13 | 지출을 적고 공유한다 |
| 4c | 정산, 나간 구성원, E2E, 개발 서버 확인 | T14~T17 | 단계 완료 |

4b 만 병합한 상태에서는 정산이 보이지 않는다. 4c 전에는 외부에 배포하지 않는다.

## 설계

### 결정 1: 지출 하나는 한 행이고, 몫도 그 행 안에 둔다

| 비교 | **A. 한 행 + `shares` JSON (채택)** | B. 지출 테이블 + 몫 테이블 | C. 몫을 저장하지 않고 매번 계산 |
| --- | --- | --- | --- |
| 합계가 어긋날 위험 | 없음. 큐의 한 변경이 전부 반영되거나 전부 거부된다 | **있음.** 큐에서 여러 변경이 되고, 100건 경계에서 나뉘거나 일부만 거부될 수 있다 | 없음 |
| 직접 입력한 몫 | 됨 | 됨 | 안 됨 |
| 앱 버전이 다를 때 | 저장된 값이라 같다 | 같다 | 계산식이 바뀌면 기기마다 다르다 |
| 서버의 합계 검사 | 행 하나만 보면 된다 | 여러 변경을 묶어야 한다 | 필요 없음 |

- `shares` 는 `{"<사용자 id>": 금액}` 이다. 같은 사람이 두 번 들어갈 수 없다. PowerSync 는 `jsonb` 를 텍스트로 내려보낸다. [Types](https://docs.powersync.com/sync/types)
- `jsonb` 는 키 순서와 공백을 보존하지 않고 `7000.0` 의 끝자리 0 은 남긴다. [PostgreSQL](https://www.postgresql.org/docs/17/datatype-json.html) 그래서 **서버가 정수로 다시 만들어 저장**하고, 앱은 글자가 아니라 해석한 값으로 비교한다. 값이 같으면 쓰지 않는다.
- 송금 기록도 같은 테이블에 `kind = 'transfer'` 로 넣는다. "보낸 사람이 냈고, 받은 사람의 몫이 전액" 인 행으로 보면 잔액 계산식이 하나로 끝난다. 테이블·RPC·스트림·충돌 규칙도 하나씩이면 된다. 지출 합계(와 5단계 통계)에서는 `kind = 'expense'` 만 센다.

### 결정 2: 금액은 원 단위 정수, 날짜는 시간대 없는 날짜

| 항목 | 규칙 |
| --- | --- |
| 금액 | 원 단위 정수. 서버 `bigint`, 로컬 `integer`(64비트, [Types](https://docs.powersync.com/sync/types)), Dart `int`. `double` 은 입력·계산·저장 어디에도 쓰지 않는다. 범위 1~999,999,999 |
| 통화 | 원(KRW)만. 통화 컬럼은 두지 않는다. 외화를 넣을 때 `currency` 컬럼을 더하고 기존 행은 KRW 로 본다(Q8) |
| 지출 날짜 `spent_on` | **시간대 없는 날짜.** 서버 `date`, 로컬 `YYYY-MM-DD` 텍스트. 기본값은 입력하는 휴대폰의 오늘. 여행 중에 봐도 "24일 저녁" 이 23일로 바뀌지 않는다. 2000-01-01~2100-12-31 |
| 정렬 | `spent_on` 내림차순, 같으면 `id` 내림차순. 시계가 틀린 기기의 지출은 같은 날 안에서 위치만 어긋난다 |
| 내용 `title` | 없어도 된다(카테고리 이름을 대신 보인다). 앱은 100자, 서버는 1~1,000 코드포인트. 이름과 같은 `visible_text` 규칙 |
| 카테고리 | 앱에 고정된 9개의 코드: `groceries` 식비·장보기, `dining` 외식, `housing` 주거·공과금, `household` 생활용품, `transport` 교통, `health` 의료, `education` 육아·교육, `leisure` 여가, `other` 기타. 기본값은 `other`. 서버는 형식(`^[a-z_]{1,30}$`)만 보고, 앱은 모르는 코드를 "기타" 로 보인다. 그래서 나중에 늘려도 서버를 바꾸지 않는다(Q7) |
| 낸 사람 | 1명. 여럿이 나눠 냈으면 지출을 나눠 적는다. 나눌 사람에 들어 있지 않아도 된다(대신 내준 경우) |
| 나눌 사람 | 1~40명. 정원은 20명이지만 고칠 때 이미 나간 사람이 함께 있을 수 있다. 몫은 0원 이상, 합은 반드시 금액과 같다 |

"똑같이" 인지 "직접 입력" 인지는 저장하지 않는다. 저장된 몫이 아래 규칙으로 계산한 값과 같으면 수정 화면을 "똑같이" 로 연다.

### 결정 3: 정산 규칙

**나누기(똑같이).** `몫 = 금액 ÷ 사람 수` 의 정수 부분. 남는 원은 **낸 사람부터**(나눌 사람에 있을 때), 그다음 사용자 id 오름차순으로 1원씩 더한다. 입력한 기기가 한 번 계산해 저장하고, 다른 기기는 저장된 값을 그대로 쓴다.

| 금액, 낸 사람, 나눌 사람 | A | B | C | D | 합 |
| --- | --- | --- | --- | --- | --- |
| 10,000 / A / A·B·C | **3,334** | 3,333 | 3,333 | | 10,000 |
| 20,000 / B / A·B·C (2원 남음) | **6,667** | **6,667** | 6,666 | | 20,000 |
| 10,000 / A / B·C·D (낸 사람 제외) | | **3,334** | 3,333 | 3,333 | 10,000 |
| 2 / A / A·B·C | **1** | **1** | 0 | | 2 |

(id 순서는 A < B < C < D 로 가정한다)

**잔액.** `잔액(사람) = 낸 금액의 합 − 자기 몫의 합`. 삭제되지 않은 모든 지출과 송금을 기간 제한 없이 더한다. 양수면 받을 돈, 음수면 보낼 돈이다. 행마다 몫의 합이 금액과 같으므로 **모두의 잔액을 더하면 항상 0** 이다.

**누가 누구에게.** 다음을 잔액이 모두 0 이 될 때까지 되풀이한다.

1. 받을 돈이 가장 많은 사람과 보낼 돈이 가장 많은 사람을 고른다. 같으면 사용자 id 가 작은 쪽.
2. 둘 중 작은 금액만큼 보내는 것으로 적고 잔액에서 뺀다.

정수 덧셈과 id 비교만 쓰므로 같은 데이터면 모든 기기의 결과가 같다. id 는 소문자 UUID 를 글자 순으로 비교한다. 송금은 최대 "잔액이 있는 사람 수 − 1" 번이다. 항상 가장 적은 횟수라고는 보장하지 않는다. 가족·룸메이트 규모에서는 규칙이 단순한 쪽을 고른다.

**검산 예시 1**(3명)

| 지출 | 낸 사람 | A 몫 | B 몫 | C 몫 |
| --- | --- | --- | --- | --- |
| 장보기 10,000 (3명) | A | 3,334 | 3,333 | 3,333 |
| 가스비 25,000 (3명) | B | 8,333 | 8,334 | 8,333 |
| 치킨 7,000 (A·C) | C | 3,500 | 0 | 3,500 |
| 몫의 합 (42,000) | | 15,167 | 11,667 | 15,166 |
| 낸 돈 (42,000) | | 10,000 | 25,000 | 7,000 |
| **잔액** (합 0) | | **−5,167** | **+13,333** | **−8,166** |

받을 사람은 B 뿐이고 보낼 돈은 C 가 더 많다 → **C → B 8,166**, B 에게 5,167 이 남는다 → **A → B 5,167**. 끝.

C 가 8,166 을 보냈다고 기록하면 `C 가 낸 8,166, B 의 몫 8,166` 인 행이 생긴다. C 는 −8,166 + 8,166 = 0, B 는 13,333 − 8,166 = 5,167, A 는 −5,167 그대로이고 제안은 "A → B 5,167" 하나만 남는다.

**검산 예시 2**(동점과 여러 명): 잔액 A +5,000, B +3,000, C −4,000, D −4,000.

| 순서 | 고른 사람 | 송금 | 남은 잔액 |
| --- | --- | --- | --- |
| 1 | 받을 A, 보낼 C(D 와 같아 id 가 작은 쪽) | C → A 4,000 | A 1,000 / B 3,000 / D −4,000 |
| 2 | 받을 B, 보낼 D | D → B 3,000 | A 1,000 / D −1,000 |
| 3 | 받을 A, 보낼 D | D → A 1,000 | 모두 0 |

**송금 기록.** 제안된 줄에서 [보냈다고 기록] 을 누르면 금액(고칠 수 있음)과 날짜를 확인하고 저장한다. 일부만 보냈으면 그만큼만 적으면 나머지가 다시 제안된다. 송금 기록은 고칠 수 없고 지우고 다시 적는다. "정산 완료" 상태는 따로 저장하지 않는다. 잔액이 모두 0 이면 "정산할 것이 없어요" 다.

두 사람이 오프라인에서 같은 송금을 각각 적으면 두 번 반영돼 방향이 뒤집힌다. 우연히 같은 금액을 두 번 보낸 것과 구별할 수 없어 자동으로 합치지 않는다. 대신 같은 사람·금액·날짜의 기록이 이미 있으면 저장 전에 "같은 송금 기록이 이미 있어요" 를 보이고, 정산 화면에 기록 목록을 두어 바로 지울 수 있게 한다.

### 결정 4: 나간 구성원의 지출과 잔액은 그대로 남긴다

실제 마이그레이션에서 확인한 것:

| 사실 | 근거 | 가계부에 주는 영향 |
| --- | --- | --- |
| `profiles` 행은 지워지지 않고 `auth.users` 외래 키도 없다 | `20261222000100` 의 `profiles` 주석 | `paid_by → profiles` 외래 키를 걸 수 있다 |
| 나가기·내보내기는 `group_members.deleted_at` 만 채우고, 다시 참여하면 같은 행을 되살린다 | `20261222000200`, `accept_invite` 의 `on conflict` | 사용자 id 가 같아 **다시 참여하면 잔액이 저절로 이어진다** |
| 계정 삭제는 이름을 "탈퇴한 구성원" 으로 바꾼다. 다시 가입하면 새 id 다 | `delete_account`, stage-2 AC16 | 지출은 남고 이름만 사라진다. 다시 가입한 사람은 다른 사람이다 |
| `clear_assignee` 는 `shopping_items` 만 고친다 | `20261224000100` | 가계부의 낸 사람·몫은 건드리지 않는다. **그대로 두면 된다** |
| 스트림은 지금 구성원의 `group_members` 와 `profiles` 만 보낸다 | `sync-config.yaml` | **문제: 나간 사람의 이름이 남은 사람의 휴대폰에서 사라진다** |

마지막 문제는 **`former_members` 테이블**로 푼다. 구성원 트리거가 나갈 때의 이름을 적고, 다시 참여하면 삭제 표시한다.

| 비교 | **A. 나갈 때의 이름을 따로 저장 (채택)** | B. 나간 사람의 프로필을 계속 동기화 | C. "나간 구성원" 으로만 표시 |
| --- | --- | --- | --- |
| 정산할 때 누구인지 | 안다 | 안다 | 여러 명이면 모른다 |
| 나간 뒤 바꾼 이름 | 전달되지 않음 | **옛 그룹에 계속 전달됨** | 전달되지 않음 |
| 기존 코드 영향 | 없음(새 테이블) | "지금 구성원" 조회가 모두 달라진다 | 없음 |

`group_members` 를 별칭으로 한 번 더 내보내는 방법도 있지만, 별칭이 기기의 테이블 이름이 되는 동작은 stage-3 T1 에서 관찰했을 뿐 공식 문서에서 찾지 못해 쓰지 않는다.

| 상황 | 결과 |
| --- | --- |
| 나가기·내보내기 | 지출·송금·잔액 변화 0. 이름 옆에 "나감". 잔액이 0 이 아니면 정산 제안에 계속 나온다 |
| 나간 사람과의 정산 | 남은 구성원이 송금 기록을 할 수 있다 |
| 나간 사람 자신 | 그 그룹의 가계부가 휴대폰에서 사라진다. 나가기 전에 알린다(아래) |
| 계정 삭제 | `former_members.name` 도 **모든 그룹에서**(전에 나간 그룹 포함) "탈퇴한 구성원" 으로 바꾼다. 하지 않으면 stage-2 AC16 의 "이름 0건" 이 깨진다 |
| 탈퇴한 구성원이 둘 이상, 같은 이름의 구성원 | 가계부에서는 사용자 id 순으로 두 번째부터 " (2)" 를 붙인다 |
| 혼자인 소유자의 계정 삭제 | 장보기와 같이 지출의 내용을 "삭제된 항목" 으로 바꾸고 삭제 표시한다. 금액은 익명 id 에만 연결된 채 남는다 |
| 그룹 삭제, 혼자인 소유자의 나가기 | 구성원 모두의 휴대폰에서 가계부가 사라진다. 서버에서도 그룹 이름, 장보기 항목, 지출 내용, `former_members` 의 이름을 바로 지운 값으로 바꾼다(Q10). 되살릴 수 없다 |
| 사람이 나가기 전에 오프라인에서 적은, 그 사람이 든 지출 | **받아들인다.** 서버는 "지금 구성원" 이 아니라 "이 그룹의 구성원인 적이 있는 사람" 인지를 본다. 거부하면 멀쩡한 지출을 잃는다 |
| 새 지출에 고를 수 있는 사람 | 지금 구성원만. 고칠 때는 그 지출에 이미 있는 나간 사람도 보인다 |

잔액이 남은 사람의 나가기를 막지는 않는다(Q5). 확인 창에 추가하는 문구:

- 나가기: "나가면 이 그룹의 가계부를 볼 수 없어요. 아직 **받을 돈 13,333원**이 남아 있어요."
- 내보내기: "아빠님에게 아직 **보낼 돈 5,167원**이 남아 있어요. 기록은 남아 있어 나중에 정산할 수 있어요."
- 그룹 삭제: "장보기와 가계부를 구성원 모두 볼 수 없게 되고, 되살릴 수 없어요."
- 계정 삭제: "그룹 가계부의 내 기록은 '탈퇴한 구성원' 으로 남아요."

### 결정 5: 충돌 정책

3단계 원칙(도착 순서, 기기 시계 무시, 다른 필드는 둘 다 반영, 삭제가 수정을 이김)을 그대로 쓰고 **돈 묶음**만 다르게 한다.

**돈 묶음 = `amount`, `paid_by`, `shares`.** 필드 단위로 합치면 안 된다. A 가 금액을 12,000 으로, B 가 나눌 사람을 2명으로 고친 것을 합치면 몫의 합이 금액과 달라진다. 도착 순서로 묶음 전체를 덮는 것도, 오래 오프라인이던 휴대폰이 며칠 전 금액으로 되돌리는 것을 아무도 모르게 만든다. 그래서 **먼저 도착한 것을 유지하고 늦은 쪽에게 알린다**(Q2).

| 필드·상황 | 규칙 | 예 |
| --- | --- | --- |
| 내용, 카테고리, 날짜 | 필드마다 나중에 닿은 값 | A 는 내용, B 는 날짜 → 둘 다 남는다 |
| 돈 묶음 대 다른 필드 | 둘 다 반영 | A 는 금액, B 는 내용 → 둘 다 |
| 돈 묶음 대 돈 묶음 | 먼저 닿은 것 유지. 늦은 변경은 `conflict` 로 거부하고 알린다 | 10,000 을 B 가 15,000, A 가 12,000 으로. B 가 먼저 → 15,000, A 에게 안내 |
| 한 번의 저장에 금액과 내용이 함께 있고 금액이 충돌 | 저장 전체를 거부. 절반만 반영하지 않는다 | |
| 삭제 대 수정 | **삭제가 이긴다.** 내용·카테고리·날짜만의 수정은 3단계처럼 `ignored`. 돈 묶음의 수정은 결과는 같고 `deleted` 로 알려 준다 | 금액을 고쳤는데 말없이 사라지지 않게 |
| 되살리기 | "실행 취소" 만 되살린다 | |
| 동시에 같은 지출 추가 | 둘 다 남긴다 | |
| `group_id`, `kind`, `created_by` | 바꿀 수 없음 | |

**판정 방법: `revision`.** 돈 묶음을 쓸 때마다 앱이 새 UUID v7 을 `revision` 에 함께 쓴다. 변경 전 값은 이미 있는 `trackedPrevious` 로 보낸다. PowerSync 도 서버와 버전이 다르면 거부하는 방식을 충돌 해결 방법으로 안내한다. [Custom conflict resolution](https://docs.powersync.com/handling-writes/custom-conflict-resolution)

| 순서 | 서버의 판단 | 결과 |
| --- | --- | --- |
| 1 | 보낸 `revision` 이 이미 처리한 것(`private.ledger_revisions`) | `ignored`. 응답을 잃고 다시 보낸 것이다 |
| 2 | `previous.revision` 이 서버의 `revision` 과 다름 | `conflict` |
| 3 | 같음 | 검사 뒤 반영하고 `revision` 을 기록 |

처리한 `revision` 을 남기는 이유: 오프라인에서 같은 지출을 두 번 고쳐 함께 보낸 뒤 응답을 잃으면, 서버에는 두 번째 값이 있어 첫 번째를 다시 받았을 때 충돌로 잘못 판단한다. 기록이 있으면 3단계에서 수용한 "재시도가 그사이의 수정을 덮는 틈" 도 돈 묶음에서는 없어진다.

**화면을 연 사이의 변경.** 입력 화면을 연 뒤 다른 사람의 수정이 도착했는데 그대로 저장하면, 로컬에서는 새 값 위에 쓰게 되어 서버도 충돌로 보지 못한다. 그래서 Repository 가 화면을 열 때의 `revision` 과 지금 행을 비교하고, 다르면 저장하지 않고 "그사이 금액이 바뀌었어요. 지금은 15,000원이에요" 를 보인다. 입력값은 남기고, 다시 저장하면 새 값을 기준으로 저장한다.

### 결정 6: 업로드는 새 RPC `apply_ledger_changes`

| 비교 | **A. 따로 둔다 (채택)** | B. `apply_shopping_changes` 를 넓힌다 |
| --- | --- | --- |
| 앱 변경 | 없음. 테이블 스펙의 `uploadFunction` 만 다르다 | 요청에 테이블 이름을 넣어야 한다 |
| 검증된 장보기 RPC | 그대로 | 다시 검증해야 한다 |
| 단점 | 요청 확인·잠금·반복 약 50줄이 겹친다 | 한 함수에 두 도메인의 규칙 |

```
apply_ledger_changes(user_id uuid, changes jsonb) returns jsonb
요청·응답 형식, wrong_user, 100건 한도, 그룹 id 순 for no key update 잠금, 항목별 예외 블록: apply_shopping_changes 와 같다
이유: not_allowed | invalid | limit_reached | conflict | deleted
```

`UploadQueue` 는 연속된 변경을 함수별로 묶어 순서대로 보내므로 장보기와 가계부가 섞여도 된다. 두 번째 요청이 실패하면 첫 요청의 변경도 다시 가지만 양쪽 모두 재전송에 안전하다.

| 검사 | 어기면 |
| --- | --- |
| 보낸 사람이 **지금** 구성원 | `not_allowed` |
| 추가: 이미 있는 id | 같은 그룹이면 `ignored`, 다른 그룹이면 `not_allowed` |
| 금액이 1~999,999,999 의 정수, `shares` 가 40명 이하의 객체, 값이 0 이상의 정수, 키가 소문자 UUID, **합 = 금액** | `invalid` |
| 낸 사람과 나눌 사람이 모두 이 그룹의 구성원이거나 구성원이었던 사람(`group_members` 에 행이 있음) | `invalid` |
| 송금은 몫이 1명이고 낸 사람과 다름, 카테고리와 내용이 NULL. 만든 뒤에는 삭제·되살리기만 | `invalid` |
| 돈 묶음의 일부만 있고 새 `revision` 이 없음, 다른 지출이나 다른 사람이 쓴 `revision` | `invalid` |
| 살아 있는 행이 그룹당 10,000개 미만(추가·되살리기) | `limit_reached`. 하루 5건씩 약 5년이다 |

- `created_by` 는 보낸 값을 무시하고 `auth.uid()` 를 쓴다. 상세에 "엄마가 적었어요" 로 보인다.
- 구성원 누구나 모든 지출과 송금을 고치고 지울 수 있다(Q3).
- 합계 검사는 RPC 외에 테이블의 CHECK 로도 건다. 어떤 경로로도 합이 틀린 행은 저장되지 않는다.

### 결정 7: 읽기 범위

PowerSync 는 RLS 를 거치지 않으므로 아래 조건이 다운로드의 유일한 방어선이다. `my_groups` 스트림에 두 줄을 더한다.

```yaml
      # 지운 것도 보낸다. 빼면 "실행 취소" 할 행이 기기에서 사라진다.
      - SELECT id, group_id, kind, amount, title, category, spent_on, paid_by, shares, revision, created_by, updated_at, deleted_at FROM ledger_entries WHERE group_id IN my_group_ids
      - SELECT id, group_id, user_id, name FROM former_members WHERE group_id IN my_group_ids AND deleted_at IS NULL
```

- 같은 스트림에서 같은 조건으로 거르는 조회는 묶음(bucket)을 함께 쓰므로 묶음 수가 늘지 않는다. [Bucket count](https://docs.powersync.com/sync/streams/bucket-count)
- `my_peers` 는 바꾸지 않는다. 나간 사람의 프로필은 지금처럼 내려가지 않는다.
- `former_members` 는 남은 구성원과 **나중에 들어온 구성원**에게도 보인다. 지출에 그 사람이 나오기 때문이다.
- 처음 동기화가 끝나기 전에는 잔액을 보이지 않는다. 일부만 받은 합계는 틀린 숫자다.
- 양 추정(실측 아님): 한 행을 약 500바이트로 잡으면 한도인 10,000행이 약 5MB, 하루 5건의 1년 치가 약 1MB 다. T7 에서 잰다.

### 결정 8: 화면

stage-2 에서 정한 대로 하단 탭을 넣는다: **장보기 / 가계부.** go_router 의 `StatefulShellRoute.indexedStack` 은 탭마다 화면 상태를 유지한다. [go_router 18.2.1](https://pub.dev/documentation/go_router/latest/go_router/StatefulShellRoute-class.html) 그룹·계정·입력·정산 화면은 `parentNavigatorKey` 로 탭 위에 덮는다(18.2.1 소스 주석).

```
[장보기 /]  [가계부 /ledger]
             ├ 지출 추가 /ledger/new, 수정 /ledger/entry/:id
             └ 정산 /ledger/settlement
그룹 /groups … (두 탭 위에 덮임)  그룹 상세 ─ [장보기 열기] [가계부 열기]
```

- `/groups` 는 지금처럼 `/` 아래에 두되 가계부에서는 `push` 로 열어, 뒤로 가면 가계부로 돌아오게 한다. 그룹 화면 안에서 `go` 로 이동한 뒤의 뒤로 가기는 장보기로 간다(지금과 같음). 가계부로는 [가계부 열기] 로 간다.
- 탭마다 `ScaffoldMessenger` 를 따로 둔다. 장보기의 "실행 취소" 가 가계부에 보이거나 지워지지 않게 하기 위해서다.

**가계부 화면**

```
우리집 ▾                         [그룹]
오프라인 · 보낼 변경 2개                      ← 3단계의 상태 줄
┌ 받을 돈 5,167원             [정산 보기] ┐
└ 아빠에게서                              ┘
‹  2026년 12월  ›          지출 42,000원
24일 목
  민수 → 엄마 송금              8,166원
  가스비     주거·공과금 · 엄마   25,000원
                          내 몫 8,334원
                                 [+ 지출]
```

(검산 예시 1 에서 A 아빠, B 엄마, C 민수이고, 민수의 송금을 기록한 뒤 엄마가 보는 화면)

| 상태 | 화면 |
| --- | --- |
| 로그인하지 않음, 그룹 없음, 세션이 끊김 | "그룹을 만들거나 참여하면 가계부를 함께 쓸 수 있어요" 와 [그룹 열기](Q1). 로그인은 기존 그룹 화면의 `SignedInGate` 가 처리한다. 장보기 탭은 그대로다 |
| 처음 받는 중 | "가계부를 받는 중이에요". 잔액과 "지출이 없어요" 는 보이지 않는다 |
| 받은 적 없이 오프라인 | "오프라인이에요. 연결되면 가계부를 받아요" |
| 그 달에 없음 / 아예 없음 | "이 달에는 지출이 없어요" / "첫 지출을 적어 보세요" |
| 혼자인 그룹 | 지출만 보이고, 잔액이 모두 0 이면 정산 카드는 숨긴다 |
| 잔액 0 | "정산할 것이 없어요" |
| 정산 화면에서 오프라인이거나 보낼 변경이 있음 | "아직 받거나 보내지 못한 지출이 있을 수 있어요. 송금 전에 확인하세요" |
| 보던 그룹이 사라짐 | "보던 그룹을 더 볼 수 없어요" 와 그룹 고르기. **다른 그룹으로 자동 전환하지 않는다.** 입력 중이면 저장을 막고 이유를 보이며 입력값은 남긴다 |
| 읽기 오류 | 오류와 [다시 시도] |

**어느 그룹인가.** 가계부는 고른 그룹을 `cache_current_ledger` 에 따로 저장한다. 처음에는 장보기에서 보던 그룹, 없으면 가장 먼저 만들어진 그룹이다. 장보기의 선택을 바꾸지 않는 이유: 일부러 "이 휴대폰" 을 보던 사람의 장보기가 그룹으로 바뀌어 개인 물건이 공유될 수 있다. 그룹이 2개 이상이면 입력 화면의 저장 버튼 위에 "'우리집' 가계부에 저장돼요" 를 보인다.

**입력 화면**(전체 화면, 저장까지 필수 입력은 금액 하나)

| 항목 | 기본값 | 검사 문구 |
| --- | --- | --- |
| 금액 | 빈칸, 숫자 자판. 세 자리마다 쉼표 | "금액을 입력하세요", "999,999,999원까지 쓸 수 있어요" |
| 내용, 카테고리, 날짜 | 빈칸, 기타, 오늘 | "내용은 100자까지 쓸 수 있어요" |
| 낸 사람 | 나 | |
| 나눌 사람 | 지금 구성원 모두, 똑같이 | "나눌 사람을 한 명 이상 고르세요" |
| 직접 입력으로 바꿈 | 똑같이 나눈 값에서 시작 | "합계가 500원 모자라요" / "500원 넘어요". 맞을 때까지 저장할 수 없다 |

"내" 가 누구인지는 로그인 상태가 아니라 동기화 데이터의 주인(`SyncState.ownerId`)으로 판단해 오프라인 시작에도 동작한다.

날짜 선택 창을 한국어로 보이려면 `MaterialApp` 에 지역화가 필요하다. 지금 앱에는 설정이 없다. `material_ui` 가 번역을 직접 담고 있어 패키지 추가 없이 `GlobalMaterialLocalizations.delegates` 와 `Locale('ko')` 를 지정한다. [material_ui](https://pub.dev/packages/material_ui)

**장보기에서 이어 적기.** 장보기를 다 담았을 때의 축하 카드에 [지출 적기] 를 둔다([디자인](design-market.md)). 그룹 목록을 보고 있을 때만 보이고, 누르면 그 그룹의 입력 화면이 카테고리 "식비·장보기" 로 열린다. 담은 물건의 이름이나 금액은 옮기지 않는다. 장보기는 가계부를 모르므로 `app_router.dart` 가 함수로 넘긴다. T11 에서 만든다.

**거부된 변경**

| 이유 | 문구 | 할 수 있는 것 |
| --- | --- | --- |
| `conflict` | "그사이 다른 사람이 금액을 고쳤어요. 내가 적은 금액은 12,000원이에요" | [지출 열기], [확인] |
| `deleted` | "다른 사람이 지운 지출이라 고치지 못했어요" | [내용 복사], [확인] |
| `not_allowed` | "그룹을 더 볼 수 없어 저장되지 않았어요" | [내용 복사], [확인] |
| `limit_reached` | "이 그룹의 가계부가 가득 차 저장되지 않았어요" | [내용 복사], [확인] |
| `invalid` | "저장하지 못했어요" | [내용 복사], [확인] |

거부된 추가를 담을 개인 가계부가 없으므로 "이 휴대폰 목록에 담기" 대신 `12월 24일 치킨 7,000원` 을 복사하게 한다. 각 탭은 **자기 테이블의 거부만** 보이고 [모두 확인] 도 자기 것만 지운다. 거부가 남은 탭에는 아이콘에 배지를 단다. 그룹이 하나도 없어도 거부가 있으면 그 줄은 보인다(3b D2 와 같은 이유). 보낼 변경 수는 큐가 하나이므로 두 탭이 같은 숫자를 보인다.

**접근성**: 색이 아니라 글자로 구분한다("받을 돈", "보낼 돈"). 지출 한 줄은 "치킨, 외식, 민수가 낸 7,000원, 내 몫 3,500원" 으로 한 번에 읽힌다. 화살표는 "민수가 엄마에게 8,166원" 으로 읽힌다. 버튼은 48dp 이상. 글자 2배(320x568)에서 금액은 잘리지 않고 다음 줄로 내려간다. 긴 이름은 줄을 바꾼다(3c R4).

### 결정 9: 다시 쓰는 것과 옮기는 것

| 대상 | 처리 |
| --- | --- |
| `UploadQueue`, `RejectionLog`, `PowerSyncSyncEngine`, `SupabaseSyncBackend`, `SyncConnection` | **바꾸지 않는다.** 스펙에 `uploadFunction: apply_ledger_changes`, `trackedPrevious: [revision]` 만 준다. 큐와 거부 기록은 테이블을 모른다 |
| 로그아웃 경고, 계정 전환, 보관 | 그대로 적용된다. 시험에 가계부 행을 더한다 |
| 상태 줄·자세히 시트·`SyncNoticeNotifier` | 지금은 `features/shopping/presentation` 에 있어 가계부가 import 할 수 없다. `core/sync_status` 로 옮기고, 볼 테이블 이름과 거부 한 줄을 그리는 함수를 인자로 받는다. `core` 는 feature 를 모른다. 장보기의 화면과 Key 는 그대로 둔다 |
| `ensureWritable`(그룹이 있고 숨김 상태가 아닌지) | `core/db/group_guard.dart` 로 뺀다. 가계부가 같은 규칙을 쓴다 |
| 그룹·구성원 읽기 | 3단계 원칙대로 groups 의 `data` 를 import 하지 않고 `AppDatabase` 의 테이블을 직접 조회한다 |
| `DriftItemRepository` | 공통화하지 않는다. 체크·담당자·수량이 가계부에 없다 |
| 그룹 화면의 [가계부 열기], 나가기 문구의 잔액 | 그룹 화면은 가계부를 모른다. 지금의 `onOpenShopping` 처럼 `app_router.dart` 가 함수로 넘긴다 |

**기존 앱 데이터**: 새 테이블 3개만 더해지므로 로컬 마이그레이션은 없다(stage-1 스파이크). `local_*`, `shopping_items`, 큐의 정의는 바꾸지 않는다. 서버는 이미 나간 구성원을 `former_members` 에 한 번 채운다. 3단계 앱은 모르는 테이블이 내려와도 읽지 않는다. 순서는 항상 서버 → 스트림 → 앱이다.

### 폴더 구조

```
supabase/migrations/   <시각>_ledger_entries.sql, _ledger_changes.sql, _ledger_sync.sql      (+)
supabase/tests/database/ 05_ledger_test.sql, 06_ledger_changes_test.sql (+), 00_permissions_test.sql, 03_account_test.sql (~)
powersync/sync-config.yaml                                                                    (~)
lib/app.dart           (~ 한국어)
lib/core/router/       app_router.dart, app_routes.dart (~), app_shell.dart (+ 하단 탭)
lib/core/db/           app_database.dart (~), group_guard.dart (+)
lib/core/sync_status/  sync_notice.dart, sync_status_bar.dart, sync_details_sheet.dart  (shopping 에서 옮김)
lib/features/shopping/presentation/  shopping_rejection_tile.dart (+), 옮긴 파일 3개 (-)
lib/features/ledger/   (+)
  domain/        ledger_entry, ledger_date(날짜·달), ledger_category, money(원 표시·입력), split, settlement,
                 ledger_group(그룹·사람), ledger_input, ledger_repository, ledger_directory
  data/          ledger_tables, drift_ledger_repository, drift_ledger_directory
  presentation/  ledger_screen, entry_screen, settlement_screen, ledger_notifier, entry_form_notifier, ledger_messages,
                 widgets/ balance_card, month_header, entry_tile, amount_field, people_field, category_field,
                          transfer_sheet, group_picker, ledger_rejection_tile
test_backend/sync/     ledger_access_test.dart, ledger_conflict_test.dart, ledger_member_test.dart (+)
```

의존 규칙(`import_rules_test.dart`)과 예외 목록은 바꾸지 않는다.

### 핵심 클래스·인터페이스 시그니처

```dart
// features/ledger/domain
extension type const LedgerDate._(String value) { // 'YYYY-MM-DD'
  static LedgerDate? tryParse(String text);
  factory LedgerDate.today(Clock clock); // 휴대폰의 시간대
}
// LedgerMonth: int year, int month, previous, next
enum LedgerKind { expense, transfer }
enum LedgerCategory { groceries, dining, housing, household, transport, health, education, leisure, other }
// LedgerEntry(freezed): String id, LedgerKind kind, int amount, String? title, LedgerCategory category,
//   LedgerDate spentOn, String paidBy, Map<String, int> shares, String revision, String createdBy
// LedgerPerson: String userId, String name, bool isCurrent
// LedgerGroup: String groupId, String name, List<LedgerPerson> people, String me
// Transfer: String from, String to, int amount

/// 합은 항상 amount. people 이 비어 있으면 ArgumentError.
Map<String, int> splitEvenly(int amount, {required Set<String> people, required String paidBy});
/// 잔액의 합이 0 이 아니면 ArgumentError.
List<Transfer> suggestTransfers(Map<String, int> balances);

// ExpenseInput: 검증된 값만 담는다. static ExpenseInputError? validate(...)
abstract interface class LedgerRepository { // 그룹 하나
  Stream<List<LedgerEntry>> watchMonth(LedgerMonth month); // 지출과 송금
  Stream<Map<String, int>> watchBalances(); // 0 인 사람은 빠짐
  Stream<List<LedgerEntry>> watchTransfers();
  Future<LedgerEntry?> find(String id);
  Future<String> addExpense(ExpenseInput input);
  /// base 는 화면을 열 때 본 값. 달라진 것만 쓴다.
  Future<void> editExpense(String id, ExpenseInput input, {required LedgerEntry base});
  Future<bool> hasSameTransfer(Transfer transfer, LedgerDate date);
  Future<String> recordTransfer(Transfer transfer, LedgerDate date);
  Future<void> softDelete(String id);
  Future<void> restore(String id);
}
// 예외: LedgerGoneException(그룹), LedgerEntryNotFoundException, LedgerEntryChangedException(LedgerEntry current)

// LedgerGroups: LedgerGroup? current, List<LedgerGroup> groups, bool isLost
abstract interface class LedgerDirectory {
  Stream<LedgerGroups> watch();
  Future<void> select(String groupId);
}

// core/db/group_guard.dart
Future<bool> canWriteToGroup(AppDatabase database, String groupId); // 쓰기와 같은 트랜잭션에서 부른다

// core/sync_status
@riverpod
class SyncNoticeNotifier { SyncNotice? build(String table); /* retry, dismiss */ }
SyncStatusBar({required String table, required Widget Function(SyncRejection) rejectionTile, bool onlyRejections});

// features/groups/presentation: GroupScreen 에 인자 추가
// Future<void> Function(String groupId) onOpenLedger;
// Future<int> Function(String groupId, String userId) balanceOf; // 읽지 못하면 문구를 빼고 진행
```

### 데이터 흐름

- **읽기**: 화면 → Notifier → `LedgerRepository` → 로컬 SQLite. 목록은 한 달씩, 잔액은 SQL 의 `json_each(shares)` 로 합친 정수를 받아 `suggestTransfers` 로 계산한다. 잔액은 서버가 계산해 주지 않는다. 오프라인에서도 같아야 한다.
- **쓰기**: Repository 트랜잭션(그룹 확인 → 돈 묶음과 `revision` 을 한 UPDATE 로) → 큐에 변경 1건 → 화면 갱신 → RPC → 서버 상태 수신.
- **거부**: `sync_rejections` 기록 → 큐 완료 → 로컬이 서버 상태로 돌아감 → 탭의 줄과 배지.

로그에는 오류 종류와 건수만 남긴다. 금액, 내용, 이름은 남기지 않는다.

### 서버 스키마

`ledger_entries`

| 컬럼 | 타입 | 규칙 |
| --- | --- | --- |
| `id` | uuid PK | 앱이 만든 UUID v7 |
| `group_id` | uuid NOT NULL → `groups` | 인덱스. 불변 |
| `kind` | text NOT NULL | `expense`, `transfer`. 불변 |
| `amount` | bigint NOT NULL | 1~999,999,999 |
| `title` | text | 1~1,000 코드포인트 또는 NULL. 송금은 NULL |
| `category` | text | 지출은 필수, 송금은 NULL |
| `spent_on` | date NOT NULL | |
| `paid_by` | uuid NOT NULL → `profiles` | 송금이면 보낸 사람 |
| `shares` | jsonb NOT NULL | 결정 1. CHECK `private.is_valid_shares(shares, amount)`. 송금이면 받은 사람 1명 |
| `revision` | uuid NOT NULL | 돈 묶음의 버전 |
| `created_by` | uuid NOT NULL → `profiles` | 서버가 정함 |
| `updated_at`, `deleted_at` | timestamptz | 서버 시각 |

| 대상 | 규칙 |
| --- | --- |
| `former_members` | `id`(= `group_members.id`), `group_id`, `user_id`, `name`, `updated_at`, `deleted_at`. 살아 있는 그룹에서 나간 사람만 |
| `private.ledger_revisions` | `id`(= revision) PK, `entry_id`, `user_id`, `applied_at`. 추가와 돈 묶음 수정마다 1행. 동기화 대상 아님 |
| 앱 역할 | 새 테이블 3개의 권한이 **모두 없다.** RLS 는 켜고 정책은 만들지 않는다 |
| 구성원 트리거 `track_former_member` | `group_members.deleted_at` 이 채워지면 이름을 적고, 비워지면(다시 참여) 삭제 표시. 그룹이 이미 삭제됐으면 적지 않는다. 기존 `clear_assignee` 는 그대로 |
| `private.close_group` | 그룹을 닫는 모든 경로(그룹 삭제, 혼자 나가기, 혼자인 소유자의 계정 삭제)가 지나는 곳이다. 그룹 이름은 "삭제된 그룹", 장보기 항목과 지출의 내용은 "삭제된 항목"(수량은 NULL)으로 바꾸고 삭제 표시하며, `former_members.name` 은 "탈퇴한 구성원" 으로 바꾼다. 송금의 `title` 은 NULL 그대로 둔다. 이미 닫힌 그룹도 마이그레이션에서 한 번 정리한다(Q10) |
| `delete_account` | 이 사람의 `former_members.name` 전부를 "탈퇴한 구성원" 으로. 혼자인 그룹의 내용은 `close_group` 이 지우므로 여기 있던 같은 처리는 뺀다. 구성원 행을 고친 **뒤에** 해야 트리거가 적은 실명도 바뀐다 |
| publication, `powersync_role` | `ledger_entries`, `former_members` 를 더해 각각 6개. `ledger_revisions` 는 넣지 않는다 |
| `00_permissions_test.sql` | 함수 1개, publication·SELECT 2개씩 추가. 나머지 허용 목록은 그대로 |

잠금 순서는 지금과 같다(사용자 → 그룹 id 순 → 행). 내보낸 뒤의 쓰기는 반드시 거부된다.

### 로컬 스키마·동기화 규칙 변경

| 테이블 | 종류 | 컬럼(`id` 제외) |
| --- | --- | --- |
| `ledger_entries` | 동기화 (신규) | 서버와 같음. `amount` 는 integer, 나머지는 text. `uploadFunction: apply_ledger_changes`, `trackedPrevious: [revision]` |
| `former_members` | 동기화, 읽기만 (신규) | `group_id`, `user_id`, `name` |
| `cache_current_ledger` | localOnly (신규) | `group_id`, `is_lost`. id 는 계정 id. 로그아웃하면 지워진다 |

동기화 테이블은 `id`·`updated_at`·`deleted_at` 규약을 따른다. `former_members` 는 앱이 쓰지 않으므로 3단계의 `group_members` 처럼 필요한 컬럼만 받는다. 충돌 정책은 결정 5.

## 사용자가 직접 준비할 것

T1~T16 에는 필요 없다. T17 에는 3단계의 준비물(Supabase 개발 프로젝트, 메일, PowerSync 인스턴스)이 있어야 한다. 원격 마이그레이션과 스트림 배포는 매번 사용자가 승인하고 직접 실행한다.

## 작업 분할

예상은 앞 단계와 같은 기준으로 **사람이 할 때의 작업 크기**이며 실측이 아니다. 한 행이 커밋 하나이고, 커밋마다 `flutter analyze` 와 `flutter test` 가 통과해야 한다.

| ID | 작업 | 산출물 | 예상 |
| --- | --- | --- | --- |
| T1 | 스파이크(아래 표). 결과를 이 문서에 기록 | 임시 프로젝트, 문서 | 3h |
| T2 | 테이블 3개, 합계 검사, 구성원 트리거와 기존 행 채우기, 계정 삭제 보완, 닫힌 그룹의 내용 지우기와 기존 행 정리(Q10), publication, pgTAP | `supabase/migrations`, `05_ledger_test.sql`, `00`·`03` | 4h |
| T3 | `apply_ledger_changes` 와 pgTAP | `06_ledger_changes_test.sql` | 4h |
| T4 | 스트림, 읽기·쓰기 침투 시험, 개발 서버 점검 도구에 새 테이블과 RPC 추가 | `sync-config.yaml`, `ledger_access_test.dart`, `tool/check_dev_project.dart` | 3h |
| T5 | 계산 규칙: 날짜, 금액, 나누기, 정산 | `features/ledger/domain`, 단위 테스트 | 3h |
| T6 | 로컬 테이블, `group_guard`, Repository | `features/ledger/data`, `core/db` | 4h |
| T7 | 두 기기 충돌·재전송·구성원·계정 전환 시험, 10,000행 측정 → **PR 4a** | `ledger_conflict_test.dart`, `ledger_member_test.dart` | 4h |
| T8 | 상태 줄·거부 목록을 `core/sync_status` 로 옮김(장보기 동작 변화 없음) | `core/sync_status`, 기존 테스트의 import | 3h |
| T9 | 하단 탭, 경로, 한국어, 그룹 고르기, 안내 화면 | `app_shell.dart`, `ledger_directory`, 위젯 테스트 | 4h |
| T10 | 달별 목록, 삭제와 실행 취소 | `ledger_screen.dart` | 3h |
| T11 | 입력 화면: 금액·내용·카테고리·날짜·낸 사람·똑같이 나누기. 축하 카드의 [지출 적기] | `entry_screen.dart` | 4h |
| T12 | 직접 입력, 수정, 연 사이의 변경 안내 | `people_field.dart` | 3h |
| T13 | 거부 문구·복사·배지, 접근성·큰 글자 → **PR 4b** | `ledger_rejection_tile.dart` | 3h |
| T14 | 잔액 카드, 정산 화면, 송금 기록 | `settlement_screen.dart` | 4h |
| T15 | 나간 구성원 표시, 그룹·계정 확인 문구, [가계부 열기] | `features/groups/presentation`, `delete_account_dialog.dart` | 3h |
| T16 | iOS E2E, 기존 E2E 회귀, README | `integration_test/ledger_flow_test.dart` | 4h |
| T17 | 개발 서버 배포(사용자)와 확인 → **PR 4c** | 결과 기록 | 2h |

합계 58h: 4a 25h, 4b 20h, 4c 13h.

### T1 에서 확인할 것

| 확인 | 기대와 다르면 |
| --- | --- |
| `bigint`·`date`·`jsonb` 가 기기에 정수·`YYYY-MM-DD`·JSON 글자로 온다(날짜의 실제 글자 형식은 문서에 없어 **미확인**) | 스트림에서 형을 바꾸거나 읽을 때 변환한다 |
| 로컬에서 글자로 쓴 `shares` 가 RPC 를 거쳐 돌아온 뒤에도 같은 값으로 읽힌다 | 서버의 정규화를 고친다 |
| 돈 묶음을 두 번 고친 큐에서 두 번째 PATCH 의 `previous.revision` 이 첫 번째 `revision` 이다 | 이전 값을 별도 컬럼 `base_revision` 으로 보낸다 |
| 탭 전환 때 입력·스크롤 유지, 그룹 화면이 탭을 덮음, 가계부에서 연 그룹 화면의 뒤로 가기, 탭별 `ScaffoldMessenger` | 경로 구성을 바꾼다 |
| `showDatePicker` 가 한국어로 보인다 | 날짜 고르기를 직접 만든다 |

**결과**(2026-12-30, 로컬 스택). 화면에 관한 두 줄은 4b 에서 확인한다.

| 확인 | 결과 | 근거 |
| --- | --- | --- |
| 컬럼의 형식 | 기대와 같음. `amount` 는 정수, `spent_on` 은 `2026-12-24`, `shares` 는 JSON 글자. 변환이 필요 없다 | `ledger_access_test.dart` |
| `shares` 왕복 | 같은 값. 앱은 텍스트 컬럼이라 JSON 을 **문자열로** 보내므로 서버가 다시 해석한다. `7000.0` 은 `7000` 으로 저장된다 | `06_ledger_changes_test.sql`, `ledger_conflict_test.dart` |
| 두 번째 수정의 `previous.revision` | 첫 번째 수정의 `revision` 이다 | `drift_ledger_repository_test.dart` |

## 구현하며 바꾼 것 (4a)

| 설계 | 구현 | 이유 |
| --- | --- | --- |
| 닫힌 그룹의 정리를 `close_group` 안에 둔다 | `private.erase_group_content` 로 빼고 `close_group` 이 부른다 | 이미 닫힌 그룹을 정리하는 마이그레이션이 같은 규칙을 쓴다 |
| 이름의 글자 규칙을 다시 쓴다 | `private.visible_text` 로 빼고 `clean_name` 과 지출 내용이 함께 쓴다 | 서버의 규칙이 두 벌로 갈라지지 않는다. 이름의 동작은 그대로다 |
| 성능(AC20)을 `ledger_member_test.dart` 에서 잰다 | `ledger_scale_test.dart` 로 나눴다 | 오래 걸리는 시험을 따로 돌릴 수 있다 |
| 업그레이드(AC31)를 3c 커밋의 DB 파일로 확인한다 | `ledger_upgrade_test.dart` 가 새 테이블 3개를 뺀 스펙으로 DB 를 만든다. 나머지 스펙은 3c 와 같다 | CI 에서 되풀이할 수 있다. 이전 앱이 먼저 받은 지출이 업데이트 뒤 보이는 것도 확인한다 |

## 완료 기준 (AC)

"로컬 스택", A(소유자)·B(구성원)·C(외부인), `<defs>`, "수렴"(재연결 뒤 10초 안에 두 기기의 전체 행이 같고 큐 0)은 [stage-3](stage-3.md) 과 같은 뜻이다.

| ID | 기준 | 검증 방법(명령·입력) | 기대 결과(수치) |
| --- | --- | --- | --- |
| AC1 | 분석·포맷·코드 생성 | `flutter analyze`, `dart format --output=none --set-exit-if-changed lib test test_backend integration_test`, `dart run build_runner build` 뒤 `git status --porcelain` | 모두 exit 0, 문제 0, 출력 0줄 |
| AC2 | 전체 테스트(서버 없이) | `flutter test` | 실패 0, 건너뜀 0. `local_shopping_items`·`shopping_items` 스펙 변경 0 |
| AC3 | 스택 재현 | `tool/reset_backend.sh` 2회, `supabase db diff` | exit 0, 차이는 `powersync_role` 의 `LOGIN` 1줄뿐 |
| AC4 | 서버 규칙 | `supabase test db` | 실패 0. publication 6개, `powersync_role` SELECT 6개, 앱 역할의 새 테이블 권한 0. 그룹 삭제·혼자 나가기·계정 삭제 뒤와 전에 닫힌 그룹 모두에서 그룹·항목·지출·나간 사람의 원래 이름과 내용 0건, 열린 그룹의 변화 0 |
| AC5 | **읽기 침투** | `flutter test test_backend/sync/ledger_access_test.dart <defs>`: A·B 의 그룹에 지출 3·송금 1, 나간 사람 1. C, 내보낸 B(기존 토큰), 비로그인으로 동기화. C 가 REST 로 새 테이블 3개 조회 | C 와 내보낸 B 에게 `ledger_entries`·`former_members` 0행, 비로그인 401, REST 거부 3. 같은 조건의 A 는 4행·1행 |
| AC6 | **쓰기 침투** | 같은 파일: C 와 내보낸 B 가 추가·수정·삭제·되살리기(8회), B 가 다른 그룹의 지출 id 로 PUT, `group_id`·`kind`·`created_by` 바꾸기, 다른 `user_id`, 테이블 직접 쓰기 | 8회 `not_allowed`, A 의 데이터 변화 0, `created_by` 는 항상 보낸 사람, 다른 `user_id` 는 요청 전체 거부, 직접 쓰기 거부 |
| AC7 | **값 검사** | `supabase test db`(`06_ledger_changes_test.sql`): 금액 0, −1, 1,000,000,000, 1.5, `"10"`. 몫의 합이 1원 모자람·넘침, 음수 몫, 빈 몫, 41명, 대문자 UUID 키, 구성원이었던 적 없는 사람. 송금의 몫 2명·자기 자신, `revision` 없는 금액 수정. `7000.0` | 앞의 것은 모두 `invalid` 이고 행 변화 0. `7000.0` 은 `7000` 으로 저장 |
| AC8 | 한도 | 같은 파일: 살아 있는 행 9,999개에서 추가 2, 지운 행 되살리기 1 | `applied` 1, `limit_reached` 2 |
| AC9 | 나누기 | `flutter test test/features/ledger/domain`: 결정 3 의 표 4행, 금액 1~1,000 × 사람 1~20 전부 | 표와 같음. 20,000가지 모두 합 = 금액, 사람 사이 차이 1원 이하 |
| AC10 | 정산 | 같은 명령: 검산 예시 1·2, 송금 기록 뒤, 임의의 지출 1,000묶음(시드 고정), 입력 순서를 섞어 반복 | 예시와 같음. 잔액 합 0, 제안대로 보내면 모두 0, 송금 수 ≤ 잔액이 있는 사람 − 1, 순서를 섞어도 결과 같음 |
| AC11 | 부동소수 없음 | `grep -rnw -e double -e num -e toDouble lib/features/ledger/domain lib/features/ledger/data` | 0건 |
| AC12 | 온라인 전파와 오프라인 재연결 | `flutter test test_backend/sync/ledger_conflict_test.dart <defs>`: A 를 끊고 추가 3·금액 수정 1·내용 수정 1·삭제 1·송금 1 → DB 를 닫고 다시 열기 → 연결 | 끊긴 동안 로컬에 즉시 반영, 재시작 뒤 큐 유지, 수렴. **두 기기의 잔액과 송금 제안이 같음** |
| AC13 | **충돌** | 같은 파일: 두 기기를 끊고 결정 5 의 각 행을 수정한 뒤 A→B, B→A 두 순서로 연결 | 표와 같음. 금액 대 금액은 먼저 온 값, 늦은 쪽에 `conflict` 1건. 모든 경우 몫의 합 = 금액, 수렴 |
| AC14 | **재전송** | 같은 파일: 오프라인에서 금액을 2번 고쳐 함께 보내고 응답만 버림 → 그사이 B 가 금액을 고침 → 재시도 | B 의 값 유지, 거부 0, 큐 0 |
| AC15 | 삭제 | 같은 파일: 삭제 대 내용 수정, 삭제 대 금액 수정, 삭제 뒤 PUT 재전송, 실행 취소 | 삭제 유지·거부 0 / 삭제 유지·`deleted` 1 / 되살아남 0 / 복원 1. 수렴 |
| AC16 | 연 사이의 변경 | `flutter test test/features/ledger/data`: 화면을 연 뒤 금액이 바뀐 행에 금액 저장, 내용만 저장. 그룹이 사라진 뒤 저장 | 첫째는 `LedgerEntryChangedException` 이고 쓰기 0, 둘째는 내용만 바뀜, 셋째는 `LedgerGoneException`, 큐 0 |
| AC17 | **나간 구성원** | `flutter test test_backend/sync/ledger_member_test.dart <defs>`: 잔액이 있는 B 의 나가기, 내보내기, 계정 삭제(각각 다른 그룹에서 전에 나간 적도 있음), 다시 참여. B 가 나가기 전 A 가 오프라인에서 적은 B 포함 지출을 나중에 전송 | A 의 모든 잔액 변화 0. 이름은 나갈 때의 이름, 계정 삭제 뒤 서버 전체에서 B 의 이름 0건. 다시 참여하면 `former_members` 0행이고 잔액 이어짐. 늦은 지출 `applied` |
| AC18 | 계정 전환 | 같은 파일: 오프라인 지출 2개 → 버리고 로그아웃, 세션 거부 뒤 C 로그인 | C 에게 A 의 가계부 0행, C 이름으로 올라간 변경 0, `local_shopping_items` 변화 0 |
| AC19 | 큐 | 같은 파일: 장보기와 가계부 쓰기를 번갈아 150건, 그중 거부될 것 3건 | 거부 3건 기록, 나머지 147건 반영, 큐 0 |
| AC20 | 성능(호스트) | 같은 파일에서 출력: 지출 10,000행의 잔액 계산, 9,800행이 있는 그룹에 100건 업로드 | 잔액 200ms 이하, RPC 1회 3초 이하(시간 초과 15초) |
| AC21 | 화면 상태 | `flutter test test/features/ledger/presentation`: 결정 8 의 상태 표 각 행 | 상태별 문구 1개. 첫 동기화 전 잔액 0개. 다른 그룹으로 자동 전환 0회 |
| AC22 | 입력 | 같은 명령: 금액 없음, 999,999,999, 1,000,000,000 붙여넣기, 쉼표·글자 섞인 붙여넣기, 나눌 사람 0명, 직접 입력 합계 ±500원, 저장 두 번 탭, 저장 실패 | 문구 1개씩, 저장소 호출은 맞는 값에서만 1회, 실패해도 입력값 유지 |
| AC23 | 날짜 | `flutter test test/features/ledger` 를 `TZ=Asia/Seoul`, `TZ=America/Los_Angeles` 로 각각 실행: 현지 23:30·00:30 에 추가, 저장된 날짜를 읽기 | 추가한 휴대폰의 그날 날짜, 읽을 때 변화 0일 |
| AC24 | 거부 표시 | 같은 명령: 이유 5가지, 장보기 거부 1 + 가계부 거부 1, 그룹 0개에서 거부 1 | 문구 1개씩, 탭마다 자기 것 1건, 한쪽 [모두 확인] 뒤 다른 쪽 1건 유지, 그룹이 없어도 줄 1개 |
| AC25 | 접근성 | 같은 명령: 320x568, 글자 1배·2배, 20명·이름 20자·금액 999,999,999 로 목록·입력·정산. `labeledTapTargetGuideline`, `androidTapTargetGuideline` | 넘침 0, 위반 0, 이름과 금액의 잘림 0 |
| AC26 | 탭과 이동 | `flutter test test/core/router test/features`: 장보기에 글자를 입력하고 탭 왕복, 장보기 "실행 취소" 가 뜬 채 탭 이동, 가계부에서 그룹 화면을 열고 뒤로, 로그인하지 않고 두 탭 | 글자 유지, 가계부에 SnackBar 0·돌아오면 1, 가계부로 복귀, 장보기 추가 성공·가계부 안내 1개 |
| AC27 | 정산 화면 | `flutter test test/features/ledger/presentation`: 예시 1 을 넣고 일부 송금 5,000 → 나머지, 같은 송금 다시 기록, 기록 삭제, 나간 구성원과 정산 | 제안이 C → B 3,166 으로 바뀜, 다 보내면 "정산할 것이 없어요", 중복 확인 1회, 삭제하면 원래 제안 |
| AC28 | 그룹 확인 문구 | `flutter test test/features/groups test/features/auth`: 잔액 +13,333, −5,167, 0, 읽기 실패에서 나가기·내보내기 | 금액 문구 1·1·0·0개. 읽기 실패여도 나가기 가능 |
| AC29 | iOS E2E | 전용 시뮬레이터: `flutter test integration_test/ledger_flow_test.dart -d <ID> <defs>`. 화면은 A, 같은 프로세스의 두 번째 DB 는 B. 지출 추가 → B 가 금액 수정 → A 화면 확인 → 끊고 추가 → 재연결 → 송금 기록. 기존 E2E 도 파일별 실행 | 모두 exit 0. B 의 수정이 10초 안에 화면에 보임, 재연결 뒤 두 DB 의 송금 제안이 같음 |
| AC30 | 비밀값·계층·크기 | stage-3 AC25 와 같은 명령 | 0건, 0개, 위반 0(허용 목록 변경 0), 모두 250줄 이하 |
| AC31 | 업그레이드 | 3c 커밋의 코드로 만든 DB 파일(이 휴대폰 목록 3, 그룹 목록 3, 보내지 못한 변경 2)을 새 코드로 열고 연결 | `local_shopping_items` 행 값 변화 0, 변경 2개 전송, 큐 0 |
| AC32 | CI | PR 3개의 GitHub Actions | 두 job success, 저장소 비밀값 사용 0, `backend` job 15분 이내 |
| AC33 | 개발 서버 (**조건부**: 준비물) | 기기 2대에서 `dart_defines.dev.json` 으로 지출 추가, 비행기 모드 추가 → 해제. AC5 의 범위는 `tool/check_dev_project.dart` 로 확인 | 10초 안에 표시, 두 기기의 정산 같음, C 에게 0행. 준비물이 없으면 **미검증** |

재실행 범위: 4a 는 AC1~AC20, AC30~AC32. 4b 는 AC1, AC2, AC16, AC21~AC26, AC30, AC32. 4c 는 전체.

## 리스크·안전

| 리스크 | 영향 | 대응 |
| --- | --- | --- |
| **스트림 조건 실수** | RLS 가 막지 않으므로 다른 가족의 지출 노출 | 기존 `my_group_ids` 만 쓴다, AC5 를 CI 에서 매번 실행, reviewer 필수 확인 |
| 기기마다 정산이 다름 | 가족 간 다툼, 앱을 믿지 못함 | 몫을 저장, 정수만 사용, 동점 규칙, 합계 CHECK, AC10·AC12·AC13. 동기화가 덜 됐으면 송금 전에 알린다 |
| 금액 충돌이 거부되는 것이 낯섦 | "왜 저장이 안 됐지" | 적은 금액을 문구에 담고 [지출 열기] 로 바로 고치게 한다. 충돌은 같은 지출의 금액을 두 사람이 동시에 고칠 때만 생긴다 |
| 같은 송금을 두 사람이 기록 | 정산 방향이 뒤집힘 | 저장 전 확인, 기록 목록에서 삭제. 둘 다 오프라인이면 막을 수 없다 |
| 누구나 고칠 수 있어 몰래 금액을 바꿈 | 룸메이트 사이의 분쟁 | "누가 적었는지" 표시. 서버의 `ledger_revisions` 에 고친 사람과 시각은 남지만 이전 금액은 남지 않는다. 이력 화면은 필요해지면 만든다(Q3) |
| 계정 삭제 뒤에도 이름이 남음 | 개인정보 | `delete_account` 순서, AC17 에서 서버 전체 검색. 사용자가 **내용 칸에 직접 쓴 이름**은 지우지 못한다 |
| 상태 줄을 옮기며 장보기가 망가짐 | 3단계 회귀 | T8 을 따로 커밋, 장보기 Key 유지, 기존 시험을 import 만 바꿔 통과 |
| 삭제 행과 `ledger_revisions` 가 쌓임 | 용량, 첫 동기화 지연 | AC20 으로 재고, 정리는 3단계와 같이 6단계 전에 정한다 |
| 3c 가 준비물을 기다리느라 병합이 늦어짐 | 4단계 병합이 밀림 | 화면이 없는 4a 를 3c 브랜치 위에서 먼저 만든다. 3c 를 고치면 4a 에 합친다 |

되돌리기: 앱에서 가계부 탭을 빼면 장보기는 그대로 동작한다. 서버 변경은 추가뿐이라 3단계 앱과 함께 쓸 수 있다. 이미 적은 지출은 서버에 남는다.

## 결정한 질문

2026-12-24 사용자가 모두 추천안(A)으로 정했다.

| # | 질문 | 선택지 | 추천과 이유 |
| --- | --- | --- | --- |
| Q1 | 로그인하지 않거나 그룹이 없는 사람에게 가계부를 어떻게 할까 | **A.** 안내와 [그룹 열기] 만 / **B.** 이 휴대폰 전용 개인 가계부도 만든다 | **A.** 정산은 구성원이 있어야 뜻이 있고, 혼자 쓰려면 1인 그룹을 만들면 된다. B 는 로컬 테이블, 가져오기, 두 가계부 전환이 더 필요하다. 장보기는 지금처럼 로그인 없이 쓴다 |
| Q2 | 두 사람이 같은 지출의 금액을 동시에 고치면 | **A.** 먼저 도착한 것을 유지하고 늦은 사람에게 알린다 / **B.** 나중에 도착한 것으로 덮는다(장보기와 같음) | **A.** 며칠 오프라인이던 휴대폰이 금액을 말없이 되돌리지 않는다. 늦은 사람이 한 번 더 확인해야 하는 불편은 있다 |
| Q3 | 지출과 송금 기록을 누가 고치고 지울 수 있나 | **A.** 구성원 누구나 / **B.** 적은 사람과 소유자만 | **A.** 가족은 잘못 적은 것을 서로 고친다. 적은 사람이 나가도 고칠 수 있다. 룸메이트가 주 사용자라면 B 가 안전하다. 나중에 B 로 바꾸는 것은 서버 조건과 버튼만 고치면 된다 |
| Q4 | 나누는 방법 | **A.** 똑같이 + 금액 직접 입력 / **B.** 똑같이만 / **C.** 비율·인원수까지 | **A.** 방 크기가 다른 월세처럼 똑같지 않은 경우를 다룬다. B 는 약 3시간 줄고, C 는 저장 방식을 바꾸지 않고 나중에 더할 수 있다 |
| Q5 | 정산이 남은 사람의 나가기·내보내기 | **A.** 남은 금액을 알리고 허용 / **B.** 정산할 때까지 막는다 | **A.** 막으면 연락이 끊긴 사람을 내보낼 수 없고, 계정 삭제는 어차피 막을 수 없다. 기록이 남아 나중에 정산할 수 있다 |
| Q6 | 나간 사람의 이름을 남은 구성원에게 계속 보일까 | **A.** 나갈 때의 이름을 보이고 계정을 삭제하면 지운다 / **B.** "나간 구성원" 으로만 보인다 | **A.** 누구와 정산할지 알아야 한다. 나중에 들어온 구성원도 그 이름을 보게 된다. 개인정보에 관한 결정이라 확인이 필요하다 |
| Q7 | 카테고리 | **A.** 고정 9개(결정 2) / **B.** 그룹마다 만들고 고친다 | **A.** 5단계 통계의 기준이 되고 입력이 빠르다. B 는 테이블·충돌 규칙·관리 화면이 더 필요하다. 9개의 이름을 바꾸고 싶으면 알려 주면 된다 |
| Q8 | 통화 | **A.** 원만 / **B.** 지출마다 통화 선택 | **A.** 외화를 섞으면 환율 날짜와 환산 규칙까지 정해야 정산이 된다. 여행 지출은 원으로 바꿔 적는다 |
| Q9 | 송금 기록에 받은 사람의 확인이 필요할까 | **A.** 누구든 적으면 바로 반영 / **B.** 받은 사람이 확인해야 반영 | **A.** 확인을 기다리는 상태가 생기면 잔액이 두 종류가 된다. 잘못 적은 기록은 지우면 된다 |
| Q10 | 삭제한 그룹의 내용을 서버에서 언제 지울까. 지금은 `delete_group` 이나 혼자 나가기로 닫은 그룹의 이름과 장보기 항목이 서버에 남고, 나중에 계정을 삭제해도 지워지지 않는다(`delete_account` 는 지금 속한 그룹만 본다). 가계부가 생기면 지출 내용도 남는다 | **A.** 그룹을 닫을 때 바로 이름과 내용을 지운 값으로 바꾼다(`private.close_group` 한 곳). 이미 닫힌 그룹도 한 번 정리한다 / **B.** 계정을 삭제할 때만 지운다 / **C.** 지금대로 둔다 | **A.** 앱에는 삭제한 그룹을 되살리는 기능이 없어 남겨 둘 이유가 없다. 실수로 지웠을 때 서버에서 손으로 되살릴 수도 없게 된다. T2 와 AC4 에 넣었다 |

다시 묻지 않는 것: 하단 탭(stage-2), 삭제가 수정을 이김과 도착 순서(stage-3 Q4, 결정 5), 원격 배포는 매번 사용자 승인, 5단계 이후 범위(architecture.md).
