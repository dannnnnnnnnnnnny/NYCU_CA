//=========================================================================
// test_stride_patterns_random_locality.S
//-------------------------------------------------------------------------
// 目的：用不同 stride（含 unit stride）存取，混合高/低 locality，
//       檢查對齊/offset 與 index 行為。
// 做法：
//   - blockA：unit stride 連續讀/寫，再讀回。
//   - blockB：stride=16B (跳過 3 個 word) 讀/寫，再讀回。
//   - blockC：stride=64B 跨 set 讀，檢查 index 切換。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        la x2, blockA
        la x3, blockB
        la x4, blockC

        //------------------------------------------------------------
        // 1) blockA：unit stride 讀寫後再讀回
        //------------------------------------------------------------
        lw x5, 0(x2)
        lw x6, 4(x2)
        lw x7, 8(x2)
        TEST_CHECK_EQ( x5, 0xAAA00000 )
        TEST_CHECK_EQ( x6, 0xAAA00001 )
        TEST_CHECK_EQ( x7, 0xAAA00002 )

        li x8, 0x11110001
        li x9, 0x22220002
        li x10,0x33330003
        sw x8, 0(x2)
        sw x9, 4(x2)
        sw x10,8(x2)

        lw x11, 0(x2)
        lw x12, 4(x2)
        lw x13, 8(x2)
        TEST_CHECK_EQ( x11, 0x11110001 )
        TEST_CHECK_EQ( x12, 0x22220002 )
        TEST_CHECK_EQ( x13, 0x33330003 )

        //------------------------------------------------------------
        // 2) blockB：stride=16B 存取 (offset 0,16,32,48)
        //------------------------------------------------------------
        lw x14, 0(x3)
        lw x15,16(x3)
        lw x16,32(x3)
        lw x17,48(x3)
        TEST_CHECK_EQ( x14, 0xBBB00000 )
        TEST_CHECK_EQ( x15, 0xBBB00004 )
        TEST_CHECK_EQ( x16, 0xBBB00008 )
        TEST_CHECK_EQ( x17, 0xBBB0000c )

        li x18, 0xdead0001
        li x19, 0xdead0002
        li x20, 0xdead0003
        li x21, 0xdead0004
        sw x18, 0(x3)
        sw x19,16(x3)
        sw x20,32(x3)
        sw x21,48(x3)

        lw x22, 0(x3)
        lw x23,16(x3)
        lw x24,32(x3)
        lw x25,48(x3)
        TEST_CHECK_EQ( x22, 0xdead0001 )
        TEST_CHECK_EQ( x23, 0xdead0002 )
        TEST_CHECK_EQ( x24, 0xdead0003 )
        TEST_CHECK_EQ( x25, 0xdead0004 )

        //------------------------------------------------------------
        // 3) blockC：stride=64B 跨 set（offset 0,64,128）
        //------------------------------------------------------------
        lw x26,   0(x4)
        lw x27,  64(x4)
        lw x28, 128(x4)
        TEST_CHECK_EQ( x26, 0xCCC00000 )
        TEST_CHECK_EQ( x27, 0xCCC00010 )
        TEST_CHECK_EQ( x28, 0xCCC00020 )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data：blockA、blockB 在相近 set，blockC 跨多 set
        //-----------------------------------------------------------------
        .section .data
        .align 6              // 64B 對齊

blockA:
.set i,0
.rept 16
        .word (0xAAA00000 + i)
        .set i, i+1
.endr

        .space (0x800 - 64)   // blockB 同 set 不同 tag（可發生替換）

blockB:
.set j,0
.rept 16
        .word (0xBBB00000 + j)
        .set j, j+1
.endr

        // blockC 跨多個 set（放大間隔，使用 3 個 block，每個 64B）
blockC:
.set k,0
.rept 16
        .word (0xCCC00000 + k)
        .set k, k+1
.endr

        .rept 16
        .word 0xCCC00010
        .endr

        .rept 16
        .word 0xCCC00020
        .endr
