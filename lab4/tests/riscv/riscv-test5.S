//=========================================================================
// riscv-test5.S  --  盡量用滿 ROB slots 的測試
//=========================================================================

#include "riscv-macros.h"

        .section .data
        .align  2
scratch:
        .word   0                // scratch[0]: 存最後的檢查值
        .word   0                // scratch[1]: 保留不用, 維持結構

        TEST_RISCV_BEGIN

        la      x10, scratch     // x10 = &scratch
        sw      x0, 0(x10)
        sw      x0, 4(x10)

        addi    x1, x0, 3        // x1 = 3
        addi    x2, x0, 4        // x2 = 4   → 3 * 4 = 12

        mul     x3, x1, x2       // x3 = 12

        addi    x4,  x0, 1
        addi    x5,  x0, 2
        addi    x6,  x0, 3
        addi    x7,  x0, 4
        addi    x8,  x0, 5
        addi    x9,  x0, 6
        addi    x11, x0, 7
        addi    x12, x0, 8       

        lw      x23, 0(x10)      // 目前 scratch[0] = 0
        lw      x24, 4(x10)      // scratch[1] = 0

        add     x20, x4, x5      // x20 = 1 + 2 = 3
        add     x20, x20, x6     // x20 = 3 + 3 = 6
        add     x20, x20, x7     // x20 = 6 + 4 = 10

        add     x21, x8,  x9     // x21 = 5 + 6 = 11
        add     x21, x21, x11    // x21 = 11 + 7 = 18
        add     x21, x21, x12    // x21 = 18 + 8 = 26

        add     x22, x3,  x20    // x22 = 12 + 10 = 22
        add     x22, x22, x21    // x22 = 22 + 26 = 48

        sw      x22, 0(x10)      // scratch[0] = 48
        lw      x25, 0(x10)      // x25 = scratch[0]

        TEST_CHECK_EQ( x3,  12 ) // mul 結果
        TEST_CHECK_EQ( x20, 10 ) // 1+2+3+4
        TEST_CHECK_EQ( x21, 26 ) // 5+6+7+8
        TEST_CHECK_EQ( x22, 48 ) // 12+10+26
        TEST_CHECK_EQ( x25, 48 ) // memory round-trip

        TEST_RISCV_END
