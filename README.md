# AXI4-Lite Master / Slave

SystemVerilog로 **AXI4-Lite Master와 Slave를 채널별 FSM으로 직접 설계**하고, Vivado가 생성하는 **AXI4-Lite Slave IP**와 함께 시뮬레이션으로 검증한 프로젝트입니다.
레지스터 4개(`slv_reg0~3`)에 쓰고 다시 읽어 데이터가 그대로 돌아오는지 확인합니다.

> 📅 [YYYY.MM] · 👤 [개인 / 팀] · 🛠 SystemVerilog, Verilog, Vivado (XSim)

---

## 📐 구성

```mermaid
flowchart LR
    TB[Testbench<br/>transfer · addr · wdata · write] --> M
    subgraph M[axi_master]
        MAW[AW FSM] --- MW[W FSM] --- MB[B FSM]
        MAR[AR FSM] --- MR[R FSM]
    end
    M -- "AWADDR · AWVALID" --> S
    S -- AWREADY --> M
    M -- "WDATA · WVALID" --> S
    S -- WREADY --> M
    S -- "BRESP · BVALID" --> M
    M -- BREADY --> S
    M -- "ARADDR · ARVALID" --> S
    S -- ARREADY --> M
    S -- "RDATA · RRESP · RVALID" --> M
    M -- RREADY --> S
    subgraph S[axi_slave]
        R0[slv_reg0~3]
    end
    M -- "ready · rdata" --> TB
```

| 폴더 | 파일 | 설명 |
|---|---|---|
| `rtl/custom` | `axi_master.sv` | 내부 요청(`transfer`, `addr`, `wdata`, `write`)을 AXI4-Lite 5개 채널 신호로 변환하는 Master |
| `rtl/custom` | `axi_slave.sv` | 4개 레지스터를 가진 AXI4-Lite Slave |
| `rtl/vivado_ip` | `myip_v1_0.v`, `myip_v1_0_S00_AXI.v` | Vivado `Create and Package New IP`로 생성한 AXI4-Lite Slave (레지스터 4개, WSTRB 지원) |
| `rtl/gpio` | `gpio.v` | 방향 레지스터(`cr`)로 핀마다 입출력을 정하는 4비트 GPIO (tri-state) |
| `tb` | `tb_axi_master_slave.sv` | 직접 설계한 Master ↔ Slave 쓰기 4회 · 읽기 4회 |
| `tb` | `tb_AXI_Lite_Slave.sv` | 테스트벤치가 Master 역할을 하며 Vivado IP에 쓰기 4회 · 읽기 4회 |

## 🔁 채널별 Handshake FSM

AXI4-Lite는 주소·데이터·응답이 **독립된 5개 채널**로 나뉘고, 모든 채널은 `VALID`(보내는 쪽)와 `READY`(받는 쪽)가 동시에 1일 때 한 번 전송됩니다.
각 채널을 2-상태 FSM으로 나눠 설계했습니다.

**쓰기 (Write Transaction)**

| 채널 | Master FSM | Slave FSM |
|---|---|---|
| AW (주소) | `AW_IDLE` → `transfer & write` → `AW_VALID` (AWVALID=1) → `AWREADY` → IDLE | `AW_IDLE` → `AWVALID` → `AW_READY` (AWREADY=1) → IDLE |
| W (데이터) | `W_IDLE` → `transfer & write` → `W_VALID` (WVALID=1) → `WREADY` → IDLE | `W_IDLE` → 주소 핸드셰이크 완료 → `W_READY` (WREADY=1, 레지스터 쓰기) → IDLE |
| B (응답) | `B_IDLE` → `WVALID` → `B_READY` (BREADY=1) → `BVALID`이면 `ready` 출력 | `B_IDLE` → `WVALID & WREADY` → `B_VALID` (BRESP=OKAY) → `BREADY` → IDLE |

**읽기 (Read Transaction)**

| 채널 | Master FSM | Slave FSM |
|---|---|---|
| AR (주소) | `AR_IDLE` → `transfer & !write` → `AR_VALID` (ARVALID=1) → `ARREADY` → IDLE | `AR_IDLE` → `ARVALID` → `AR_READY` (ARREADY=1) → IDLE |
| R (데이터) | `R_IDLE` → `ARVALID` → `R_READY` (RREADY=1) → `RVALID`이면 `rdata`, `ready` 출력 | `R_IDLE` → `ARVALID & ARREADY` → `R_VALID` (주소에 맞는 레지스터 출력) → `RREADY` → IDLE |

레지스터 선택은 `addr[3:2]`로 합니다. (`0x0` → reg0, `0x4` → reg1, `0x8` → reg2, `0xC` → reg3)

## 🧪 시뮬레이션 결과

**직접 설계한 Master ↔ Slave** (`tb_axi_master_slave`)

```
[95000]  AXI WRITE AWADDR = 0, WDATA = 11111111
[155000] AXI WRITE AWADDR = 4, WDATA = 22222222
[215000] AXI WRITE AWADDR = 8, WDATA = 33333333
[275000] AXI WRITE AWADDR = c, WDATA = 44444444
[335000] AXI READ ARADDR = 0, RADATA = 11111111
[385000] AXI READ ARADDR = 4, RADATA = 22222222
[435000] AXI READ ARADDR = 8, RADATA = 33333333
[485000] AXI READ ARADDR = c, RADATA = 44444444
```

**Vivado AXI4-Lite Slave IP** (`tb_AXI_Lite_Slave`)

```
WRITE AWADDR = 0x0, WDATA = 0xdeadbeef
WRITE AWADDR = 0x4, WDATA = 0xcafebabe
WRITE AWADDR = 0x8, WDATA = 0x12345678
WRITE AWADDR = 0xc, WDATA = 0xaaaabbbb
READ  ARADDR = 0x0, RDATA = 0xdeadbeef
READ  ARADDR = 0x4, RDATA = 0xcafebabe
READ  ARADDR = 0x8, RDATA = 0x12345678
READ  ARADDR = 0xc, RDATA = 0xaaaabbbb
```

두 설계 모두 쓴 값이 같은 주소에서 그대로 읽혀 나오는 것을 확인했습니다.

[시뮬레이션 파형 캡처를 여기에 넣어 주세요]

## 🔍 직접 설계 vs Vivado IP 비교

| 항목 | 직접 설계 (`axi_slave`) | Vivado IP (`myip_v1_0_S00_AXI`) |
|---|---|---|
| 구조 | 채널마다 FSM (`always_ff` + `always_comb`) | 채널마다 `always @(posedge)` 레지스터 신호 |
| AW · W 수락 | AW를 먼저 받고 W를 받음 | `AWVALID`와 `WVALID`가 모두 오면 한 번에 수락 (`aw_en`으로 중복 방지) |
| WSTRB | 미지원 (32비트 전체 쓰기) | 바이트 단위 쓰기 지원 |
| 읽기 데이터 | 상태에 따라 레지스터를 바로 출력 | 주소를 래치한 뒤 다음 클럭에 `axi_rdata` 레지스터로 출력 |

## 🔥 트러블슈팅

**읽기 트랜잭션이 시작되지 않고 멈춤**
- **증상**: 쓰기 4회는 정상 완료되는데, 첫 번째 읽기에서 `ready`가 오지 않아 테스트벤치가 끝나지 않음
- **원인**: Slave AR FSM의 조건 `if (ARVALID & !ar_done)`에서 `ar_done`이 선언만 되고 값이 할당되지 않아 X 상태로 남음. 조건식 결과가 X가 되어 `AR_READY`로 넘어가지 못함
- **해결**: 사용하지 않는 `ar_done` 조건을 빼고 `if (ARVALID)`로 수정 → 읽기 4회 모두 쓴 값과 일치

## ▶️ 실행 방법 (Vivado)

1. Vivado 프로젝트에 `rtl/`과 `tb/`의 파일을 추가합니다.
2. Simulation Top을 `tb_axi_master_slave`(직접 설계) 또는 `tb_AXI_Lite_Slave`(Vivado IP)로 설정합니다.
3. `Run Behavioral Simulation`을 실행하고 Tcl Console의 WRITE/READ 로그를 확인합니다.

## 🚀 개선 계획

- `axi_slave`의 레지스터와 `RDATA`를 `always_comb`에서 `always_ff`로 옮겨 래치 제거
- `WSTRB` 바이트 쓰기와 `BRESP`/`RRESP` 오류 응답(SLVERR) 지원
- `gpio.v`를 AXI 레지스터(`cr`, `odr`, `idr`)와 연결해 AXI GPIO 주변장치로 완성
- 랜덤 주소·데이터와 Scoreboard를 가진 검증 환경(UVM)으로 확장
