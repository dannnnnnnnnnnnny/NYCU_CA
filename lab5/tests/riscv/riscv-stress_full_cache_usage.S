//=========================================================================
// test_stress_full_cache_usage.S
//-------------------------------------------------------------------------
// 覆蓋所有 set：先讀 baseA 的 32 個 block，再讀同 set 不同 tag 的 baseB，
// 檢查每個 block 首/尾 word，驗證 index/tag/容量路徑。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        //------------------------------------------------------------
        // Pass 1: baseA
        //------------------------------------------------------------
        la   x2, baseA
        li   x5, 0              // idx
        li   x6, 32             // 32 sets
pass1_loop:
        slli x7, x5, 6          // offset = idx*64
        add  x8, x2, x7
        lw   x9, 0(x8)          // first word
        lw   x10,60(x8)         // last word
        li   x11, 0xa0000000
        add  x11, x11, x5
        li   x12, 0xb0000000
        add  x12, x12, x5
        li   x29, __LINE__; bne x9,  x11, _fail
        li   x29, __LINE__; bne x10, x12, _fail
        addi x5, x5, 1
        blt  x5, x6, pass1_loop

        //------------------------------------------------------------
        // Pass 2: baseB（同 set 不同 tag）
        //------------------------------------------------------------
        la   x2, baseB
        li   x5, 0
        li   x6, 32
pass2_loop:
        slli x7, x5, 6
        add  x8, x2, x7
        lw   x9, 0(x8)
        lw   x10,60(x8)
        li   x11, 0xc0000000
        add  x11, x11, x5
        li   x12, 0xd0000000
        add  x12, x12, x5
        li   x29, __LINE__; bne x9,  x11, _fail
        li   x29, __LINE__; bne x10, x12, _fail
        addi x5, x5, 1
        blt  x5, x6, pass2_loop

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data: 32 blocks for A, 32 blocks for B (offset +0x800)
        //-----------------------------------------------------------------
        .section .data
        .align 6              // 64B 對齊

// baseA: 每 block 首字 0xa0000000+idx，尾字 0xb0000000+idx
baseA:
.set i,0
.rept 32
        .word (0xa0000000 + i)
        .rept 14
        .word 0
        .endr
        .word (0xb0000000 + i)
        .set i, i+1
.endr

// 填一段空間到下一個 tag（+0x800 = 2048 bytes）
        .space (0x800 - 32*64)

// baseB: 每 block 首字 0xc0000000+idx，尾字 0xd0000000+idx
baseB:
.set j,0
.rept 32
        .word (0xc0000000 + j)
        .rept 14
        .word 0
        .endr
        .word (0xd0000000 + j)
        .set j, j+1
.endr
