//=========================================================================
// test_stress_conflict_misses_repeated_access.S
//-------------------------------------------------------------------------
// 目的：反覆存取同一 set 的多個 tag，強迫頻繁 conflict miss，
//       驗證替換（含 dirty write-back）、LRU 更新與資料一致性。
// 設計：
//   - 四個 block blk0/blk1/blk2/blk3，彼此相差 0x800，皆落在同一 set。
//   - 依序寫 blk0/blk1/blk2/blk3 不同的值，之後循環讀回，檢查寫回/再取回都正確。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        la x2, blk0
        la x3, blk1
        la x4, blk2
        la x5, blk3

        //------------------------------------------------------------
        // Phase 1: 依序填入 4 個 tag 並寫髒
        //------------------------------------------------------------
        li x6, 0x11112222
        sw x6, 0(x2)    // blk0 dirty
        li x7, 0x33334444
        sw x7, 0(x3)    // blk1 dirty
        li x8, 0x55556666
        sw x8, 0(x4)    // blk2 dirty
        li x9, 0x77778888
        sw x9, 0(x5)    // blk3 dirty（此時最早的應被踢並寫回）

        //------------------------------------------------------------
        // Phase 2: 循環讀回，確保寫回/再取回正確
        //------------------------------------------------------------
        lw x10, 0(x2)
        lw x11, 0(x3)
        lw x12, 0(x4)
        lw x13, 0(x5)
        TEST_CHECK_EQ( x10, 0x11112222 )
        TEST_CHECK_EQ( x11, 0x33334444 )
        TEST_CHECK_EQ( x12, 0x55556666 )
        TEST_CHECK_EQ( x13, 0x77778888 )

        // 再循環一次，檢查被踢出再載入後仍維持寫入值
        lw x14, 0(x2)
        lw x15, 0(x3)
        lw x16, 0(x4)
        lw x17, 0(x5)
        TEST_CHECK_EQ( x14, 0x11112222 )
        TEST_CHECK_EQ( x15, 0x33334444 )
        TEST_CHECK_EQ( x16, 0x55556666 )
        TEST_CHECK_EQ( x17, 0x77778888 )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data：四個 block 相差 0x800，落在同一 set
        //-----------------------------------------------------------------
        .section .data
        .align 6              // 64B 對齊
blk0:
.set i,0
.rept 16
        .word (0xAAA00000 + i)
        .set i, i+1
.endr

        .space (0x800 - 64)

blk1:
.set j,0
.rept 16
        .word (0xBBB00000 + j)
        .set j, j+1
.endr

        .space (0x800 - 64)

blk2:
.set k,0
.rept 16
        .word (0xCCC00000 + k)
        .set k, k+1
.endr

        .space (0x800 - 64)

blk3:
.set m,0
.rept 16
        .word (0xDDD00000 + m)
        .set m, m+1
.endr
