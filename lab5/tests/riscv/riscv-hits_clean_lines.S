//=========================================================================
// test_hits_clean_lines.S
//-------------------------------------------------------------------------
// 目的：只做「乾淨 line 的讀 hit」驗證。所有存取都在同一個 64B block 內，
//      不做寫入以保持 dirty=0，重複讀取確保 cache 能正確回傳資料。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        // base 指向一個 64B block，內含 16 個 word，以下只讀前 4 個 word
        la      x2, tblock

        // 第一次讀取（會帶入 cache，後續應為 hit）
        lw      x3, 0(x2)
        lw      x4, 4(x2)
        lw      x5, 8(x2)
        lw      x6, 12(x2)

        // 檢查第一次讀取的值
        TEST_CHECK_EQ( x3, 0x11111111 )
        TEST_CHECK_EQ( x4, 0x22222222 )
        TEST_CHECK_EQ( x5, 0x33333333 )
        TEST_CHECK_EQ( x6, 0x44444444 )

        // 第二次重複讀取相同位置（應為 read hit，且值一致）
        lw      x7, 0(x2)
        lw      x8, 4(x2)
        lw      x9, 8(x2)
        lw      x10,12(x2)

        TEST_CHECK_EQ( x7, 0x11111111 )
        TEST_CHECK_EQ( x8, 0x22222222 )
        TEST_CHECK_EQ( x9, 0x33333333 )
        TEST_CHECK_EQ( x10,0x44444444 )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data: 一個 64B block (16 words)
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
