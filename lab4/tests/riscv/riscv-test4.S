//=========================================================================
// riscv-test4.S  --  以大量 MUL 為主的情境（走最長 pipe）
//=========================================================================

#include "riscv-macros.h"

        .section .data
        .align  2
scratch:
        .word   0                // scratch[0]：存最後的 x20
        .word   0                // scratch[1]：保留不用

        TEST_RISCV_BEGIN

        la      x10, scratch     // x10 = &scratch
        sw      x0, 0(x10)
        sw      x0, 4(x10)

        // 統一的 MUL operand
        addi    x1, x0, 2        // x1 = 2
        addi    x2, x0, 3        // x2 = 3
                                 // 2 * 3 = 6
        mul     x5,  x1, x2      // x5 = 2 * 3 = 6

        addi    x3,  x0, 4
        mul     x6,  x5, x3      // x6 = 6 * 4 = 24

        addi    x4,  x0, 2
        mul     x7,  x6, x4      // x7 = 24 * 2 = 48

        mul     x8,  x7, x2      // x8 = 48 * 3 = 144
        mul     x9,  x8, x4      // x9 = 144 * 2 = 288
        mul     x11, x9, x2      // x11 = 288 * 3 = 864

        add     x20, x5,  x6     // x20 = 6 + 24 = 30
        add     x20, x20, x7     // x20 = 30 + 48 = 78
        add     x20, x20, x8     // x20 = 78 + 144 = 222
        add     x20, x20, x9     // x20 = 222 + 288 = 510
        add     x20, x20, x11    // x20 = 510 + 864 = 1374

        sw      x20, 0(x10)
        lw      x21, 0(x10)

        TEST_CHECK_EQ( x5,   6 )
        TEST_CHECK_EQ( x6,  24 )
        TEST_CHECK_EQ( x7,  48 )
        TEST_CHECK_EQ( x8, 144 )
        TEST_CHECK_EQ( x9, 288 )
        TEST_CHECK_EQ( x11, 864 )

        TEST_CHECK_EQ( x20, 1374 )
        TEST_CHECK_EQ( x21, 1374 )

        TEST_RISCV_END
