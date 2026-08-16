//=========================================================================
// test_misses_with_refills_eviction.S (2-way 版本修正版)
//-------------------------------------------------------------------------
// 目的：
//   - 觸發讀/寫 miss，完成 16 筆補取後能正確寫回 cache；
//   - 在同 set 中塞滿兩個 block 後，再用第三個 block 觸發 eviction；
//   - 被 evict 的 block 若為 dirty，必須先寫回 (write-back) 再 refill 新 block。
// 說明：
//   - 使用三個 tag (A/B/C) 落在同一個 set：
//       addr_B = addr_A + 0x800 (32 sets * 64B = 2048B)
//       addr_C = addr_A + 0x1000 (2 * 0x800)
//   - 步驟：
//       1. 讀 A（miss → refill），確認初值
//       2. 寫髒 A，讀回確認 dirty hit
//       3. 讀 B（miss → refill，A/B 同時在 cache）
//       4. 讀 C（miss → eviction）
//          - 依照 LRU，這一步會把「最久沒用」的 A evict 掉，且 A 是 dirty → 必須 WB
//       5. 再讀 A（miss → 從 memory 取回「已寫回」的 A），確認寫回資料正確
//
//   - 所有存取對齊 word，使用 riscv-macros 進行檢查。

#include "riscv-macros.h"

        TEST_RISCV_BEGIN

        //----------------------------------------------------------------
        // 準備三個位址：A, B, C（同一個 set，不同 tag）
        //----------------------------------------------------------------
        la      x2, base_blockA      // addr_A
        la      x3, base_blockB      // addr_B (同 set、不同 tag)
        la      x24, base_blockC     // addr_C (同 set、不同 tag)

        //----------------------------------------------------------------
        // Step 1: 讀 A (miss -> refill) 並檢查初值
        //----------------------------------------------------------------
        lw      x4, 0(x2)            // miss refill A
        lw      x5, 4(x2)
        lw      x6, 8(x2)
        lw      x7, 12(x2)
        TEST_CHECK_EQ( x4, 0xaaaaaaaa )
        TEST_CHECK_EQ( x5, 0xbbbbbbbb )
        TEST_CHECK_EQ( x6, 0xcccccccc )
        TEST_CHECK_EQ( x7, 0xdddddddd )

        //----------------------------------------------------------------
        // Step 2: 寫髒 A（同一 block 內寫入 4 個 word）並讀回確認
        //----------------------------------------------------------------
        li      x8,  0x11112222
        li      x9,  0x33334444
        li      x10, 0x55556666
        li      x11, 0x77778888

        sw      x8,  0(x2)
        sw      x9,  4(x2)
        sw      x10, 8(x2)
        sw      x11, 12(x2)

        // 讀回 A 確認寫入成功（dirty hit）
        lw      x12, 0(x2)
        lw      x13, 4(x2)
        lw      x14, 8(x2)
        lw      x15, 12(x2)
        TEST_CHECK_EQ( x12, 0x11112222 )
        TEST_CHECK_EQ( x13, 0x33334444 )
        TEST_CHECK_EQ( x14, 0x55556666 )
        TEST_CHECK_EQ( x15, 0x77778888 )

        //----------------------------------------------------------------
        // Step 3: 存取 B，miss -> refill B
        //   此時同一個 set 內 A、B 兩個 block 都在 cache 中，尚未 eviction。
        //----------------------------------------------------------------
        lw      x16, 0(x3)           // miss refill B
        lw      x17, 4(x3)
        TEST_CHECK_EQ( x16, 0x11111111 )
        TEST_CHECK_EQ( x17, 0x22222222 )

        // 再讀 B hit 確認值一致（B 已在 cache）
        lw      x18, 0(x3)
        lw      x19, 4(x3)
        TEST_CHECK_EQ( x18, 0x11111111 )
        TEST_CHECK_EQ( x19, 0x22222222 )

        //----------------------------------------------------------------
        // Step 4: 存取 C，第三個 block 落在同一 set
        //   - 這一步必定 miss；
        //   - 因為 set 只有 2-way，A/B 中的 LRU 會被 evict。
        //   - 我們的 LRU 實作下，A 是「最早被用、之後最久沒用」的那個，會被 evict。
        //   - 而 A 是 dirty → 這裡必須先 write-back A 的整個 block，再 refill C。
        //----------------------------------------------------------------
        lw      x25, 0(x24)          // miss refill C, evict A (dirty)
        lw      x26, 4(x24)
        TEST_CHECK_EQ( x25, 0x99990001 )
        TEST_CHECK_EQ( x26, 0x99990002 )

        // 再讀 C hit 確認值一致
        lw      x27, 0(x24)
        lw      x28, 4(x24)
        TEST_CHECK_EQ( x27, 0x99990001 )
        TEST_CHECK_EQ( x28, 0x99990002 )

        //----------------------------------------------------------------
        // Step 5: 再次存取 A
        //   - 因為剛剛 C 進來時已經把 A evict 掉，所以這裡對 A 應該是 miss。
        //   - miss 時應該從「已被寫回的主記憶體」讀回：
        //       0x11112222, 0x33334444, 0x55556666, 0x77778888
        //----------------------------------------------------------------
        lw      x20, 0(x2)           // miss refill A（從 memory 把「寫回後」的 A 取回）
        lw      x21, 4(x2)
        lw      x22, 8(x2)
        lw      x23, 12(x2)

        TEST_CHECK_EQ( x20, 0x11112222 )
        TEST_CHECK_EQ( x21, 0x33334444 )
        TEST_CHECK_EQ( x22, 0x55556666 )
        TEST_CHECK_EQ( x23, 0x77778888 )

        TEST_RISCV_END

        //-----------------------------------------------------------------
        // Test data
        //-----------------------------------------------------------------
        .section .data
        .align 6              // 64B 對齊，確保 block 對齊

// Block A: 初值 aaaa..dddd，會被寫髒後寫回
base_blockA:
        .word 0xaaaaaaaa
        .word 0xbbbbbbbb
        .word 0xcccccccc
        .word 0xdddddddd
        .word 0xeeeeeeee
        .word 0xffffffff
        .word 0x12345678
        .word 0x0badbeef
        .word 0x11111111
        .word 0x22222222
        .word 0x33333333
        .word 0x44444444
        .word 0x55555555
        .word 0x66666666
        .word 0x77777777
        .word 0x88888888

// 填滿到下一個 block B 的起始地址 = base_blockA + 0x800
        .space (0x800 - 64)

// Block B: 初值 1111..2222，用來佔據同一 set 的第二個 way
base_blockB:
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

// 再填滿到 block C：base_blockC = base_blockA + 0x1000
        .space (0x800 - 64)

// Block C: 初值 9999xxxx，用來觸發第三個 tag，逼 eviction 發生
base_blockC:
        .word 0x99990001
        .word 0x99990002
        .word 0x99990003
        .word 0x99990004
        .word 0x99990005
        .word 0x99990006
        .word 0x99990007
        .word 0x99990008
        .word 0x99990009
        .word 0x9999000a
        .word 0x9999000b
        .word 0x9999000c
        .word 0x9999000d
        .word 0x9999000e
        .word 0x9999000f
        .word 0x99990010
