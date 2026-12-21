# Vivado 통합 메모

이 폴더는 Vivado 프로젝트 파일(.xpr)을 자동 생성하지 않고, 통합 절차를 문서로 제공합니다.

자세한 내용:
- `../docs/04_Vivado_Integration_Guide.md`

권장 Block Design의 핵심 연결:

```text
MicroBlaze
   |-- AXI Interconnect -- AXI Uartlite
   |                    -- AXI GPIO (LED/BTN)
   |                    -- AXI BRAM Controller -- BRAM -- mnist_mlp.image
   |                    -- AXI Timer
   `-- AXI Interconnect -- mnist_mlp.s_axi_CTRL
```

주의: `mnist_mlp.image`가 BRAM 인터페이스로 export되어야 BRAM에 직접 연결할 수 있습니다.
