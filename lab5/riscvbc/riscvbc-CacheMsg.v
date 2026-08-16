`ifndef RISCV_CACHE_MSG_V
`define RISCV_CACHE_MSG_V

//------------------------------------------------------------------------
// Read or Write
//------------------------------------------------------------------------
`define READ  1'b0
`define WRITE 1'b1

//------------------------------------------------------------------------
// Bit field definitions for cache addressing
//------------------------------------------------------------------------
`define OFF_BITS 6
`define IDX_BITS 5
`define TAG_BITS 21

//------------------------------------------------------------------------
// Cache geometry
//------------------------------------------------------------------------
`define WORD_BITS      32
`define BLK_WORD_CNT   16
`define BLK_WORD_IDX_W 4
`define MAX_WORD_IDX   (`BLK_WORD_CNT-1)

`define BLK_SIZE       (`WORD_BITS*`BLK_WORD_CNT) // 512 bits
`define D_SET_SIZE     (`BLK_SIZE*2)               // 2-way data array size

// Victim cache geometry
`define VC_TAG_BITS        (`TAG_BITS+`IDX_BITS)   // block address [31:6]
`define VC_TAG_ENTRY_BITS  (`VC_TAG_BITS+2)        // {tag, valid, dirty}

// Way helpers
`define WAY0 1'b0
`define WAY1 1'b1

// Counters for 16-word blocks
`define REFILL_CNT_MAX (`MAX_WORD_IDX)
`define WB_CNT_MAX     (`MAX_WORD_IDX)


`endif
