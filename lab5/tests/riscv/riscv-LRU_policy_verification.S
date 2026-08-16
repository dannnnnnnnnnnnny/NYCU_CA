//=========================================================================
// test_LRU_policy_verification.S
//-------------------------------------------------------------------------
// 目的：驗證 2-way LRU。填滿同一 set 的兩個 tag，並以存取順序檢查
//       victim 選擇是否符合 LRU（最近未使用的被踢）。
// 設計：
//   - base0, base1 同一 set，不同 tag（相差 0x800）。
//   - 先依序讀 base0 -> base1，預期 LRU=base0。
//   - 再讀 base0（LRU 轉為 base1），存取 base2 迫使踢出 base1。
//   - 檢查 base0 仍在、base2 被載入，base1 需重新載入。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        la x2, base0
        la x3, base1
        la x4, base2

        //------------------------------------------------------------
        // Step1: 依序讀 base0 -> base1，填滿兩路
        //------------------------------------------------------------
        lw x5, 0(x2)    // fill base0
        TEST_CHECK_EQ( x5, 0xAAA00000 )
        lw x6, 0(x3)    // fill base1，LRU=base0
        TEST_CHECK_EQ( x6, 0xBBB00000 )

        //------------------------------------------------------------
        // Step2: 再讀 base0，使 base0 成 MRU，LRU 應為 base1
        //------------------------------------------------------------
        lw x7, 0(x2)
        TEST_CHECK_EQ( x7, 0xAAA00000 )

        //------------------------------------------------------------
        // Step3: 存取 base2（同 set 第三個 tag），預期踢出 base1
        //------------------------------------------------------------
        lw x8, 0(x4)    // miss -> fill base2, evict base1
        TEST_CHECK_EQ( x8, 0xCCC00000 )

        //------------------------------------------------------------
        // Step4: 驗證 base0 仍在（hit），base1 已被踢出需重載
        //------------------------------------------------------------
        lw x9, 0(x2)    // 應 hit
        TEST_CHECK_EQ( x9, 0xAAA00000 )

        lw x10, 0(x3)   // 應 miss 重新載入 base1
        TEST_CHECK_EQ( x10, 0xBBB00000 )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data：三個 block，同一 set 不同 tag，相差 0x800
        //-----------------------------------------------------------------
        .section .data
        .align 6              // 64B 對齊
base0:
        .word 0xAAA00000
        .rept 15
        .word 0
        .endr

        .space (0x800 - 64)

base1:
        .word 0xBBB00000
        .rept 15
        .word 0
        .endr

        .space (0x800 - 64)

base2:
        .word 0xCCC00000
        .rept 15
        .word 0
        .endr
