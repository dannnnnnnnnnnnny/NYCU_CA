//=========================================================================
// test_simple_address_patterns.S
//-------------------------------------------------------------------------
// 目的：用固定、規律的位址模式驗證基本行為（讀/寫 hit/miss）。
// 做法：
//   - 連續讀 blockA 內前 4 個 word（第一次 miss → 之後 hit）。
//   - 寫 blockA 內兩個 word，再讀回確認。
//   - 讀 blockB（同 set 不同 tag，觸發替換），再回讀 blockA 檢查寫回值。
//   - 讀 blockC（不同 set），驗證跨 set 行為。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        la x2, blockA
        la x3, blockB
        la x4, blockC

        // 1) 連續讀 blockA（miss → fill）
        lw x5, 0(x2)
        lw x6, 4(x2)
        lw x7, 8(x2)
        lw x8, 12(x2)
        TEST_CHECK_EQ( x5, 0xAAA00000 )
        TEST_CHECK_EQ( x6, 0xAAA00001 )
        TEST_CHECK_EQ( x7, 0xAAA00002 )
        TEST_CHECK_EQ( x8, 0xAAA00003 )

        // 2) 寫 blockA 兩個 word，再讀回（hit）
        li x9,  0x11112222
        li x10, 0x33334444
        sw x9,  0(x2)
        sw x10, 4(x2)
        lw x11, 0(x2)
        lw x12, 4(x2)
        TEST_CHECK_EQ( x11, 0x11112222 )
        TEST_CHECK_EQ( x12, 0x33334444 )

        // 3) 讀 blockB（同 set 不同 tag，觸發替換）
        lw x13, 0(x3)
        lw x14, 4(x3)
        TEST_CHECK_EQ( x13, 0xBBB00000 )
        TEST_CHECK_EQ( x14, 0xBBB00001 )

        // 4) 回讀 blockA（若被踢出需寫回並再取回）
        lw x15, 0(x2)
        lw x16, 4(x2)
        TEST_CHECK_EQ( x15, 0x11112222 )
        TEST_CHECK_EQ( x16, 0x33334444 )

        // 5) 讀 blockC（不同 set，應獨立補取）
        lw x17, 0(x4)
        lw x18, 4(x4)
        TEST_CHECK_EQ( x17, 0xCCC00000 )
        TEST_CHECK_EQ( x18, 0xCCC00001 )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data：三個 block，其中 A/B 同 set 不同 tag（相差 0x800），C 在另一 set
        //-----------------------------------------------------------------
        .section .data
        .align 6              // 64B 對齊

blockA:
.set i,0
.rept 16
        .word (0xAAA00000 + i)
        .set i, i+1
.endr

        .space (0x800 - 64)   // 同 set 不同 tag

blockB:
.set j,0
.rept 16
        .word (0xBBB00000 + j)
        .set j, j+1
.endr

        // blockC 放在另一個 set（+64B），避免與 A/B 同 set
blockC:
.set k,0
.rept 16
        .word (0xCCC00000 + k)
        .set k, k+1
.endr
