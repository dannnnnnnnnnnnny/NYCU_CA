//=========================================================================
// riscv-test2.S  --  需要從 ROB bypass 的案例（真實資料流版本）
//=========================================================================

#include "riscv-macros.h"

        .section .data
        .align  2
scratch:
        .word   0                // scratch[0]：存 x6
        .word   0                // scratch[1]：存 x7

        TEST_RISCV_BEGIN

        la      x10, scratch     // x10 = &scratch
        sw      x0, 0(x10)
        sw      x0, 4(x10)

        addi    x3, x0, 0        // x3, x5, x6, x7 全部清 0，方便 debug
        addi    x5, x0, 0
        addi    x6, x0, 0
        addi    x7, x0, 0

        li      x1, 6            // multiplicand
        li      x2, 7            // multiplier
        mul     x3, x1, x2       // inst0：慢，會在 ROB head 等很久

        addi    x5, x0, 55       // inst1：x5 = 55（快速 ALU）

        addi    x6, x5, 1        // inst2：x6 = x5 + 1 = 56
        addi    x6, x6, 1        // inst3：x6 = x6 + 1 = 57

        addi    x7, x5, 2        // inst4：x7 = x5 + 2
                                 // 正確：x7 = 55 + 2 = 57
                                 // 若 scoreboard 沒從 ROB bypass，而是直接讀 regfile 0：
                                 //   → x7 = 0 + 2 = 2，測試會 FAIL

        sw      x6, 0(x10)       // scratch[0] = x6
        sw      x7, 4(x10)       // scratch[1] = x7

        lw      x20, 0(x10)      // x20 = x6
        lw      x21, 4(x10)      // x21 = x7

        TEST_CHECK_EQ( x6,   57 )
        TEST_CHECK_EQ( x7,   57 )
        TEST_CHECK_EQ( x20,  57 )
        TEST_CHECK_EQ( x21,  57 )

        TEST_RISCV_END
