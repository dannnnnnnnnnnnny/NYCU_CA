//=========================================================================
// test_random_delays.S
//-------------------------------------------------------------------------
// 目的：搭配外部隨機延遲（source/sink/memory 由測試框架加入），
//       驗證 val/rdy 握手不會卡死，且資料在多次 miss/hit 循環後仍正確。
// 做法：
//   - 先讀 blockA（miss→fill），再寫其中兩個 word，重讀確認。
//   - 讀 blockB（同 set 但不同 tag，觸發替換），再回讀 blockA 確認寫回值。
//   - 在隨機延遲下重複讀回同 block，確保 hit 路徑正常。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        la x2, blockA
        la x3, blockB

        // 讀 A（miss → fill）
        lw x4, 0(x2)
        lw x5, 4(x2)
        TEST_CHECK_EQ( x4, 0xAAA00000 )
        TEST_CHECK_EQ( x5, 0xAAA00001 )

        // 寫 A 兩個 word
        li x6, 0x5555aaaa
        li x7, 0xdeadbeef
        sw x6, 0(x2)
        sw x7, 4(x2)

        // 讀回 A（hit）
        lw x8, 0(x2)
        lw x9, 4(x2)
        TEST_CHECK_EQ( x8, 0x5555aaaa )
        TEST_CHECK_EQ( x9, 0xdeadbeef )

        // 讀 B（miss → fill，可能 evict A）
        lw x10, 0(x3)
        lw x11, 4(x3)
        TEST_CHECK_EQ( x10, 0xBBB00000 )
        TEST_CHECK_EQ( x11, 0xBBB00001 )

        // 回讀 A，應該能取回寫入值（若被踢出則需正確寫回/再取回）
        lw x12, 0(x2)
        lw x13, 4(x2)
        TEST_CHECK_EQ( x12, 0x5555aaaa )
        TEST_CHECK_EQ( x13, 0xdeadbeef )

        // 再重複一次讀 A/B，檢查在隨機延遲下 hit/miss 都不掛
        lw x14, 8(x2)
        lw x15, 8(x3)
        TEST_CHECK_EQ( x14, 0xAAA00002 )
        TEST_CHECK_EQ( x15, 0xBBB00002 )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data：兩個 block，同 set 不同 tag（相差 0x800）
        //-----------------------------------------------------------------
        .section .data
        .align 6              // 64B 對齊
blockA:
.set i,0
.rept 16
        .word (0xAAA00000 + i)
        .set i, i+1
.endr

        .space (0x800 - 64)

blockB:
.set j,0
.rept 16
        .word (0xBBB00000 + j)
        .set j, j+1
.endr
