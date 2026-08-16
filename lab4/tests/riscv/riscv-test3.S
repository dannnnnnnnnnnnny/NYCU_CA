//=========================================================================
// riscv-test3.S  --  WAW 但在 I2O2 / I2OI 都正確的案例
//=========================================================================

#include "riscv-macros.h"

        .section .data
        .align  2
scratch:
        .word   0                // scratch[0]：存最後的 x5
        .word   0                // scratch[1]：保留不用，維持結構

        TEST_RISCV_BEGIN

        la      x10, scratch     // x10 = &scratch
        sw      x0, 0(x10)
        sw      x0, 4(x10)

        addi    x5, x0, 0        // x5 初始為 0，方便觀察
        addi    x6, x0, 0        // x6 當成觀察用暫存

        addi    x5, x0, 123      // inst0：快，ALU 1-cycle

        li      x1,  10          // multiplicand
        li      x2,  20          // multiplier
        mul     x5,  x1, x2      // inst1：x5 = 200（慢）

        sw      x5, 0(x10)       // scratch[0] = x5
        lw      x6, 0(x10)       // x6 = scratch[0]

        TEST_CHECK_EQ( x5,  200 )
        TEST_CHECK_EQ( x6,  200 )

        TEST_RISCV_END
