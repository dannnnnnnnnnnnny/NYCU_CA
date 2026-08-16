//=========================================================================
// riscv-test1.S  --  OoO commit (WAW) must be fixed by ROB
//=========================================================================

#include "riscv-macros.h"

        .section .data
        .align  2
scratch:
        .word   0       // scratch[0]：存 x5 最終值
        .word   0       // scratch[1]：保留不用，但保留原結構

        TEST_RISCV_BEGIN

        la      x10, scratch        // x10 = &scratch
        sw      x0,  0(x10)
        sw      x0,  4(x10)
        addi    x5,  x0, 0          // x5 初始為 0（方便 debug）

        li      x1,  10             // multiplicand
        li      x2,  3              // multiplier
        mul     x5,  x1, x2         // inst0：x5 = 30（慢）

        addi    x5,  x0, 123        // inst1：x5 = 123（快）

        sw      x5,  0(x10)         // scratch[0] = x5
        lw      x19, 0(x10)         // x19 = scratch[0]

        TEST_CHECK_EQ( x5,  123 )
        TEST_CHECK_EQ( x19, 123 )

        TEST_RISCV_END
