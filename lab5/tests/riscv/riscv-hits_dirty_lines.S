//=========================================================================
// test_hits_dirty_lines.S
//-------------------------------------------------------------------------
// 目的：在同一個 64B block 內，先讀基礎值，再寫入多個 word，
//      接著重讀確認 hit 讀回寫入值，最後再覆寫一次，確保 dirty 線
//      的讀/寫 hit 都正確，且不應觸發 refill。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        la      x2, tblock        // base 指向同一 64B block

        // 初始讀（帶入 cache，且 dirty=0）
        lw      x3, 0(x2)
        lw      x4, 4(x2)
        lw      x5, 8(x2)
        lw      x6, 12(x2)
        TEST_CHECK_EQ( x3, 0x11111111 )
        TEST_CHECK_EQ( x4, 0x22222222 )
        TEST_CHECK_EQ( x5, 0x33333333 )
        TEST_CHECK_EQ( x6, 0x44444444 )

        // 第一次寫入（dirty=1），更新四個 word
        li      x7, 0xaabbccdd
        li      x8, 0xdeadbeef
        li      x9, 0x01020304
        li      x10,0x0f0e0d0c
        sw      x7,  0(x2)
        sw      x8,  4(x2)
        sw      x9,  8(x2)
        sw      x10,12(x2)

        // 讀回（hit dirty 線），檢查值一致
        lw      x11, 0(x2)
        lw      x12, 4(x2)
        lw      x13, 8(x2)
        lw      x14,12(x2)
        TEST_CHECK_EQ( x11, 0xaabbccdd )
        TEST_CHECK_EQ( x12, 0xdeadbeef )
        TEST_CHECK_EQ( x13, 0x01020304 )
        TEST_CHECK_EQ( x14, 0x0f0e0d0c )

        // 第二次覆寫（仍是 hit dirty 線）
        li      x15, 0x5555aaaa
        li      x16, 0xabcdef01
        li      x17, 0x12345678
        li      x18, 0x0badc0de
        sw      x15, 0(x2)
        sw      x16, 4(x2)
        sw      x17, 8(x2)
        sw      x18,12(x2)

        // 再次讀回確認覆寫後的值
        lw      x19, 0(x2)
        lw      x20, 4(x2)
        lw      x21, 8(x2)
        lw      x22,12(x2)
        TEST_CHECK_EQ( x19, 0x5555aaaa )
        TEST_CHECK_EQ( x20, 0xabcdef01 )
        TEST_CHECK_EQ( x21, 0x12345678 )
        TEST_CHECK_EQ( x22, 0x0badc0de )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data: 64B block (16 words)
        //-----------------------------------------------------------------
        .section .data
        .align 6                  // 64B 對齊，確保同一個 cache block
tblock:
        .word 0x11111111
        .word 0x22222222
        .word 0x33333333
        .word 0x44444444
        .word 0x55555555
        .word 0x66666666
        .word 0x77777777
        .word 0x88888888
        .word 0x99999999
        .word 0xaaaaaaaa
        .word 0xbbbbbbbb
        .word 0xcccccccc
        .word 0xdddddddd
        .word 0xeeeeeeee
        .word 0xffffffff
        .word 0x0badbeef
